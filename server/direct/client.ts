// Client della pagina Scarica dell'hub ron1n (stack pyload, DL-014): link,
// archivi e invii FTP. La raggiunge solo il backend, sulla rete Docker proxy;
// qui i suoi dati diventano il contratto di api/openapi.yaml.

export class DirectUnreachableError extends Error {}
// La pagina ha detto di no: il messaggio è già scritto per chi usa l'app.
export class DirectRejectedError extends Error {}

export type DirectArchive = {
  folder: string
  extracted: boolean
  job: {
    state: 'waiting' | 'active' | 'error'
    percent: number
    error: string | null
    needsPassword: boolean
  } | null
}

export type DirectItem = {
  id: string
  name: string
  site: string
  group: 'active' | 'waiting' | 'done' | 'error'
  status: string
  detail: string | null
  size: number
  percent: number | null
  downloaded: number | null
  speed: number | null
  etaSeconds: number | null
  // Un archivio della cartella che non viene da un link.
  external: boolean
  archive: DirectArchive | null
}

export type DirectTransfer = {
  id: number
  name: string
  server: string
  state: 'waiting' | 'active' | 'done' | 'error'
  error: string | null
  // Sul server c'è già un file diverso con lo stesso nome.
  conflict: boolean
  file: string
  size: number
  sent: number
  percent: number
  speed: number
  etaSeconds: number | null
}

export type DirectServer = {
  id: string
  name: string
  host: string
  port: number
  user: string
  folder: string
  tls: boolean
}

export type DirectState = {
  paused: boolean
  speed: number
  freeBytes: number
  captcha: { id: number; image: string | null } | null
  items: DirectItem[]
  transfers: DirectTransfer[]
  // null se l'invio FTP non risponde.
  servers: DirectServer[] | null
}

type Lavoro = { stato: string; percento: number; errore: string; password: boolean }
type Voce = {
  id: number | string
  nome: string
  sito: string
  gruppo: string
  stato: string
  dettaglio?: string
  totale: number
  percento?: number
  fatti?: number
  velocita?: number
  restano?: number
  fuori?: boolean
  archivio?: { cartella: string; estratto: boolean; lavoro: Lavoro | null }
}
type Invio = {
  id: number
  nome: string
  server: string
  stato: string
  errore: string
  conflitto: boolean
  file: string
  totale: number
  fatti: number
  percento: number
  velocita: number
  restano: number
}
type Server = {
  id: string
  nome: string
  indirizzo: string
  porta: number
  utente: string
  cartella: string
  cifrato: boolean
}
export type RawDirectState = {
  pausa: boolean
  velocita: number
  spazio: number
  captcha: { id: number; immagine?: string } | null
  download: Voce[]
  invii: Invio[]
  server: Server[] | null
}

const GROUPS: Record<string, DirectItem['group']> = {
  attivo: 'active',
  attesa: 'waiting',
  finito: 'done',
  errore: 'error',
}
const group = (value: string) => GROUPS[value] ?? 'waiting'

export function toDirectState(raw: RawDirectState): DirectState {
  return {
    paused: raw.pausa,
    speed: raw.velocita,
    freeBytes: raw.spazio,
    captcha: raw.captcha && { id: raw.captcha.id, image: raw.captcha.immagine ?? null },
    items: raw.download.map((d) => {
      const job = d.archivio?.lavoro
      const state = job && group(job.stato)
      return {
        id: String(d.id),
        name: d.nome,
        site: d.sito,
        group: group(d.gruppo),
        status: d.stato,
        detail: d.dettaglio || null,
        size: d.totale,
        percent: d.percento ?? null,
        downloaded: d.fatti ?? null,
        speed: d.velocita ?? null,
        etaSeconds: d.restano || null,
        external: d.fuori === true,
        archive: d.archivio
          ? {
              folder: d.archivio.cartella,
              extracted: d.archivio.estratto,
              job:
                job && state && state !== 'done'
                  ? { state, percent: job.percento, error: job.errore || null, needsPassword: job.password }
                  : null,
            }
          : null,
      }
    }),
    transfers: raw.invii.map((i) => ({
      id: i.id,
      name: i.nome,
      server: i.server,
      state: group(i.stato),
      error: i.errore || null,
      conflict: i.conflitto,
      file: i.file,
      size: i.totale,
      sent: i.fatti,
      percent: i.percento,
      speed: i.velocita,
      etaSeconds: i.restano || null,
    })),
    servers:
      raw.server?.map((s) => ({
        id: s.id,
        name: s.nome,
        host: s.indirizzo,
        port: s.porta,
        user: s.utente,
        folder: s.cartella,
        tls: s.cifrato,
      })) ?? null,
  }
}

type Options = { url: string; fetch?: typeof fetch; timeoutMs?: number }

export type DirectClient = ReturnType<typeof createDirectClient>

export function createDirectClient({ url, fetch = globalThis.fetch, timeoutMs = 15_000 }: Options) {
  async function call(path: string, body?: unknown): Promise<unknown> {
    let res: Response
    let data: unknown
    try {
      res = await fetch(`${url}${path}`, {
        ...(body !== undefined && {
          method: 'POST',
          // La pagina rifiuta le POST senza questa intestazione.
          headers: { 'content-type': 'application/json', 'x-scarica': '1' },
          body: JSON.stringify(body),
        }),
        signal: AbortSignal.timeout(timeoutMs),
      })
      data = await res.json()
    } catch (err) {
      throw new DirectUnreachableError((err as Error).message)
    }
    if (res.ok) return data
    const message = (data as { errore?: unknown } | null)?.errore
    if (res.status >= 500) throw new DirectUnreachableError(typeof message === 'string' ? message : '')
    throw new DirectRejectedError(typeof message === 'string' ? message : 'Richiesta non valida')
  }

  return {
    state: async () => toDirectState((await call('/api/stato')) as RawDirectState),
    act: async (path: string, body: unknown) => {
      await call(path, body)
    },
  }
}
