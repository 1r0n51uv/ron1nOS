// Il backend di ron1nOS: API JSON sotto /api/v1 per la dashboard e la
// futura app iOS, più i file statici della build (SPA).
import { serveStatic } from '@hono/node-server/serve-static'
import { Hono } from 'hono'
import { bodyLimit } from 'hono/body-limit'

import type { AboutDeps } from './about.ts'
import { createAbout } from './about.ts'
import type { AuthDeps } from './auth/routes.ts'
import { createAuth } from './auth/routes.ts'
import { InvalidLayoutError } from './dashboard/layout.ts'
import { dashboardRoutes } from './dashboard/routes.ts'
import type { IntegrationId } from './integrations.ts'
import { createIntegrations, INTEGRATIONS } from './integrations.ts'
import { BackgroundTooLargeError } from './preferences/background.ts'
import { moduleGuard, ModuleDisabledError } from './preferences/modules.ts'
import { preferencesRoutes } from './preferences/routes.ts'
import type { Database } from './db.ts'
import { DocumentFullError } from './documents/files.ts'
import type { DocumentsDeps } from './documents/routes.ts'
import { documentsRoutes, DocumentsDisabledError, FileTooLargeError } from './documents/routes.ts'
import { DatabaseUnavailableError } from './db.ts'
import type { DirectClient } from './direct/client.ts'
import { DirectRejectedError, DirectUnreachableError } from './direct/client.ts'
import { directRoutes, InvalidDirectActionError } from './direct/routes.ts'
import type { HomeAssistant } from './home/client.ts'
import { HomeNotConfiguredError, HomeUnavailableError } from './home/client.ts'
import { homeRoutes, HomeTargetError } from './home/routes.ts'
import type { DraftService } from './drafts.ts'
import {
  createDraftService,
  DraftNotFoundError,
  DuplicateTorrentError,
  InsufficientSpaceError,
  InvalidMagnetError,
  InvalidSelectionError,
  StartFailedError,
} from './drafts.ts'
import {
  InvalidActionError,
  TorrentNotFoundError,
  isDraft,
  isInfohash,
  parseAction,
  toDetail,
  toDownloads,
} from './downloads.ts'
import { fetchTorrent as defaultFetchTorrent, TorrentFetchError } from './fetch-torrent.ts'
import type { GlancesClient } from './glances.ts'
import { GlancesUnreachableError } from './glances.ts'
import type { QbtClient } from './qbittorrent.ts'
import { QbtAuthError, QbtUnreachableError } from './qbittorrent.ts'
import { ConflictError, InvalidRequestError, NotFoundError, YazioUnavailableError } from './nutrition/http.ts'
import type { NutritionDeps } from './nutrition/routes.ts'
import { nutritionRoutes } from './nutrition/routes.ts'
import type { Catalog } from './workout/catalog.ts'
import { CatalogUnavailableError } from './workout/catalog.ts'
import { workoutRoutes } from './workout/routes.ts'
import { filesRoutes, InvalidFilesRequestError } from './files/routes.ts'
import type { Links } from './files/links.ts'
import { createLinks, InvalidLinkTtlError } from './files/links.ts'
import type { FilesStore } from './files/store.ts'
import {
  createFilesStore,
  FilesDisabledError,
  InvalidPathError,
  NotAFileError,
  NotTextError,
  PathExistsError,
  PathNotFoundError,
} from './files/store.ts'
import { InvalidTorrentError, MAX_TORRENT_BYTES, parseTorrent } from './torrentfile.ts'

export type ApiError = {
  error: string
  message: string
  torrent?: { name: string; state: string }
  needed?: number
  free?: number
}

