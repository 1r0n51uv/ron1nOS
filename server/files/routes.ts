// Rotte del file manager e dei link di download (DL-012, DL-013), sotto
// /api/v1/downloads/files. Solo `shared/:token` è aperta: la firma del link
// tiene il posto del login.
import type { Context } from 'hono'
import { Hono } from 'hono'

import type { Links } from './links.ts'
import type { FilesStore } from './store.ts'
import { PathNotFoundError } from './store.ts'

export class InvalidFilesRequestError extends Error {}

type Deps = { store: FilesStore; links: Links; publicUrl?: string }

const body = async (c: Context) => {
  const b = (await c.req.json().catch(() => null)) as Record<string, unknown> | null
  if (!b || typeof b !== 'object') throw new InvalidFilesRequestError()
  return b
}

// Un file in risposta, con `Range` a un solo intervallo (riprese e video).
async function send(c: Context, store: FilesStore, path: string, inline: boolean) {
  const file = await store.open(path)
  const name = file.name
  c.header('Content-Type', 'application/octet-stream')
  c.header('Accept-Ranges', 'bytes')
  c.header('Cache-Control', 'private, no-store')
  c.header(
    'Content-Disposition',
    `${inline ? 'inline' : 'attachment'}; filename="${name.replace(/[^\x20-\x7e]|["\\]/g, '_')}"; filename*=UTF-8''${encodeURIComponent(name)}`,
  )
  const range = c.req.header('range')?.match(/^bytes=(\d*)-(\d*)$/)
  if (range && (range[1] || range[2])) {
    const start = range[1] ? Number(range[1]) : Math.max(file.size - Number(range[2]), 0)
    const end = range[1] && range[2] ? Math.min(Number(range[2]), file.size - 1) : file.size - 1
    if (start > end || start >= file.size) {
      c.header('Content-Range', `bytes */${file.size}`)
      return c.body(null, 416)
    }
    c.header('Content-Range', `bytes ${start}-${end}/${file.size}`)
    c.header('Content-Length', String(end - start + 1))
    return c.body(file.stream({ start, end }), 206)
  }
  c.header('Content-Length', String(file.size))
  return c.body(file.stream())
}

export function filesRoutes({ store, links, publicUrl }: Deps) {
  const routes = new Hono()

  routes.get('/', async (c) => c.json(await store.list(c.req.query('path') ?? '/')))

  routes.post('/', async (c) => {
    const b = await body(c)
    return c.json(await store.info(await store.create(b.path, b.name, b.content)), 201)
  })

  routes.get('/content', async (c) => c.json(await store.readText(c.req.query('path'))))

  routes.put('/content', async (c) => {
    const b = await body(c)
    await store.writeText(b.path, b.content)
    return c.body(null, 204)
  })

  routes.post('/folders', async (c) => {
    const b = await body(c)
    return c.json(await store.info(await store.mkdir(b.path, b.name)), 201)
  })

  routes.post('/move', async (c) => {
    const b = await body(c)
    if (b.to === undefined && b.name === undefined) throw new InvalidFilesRequestError()
    return c.json(await store.info(await store.move(b.path, b.to, b.name)))
  })

  routes.delete('/', async (c) => {
    await store.remove(c.req.query('path'))
    return c.body(null, 204)
  })

  routes.get('/download', (c) => send(c, store, c.req.query('path') ?? '', false))

  routes.post('/link', async (c) => {
    const b = await body(c)
    const file = await store.info(b.path)
    if (file.kind !== 'file') throw new InvalidFilesRequestError()
    const { token, expiresAt } = links.create(file.path, b.ttlSeconds)
    const path = `/api/v1/downloads/files/shared/${token}`
    const origin =
      publicUrl ??
      `${c.req.header('x-forwarded-proto') ?? new URL(c.req.url).protocol.replace(':', '')}://${c.req.header('x-forwarded-host') ?? c.req.header('host') ?? new URL(c.req.url).host}`
    return c.json({ url: `${origin}${path}`, expiresAt })
  })

  // Senza login: vale la firma. Un link sbagliato o scaduto è 404, come un
  // file che non c'è, per non dire nulla a chi prova.
  routes.get('/shared/:token', async (c) => {
    const path = links.verify(c.req.param('token'))
    if (!path) throw new PathNotFoundError()
    return send(c, store, path, false)
  })

  return routes
}