type Deps = {
  qbt: QbtClient
  staticDir?: string
  drafts?: DraftService
  glances?: GlancesClient
  fetchTorrent?: (url: string) => Promise<Buffer>
  database?: Database
  nutrition?: Omit<NutritionDeps, 'database'>
  // Login della dashboard (docs/specs/auth.md); senza, l'API resta aperta.
  auth?: Omit<AuthDeps, 'database'>
  // Modulo Allenamento: catalogo delle immagini degli esercizi.
  workout?: { catalog?: Catalog; now?: () => Date }
  // Modulo Documenti: la chiave di DOCUMENTS_KEY; senza, il modulo è spento.
  documents?: Omit<DocumentsDeps, 'database' | 'authEnabled'>
  // Versione dell'immagine e avvio (SET-012); di base dalle variabili d'ambiente.
  about?: AboutDeps
  // File manager sulla cartella dei download (DL-012, DL-013); senza
  // FILES_DIR il modulo risponde 503 `files_disabled`.
  files?: { store?: FilesStore; links?: Links; publicUrl?: string }
  // Link, archivi e invii FTP (DL-014); senza, le rotte rispondono 503.
  direct?: DirectClient
  // Home Assistant (HOME-001); senza token il modulo risponde 503.
  home?: { ha?: HomeAssistant; now?: () => Date }
}

class InvalidLinkError extends Error {}

export function createApp({
  qbt,
  staticDir,
  drafts = createDraftService({ qbt }),
  glances,
  fetchTorrent = defaultFetchTorrent,
  database = { status: () => 'disabled' },
  nutrition = {},
  auth: authDeps = {},
  workout = {},
  documents = {},
  about: aboutDeps,
  files = {},
  direct,
  home = {},
}: Deps) {
  const app = new Hono()
  const auth = createAuth({ ...authDeps, database })

  // Prima di tutte le rotte: senza sessione valida l'API risponde 401.
  app.use('/api/v1/*', auth.middleware)
  app.route('/api/v1/auth', auth.routes)
  // Moduli spenti in Impostazioni (SET-005): le loro rotte non rispondono.
  app.use('/api/v1/*', moduleGuard(database))

  // ok resta true anche senza database: il resto della dashboard funziona.
  app.get('/api/v1/health', (c) => c.json({ ok: true, database: database.status() }))
  // Dietro il login, a differenza di health: versione e avvio del backend.
  const about = createAbout(aboutDeps)
  app.get('/api/v1/about', (c) => c.json(about()))

  app.get('/api/v1/downloads', async (c) => {
    const [transfer, torrents] = await Promise.all([qbt.transferInfo(), qbt.torrents()])
    return c.json(toDownloads(transfer, torrents))
  })

  // Crea una bozza da un file .torrent (multipart, campo `file`) o da un
  // link (JSON `{ link }`): URL http(s) di un .torrent o magnet.
  app.post(
    '/api/v1/downloads/drafts',
    bodyLimit({
      maxSize: MAX_TORRENT_BYTES + 64 * 1024,
      onError: () => {
        throw new InvalidTorrentError()
      },
    }),
    async (c) => {
      const type = c.req.header('content-type') ?? ''
      if (type.startsWith('multipart/form-data')) {
        // Un multipart troncato (file non più leggibile sul client) è un
        // torrent non valido, non un errore del server.
        const body = await c.req.parseBody().catch(() => {
          throw new InvalidTorrentError()
        })
        const file = body.file
        if (!(file instanceof File)) throw new InvalidTorrentError()
        const torrent = Buffer.from(await file.arrayBuffer())
        return c.json(await drafts.fromTorrent('file', torrent), 201)
      }
      const body = await c.req.json<{ link?: unknown }>().catch(() => ({ link: undefined }))
      const link = typeof body.link === 'string' ? body.link.trim() : ''
      if (/^magnet:/i.test(link)) return c.json(await drafts.fromMagnet(link), 201)
      if (!/^https?:\/\//i.test(link)) throw new InvalidLinkError()
      const torrent = await fetchTorrent(link)
      let meta
      try {
        meta = parseTorrent(torrent)
      } catch (err) {
        // Dall'URL è arrivato qualcosa che non è un torrent.
        if (err instanceof InvalidTorrentError) throw new TorrentFetchError('non è un torrent')
        throw err
      }
      return c.json(await drafts.fromTorrent('url', torrent, meta), 201)
    },
  )

  // Con un magnet: interrogata dal wizard finché i metadati non arrivano.
  app.get('/api/v1/downloads/drafts/:id', async (c) => c.json(await drafts.get(c.req.param('id'))))

  // Avvio con i file scelti (indici di DraftFile).
  app.post('/api/v1/downloads/drafts/:id/start', async (c) => {
    const body = await c.req.json<{ files?: unknown }>().catch(() => ({ files: undefined }))
    const files =
      Array.isArray(body.files) && body.files.every(Number.isInteger) ? (body.files as number[]) : []
    return c.json(await drafts.start(c.req.param('id'), files))
  })

  app.delete('/api/v1/downloads/drafts/:id', async (c) => {
    await drafts.discard(c.req.param('id'))
    return c.body(null, 204)
  })

  // Spazio libero nella cartella predefinita di qBittorrent (DL-007).
  app.get('/api/v1/downloads/space', async (c) => {
    const [free, path] = await Promise.all([qbt.freeSpace(), qbt.defaultSavePath()])
    return c.json({ free, path })
  })

  app.post('/api/v1/downloads/drafts/:id/retry', async (c) => c.json(await drafts.retry(c.req.param('id'))))

  // Pausa, ripresa o eliminazione di uno o più torrent (DL-010). Le bozze del
  // wizard non si toccano da qui.
  app.post('/api/v1/downloads/actions', async (c) => {
    const { action, hashes, deleteFiles } = parseAction(await c.req.json().catch(() => null))
    const found = (await qbt.torrents({ hashes })).filter((t) => !isDraft(t)).map((t) => t.hash)
    if (found.length === 0) throw new TorrentNotFoundError()
    const joined = found.join('|')
    if (action === 'pause') await qbt.stop(joined)
    else if (action === 'resume') await qbt.start(joined)
    else await qbt.delete(joined, deleteFiles)
    return c.body(null, 204)
  })

  // Dettaglio di un torrent con i suoi file (DL-011).
  const filesStore = files.store ?? createFilesStore(undefined)
  app.route(
    '/api/v1/downloads/files',
    filesRoutes({ store: filesStore, links: files.links ?? createLinks(), publicUrl: files.publicUrl }),
  )

  app.route('/api/v1/downloads/direct', directRoutes({ client: direct }))

  app.get('/api/v1/downloads/:hash', async (c) => {
    const hash = c.req.param('hash')
    if (!isInfohash(hash)) throw new TorrentNotFoundError()
    const [torrent] = (await qbt.torrents({ hashes: [hash] })).filter((t) => !isDraft(t))
    if (!torrent) throw new TorrentNotFoundError()
    return c.json(toDetail(torrent, (await qbt.files(torrent.hash)) ?? [], filesStore.fromSavePath))
  })

  // Modulo Server (docs/specs/server.md): sola lettura da Glances.
  app.get('/api/v1/server/stats', async (c) => {
    if (!glances) throw new GlancesUnreachableError('Glances non configurato')
    return c.json(await glances.stats())
  })

  // Servizi esterni (docs/specs/settings.md, SET-009): solo stato, mai segreti.
  const integrations = createIntegrations({ database, qbt, glances, yazio: nutrition.sync, home: home.ha })
  app.get('/api/v1/integrations', async (c) => c.json({ integrations: await integrations.list() }))
  app.post('/api/v1/integrations/:id/check', async (c) => {
    const id = c.req.param('id')
    if (!(INTEGRATIONS as readonly string[]).includes(id)) throw new NotFoundError('Servizio sconosciuto')
    return c.json(await integrations.verify(id as IntegrationId))
  })

  // Layout della dashboard (docs/specs/dashboard.md): uno per dispositivo.
  app.route('/api/v1/dashboard', dashboardRoutes({ database }))

  // Modulo Casa (docs/specs/home.md): Home Assistant, senza darne il token ai client.
  app.route('/api/v1/home', homeRoutes(home))

  // Preferenze (docs/specs/settings.md): un documento unico per tutti i dispositivi.
  app.route('/api/v1/preferences', preferencesRoutes({ database }))

  // Modulo Nutrizione (docs/specs/nutrition.md): dati propri in Postgres.
  app.route('/api/v1/nutrition', nutritionRoutes({ ...nutrition, database }))

  // Modulo Documenti (docs/specs/documents.md): dati cifrati in Postgres.
  app.route('/api/v1/documents', documentsRoutes({ ...documents, database, authEnabled: auth.enabled }))

  // Modulo Allenamento (docs/specs/workout.md): CSV di Liftin' in Postgres.
  app.route('/api/v1/workout', workoutRoutes({ ...workout, database }))

  app.all('/api/*', (c) => c.json<ApiError>({ error: 'not_found', message: 'Rotta non trovata' }, 404))

  app.onError((err, c) => {
    if (err instanceof HomeNotConfiguredError) {
      return c.json<ApiError>({ error: 'home_disabled', message: 'Home Assistant non è collegato' }, 503)
    }
    if (err instanceof HomeUnavailableError) {
      console.warn(`Home Assistant: ${err.message}`)
      return c.json<ApiError>({ error: 'home_unreachable', message: 'Home Assistant non risponde' }, 502)
    }
    if (err instanceof HomeTargetError) {
      return c.json<ApiError>({ error: 'not_found', message: err.message }, 404)
    }
    if (err instanceof DirectUnreachableError) {
      return c.json<ApiError>({ error: 'direct_unreachable', message: 'Scarica non risponde' }, 503)
    }
    if (err instanceof DirectRejectedError) {
      return c.json<ApiError>({ error: 'direct_rejected', message: err.message }, 422)
    }
    if (err instanceof FilesDisabledError) {
      return c.json<ApiError>({ error: 'files_disabled', message: 'File manager non attivo' }, 503)
    }
    if (err instanceof PathNotFoundError) {
      return c.json<ApiError>({ error: 'not_found', message: 'File o cartella non trovati' }, 404)
    }
    if (err instanceof PathExistsError) {
      return c.json<ApiError>(
        { error: 'already_exists', message: 'Esiste già un elemento con questo nome' },
        409,
      )
    }
    if (err instanceof NotTextError) {
      return c.json<ApiError>({ error: 'not_text', message: 'Il file non è un testo o supera 1 MB' }, 415)
    }
    if (err instanceof NotAFileError) {
      return c.json<ApiError>({ error: 'invalid_request', message: 'Il percorso non è di questo tipo' }, 400)
    }
    if (
      err instanceof InvalidPathError ||
      err instanceof InvalidFilesRequestError ||
      err instanceof InvalidDirectActionError ||
      err instanceof InvalidLinkTtlError
    ) {
      return c.json<ApiError>({ error: 'invalid_request', message: 'Richiesta non valida' }, 400)
    }
    if (err instanceof QbtUnreachableError) {
      return c.json<ApiError>(
        { error: 'qbittorrent_unreachable', message: 'qBittorrent non raggiungibile' },
        503,
      )
    }
    if (err instanceof DatabaseUnavailableError) {
      console.warn(`database non raggiungibile: ${err.message}`)
      return c.json<ApiError>({ error: 'database_unavailable', message: 'Database non raggiungibile' }, 503)
    }
    if (err instanceof DocumentsDisabledError) {
      return c.json<ApiError>({ error: 'documents_disabled', message: err.message }, 503)
    }
    if (err instanceof FileTooLargeError) {
      return c.json<ApiError>({ error: 'file_too_large', message: 'File oltre i 20 MB' }, 413)
    }
    if (err instanceof ModuleDisabledError) {
      return c.json<ApiError>({ error: 'module_disabled', message: err.message }, 404)
    }
    if (err instanceof BackgroundTooLargeError) {
      return c.json<ApiError>({ error: 'file_too_large', message: 'Immagine oltre i 5 MB' }, 413)
    }
    if (err instanceof DocumentFullError) {
      return c.json<ApiError>(
        { error: 'document_full', message: 'Il documento supera i 100 MB di allegati' },
        409,
      )
    }
    if (err instanceof InvalidLayoutError) {
      return c.json<ApiError>({ error: 'invalid_layout', message: err.message }, 422)
    }
    if (err instanceof InvalidRequestError) {
      return c.json<ApiError>({ error: 'invalid_request', message: err.message }, 400)
    }
    if (err instanceof NotFoundError) {
      return c.json<ApiError>({ error: 'not_found', message: err.message }, 404)
    }
    if (err instanceof ConflictError) {
      return c.json<ApiError>({ error: err.code, message: err.message }, 409)
    }
    if (err instanceof CatalogUnavailableError) {
      return c.json<ApiError>(
        { error: 'catalog_unavailable', message: 'Catalogo delle immagini non disponibile' },
        503,
      )
    }
    if (err instanceof YazioUnavailableError) {
      return c.json<ApiError>({ error: 'yazio_unreachable', message: 'YAZIO non raggiungibile' }, 503)
    }
    if (err instanceof GlancesUnreachableError) {
      return c.json<ApiError>({ error: 'glances_unreachable', message: 'Glances non raggiungibile' }, 503)
    }
    if (err instanceof QbtAuthError) {
      return c.json<ApiError>(
        { error: 'qbittorrent_auth', message: 'Accesso a qBittorrent non riuscito' },
        502,
      )
    }
    if (err instanceof InvalidTorrentError) {
      return c.json<ApiError>({ error: 'invalid_torrent', message: 'File torrent non valido' }, 400)
    }
    if (err instanceof InvalidLinkError || err instanceof InvalidMagnetError) {
      return c.json<ApiError>({ error: 'invalid_link', message: 'Link non valido' }, 400)
    }
    if (err instanceof TorrentFetchError) {
      return c.json<ApiError>(
        { error: 'torrent_fetch_failed', message: 'Impossibile scaricare il file torrent' },
        422,
      )
    }
    if (err instanceof TorrentNotFoundError) {
      return c.json<ApiError>({ error: 'torrent_not_found', message: 'Torrent non trovato' }, 404)
    }
    if (err instanceof InvalidActionError) {
      return c.json<ApiError>({ error: 'invalid_action', message: 'Azione o torrent non validi' }, 400)
    }
    if (err instanceof DraftNotFoundError) {
      return c.json<ApiError>({ error: 'draft_not_found', message: 'Bozza non trovata' }, 404)
    }
    if (err instanceof DuplicateTorrentError) {
      return c.json<ApiError>(
        { error: 'duplicate', message: 'Questo torrent è già nei download', torrent: err.torrent },
        409,
      )
    }
    if (err instanceof InvalidSelectionError) {
      return c.json<ApiError>({ error: 'invalid_selection', message: 'Scegli almeno un file' }, 400)
    }
    if (err instanceof InsufficientSpaceError) {
      return c.json<ApiError>(
        { error: 'insufficient_space', message: 'Spazio insufficiente', needed: err.needed, free: err.free },
        409,
      )
    }
    if (err instanceof StartFailedError) {
      console.warn(`avvio non riuscito: ${err.message}`)
      return c.json<ApiError>({ error: 'start_failed', message: 'Avvio non riuscito' }, 502)
    }
    console.error(err)
    return c.json<ApiError>({ error: 'internal', message: 'Errore interno' }, 500)
  })

  if (staticDir) {
    app.use(
      '*',
      serveStatic({
        root: staticDir,
        onFound: (path, c) => {
          if (path.includes('/assets/')) c.header('Cache-Control', 'public, max-age=31536000, immutable')
        },
      }),
    )
    // SPA: ogni percorso sconosciuto torna a index.html.
    app.get('*', serveStatic({ root: staticDir, rewriteRequestPath: () => '/index.html' }))
  }

  return app
}
