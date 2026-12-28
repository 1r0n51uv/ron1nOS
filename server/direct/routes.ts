// Link, archivi e invii FTP (DL-014), sotto /api/v1/downloads/direct: lo stato
// in una lettura sola e un'unica rotta per le azioni.
import { Hono } from 'hono'
import { z } from 'zod'

import type { DirectClient } from './client.ts'
import { DirectUnreachableError } from './client.ts'

export class InvalidDirectActionError extends Error {}

const text = (max: number) => z.string().max(max)
const id = text(300).min(1)
const transfer = z.number().int().nonnegative()
const name = text(255).min(1)

const server = z.object({
  name: text(60).default(''),
  host: text(255).min(1),
  port: z.number().int().min(1).max(65_535).default(21),
  user: text(255).default(''),
  // Vuota su un server salvato: resta quella di prima.
  password: text(255).default(''),
  folder: text(1000).default(''),
  tls: z.boolean().default(false),
})

const schema = z.discriminatedUnion('action', [
  z.object({ action: z.literal('add'), text: text(60_000).min(1) }),
  z.object({ action: z.literal('retry'), id }),
  z.object({ action: z.literal('remove'), id }),
  z.object({ action: z.literal('clean') }),
  z.object({ action: z.literal('pause'), paused: z.boolean() }),
  z.object({ action: z.literal('captcha'), id: transfer, text: text(200).min(1) }),
  z.object({ action: z.literal('extract'), name, password: text(255).optional() }),
  z.object({ action: z.literal('cancelExtract'), name }),
  z.object({ action: z.literal('delete'), id, name, withFolder: z.boolean().default(false) }),
  z.object({
    action: z.literal('send'),
    path: text(4096).min(1),
    serverId: id.optional(),
    server: server.optional(),
    save: z.boolean().default(false),
  }),
  z.object({ action: z.literal('cancelTransfer'), id: transfer }),
  z.object({ action: z.literal('retryTransfer'), id: transfer, replace: z.boolean().default(false) }),
  z.object({ action: z.literal('removeTransfer'), id: transfer }),
  z.object({ action: z.literal('saveServer'), id: id.optional(), server }),
  z.object({ action: z.literal('deleteServer'), id }),
])
export type DirectAction = z.infer<typeof schema>

// Gli id dei link sono numeri per la pagina; quelli degli archivi trovati
// nella cartella no, e lì contano solo per nome.
const linkId = (value: string) => (/^\d{1,15}$/.test(value) ? Number(value) : value)

const serverBody = (s: z.infer<typeof server>) => ({
  nome: s.name,
  indirizzo: s.host,
  porta: s.port,
  utente: s.user,
  password: s.password,
  cartella: s.folder,
  cifrato: s.tls,
})

export function toRequest(a: DirectAction): [path: string, body: Record<string, unknown>] {
  switch (a.action) {
    case 'add':
      return ['/api/aggiungi', { testo: a.text }]
    case 'retry':
      return ['/api/riprova', { id: linkId(a.id) }]
    case 'remove':
      return ['/api/rimuovi', { id: linkId(a.id) }]
    case 'clean':
      return ['/api/pulisci', {}]
    case 'pause':
      return ['/api/pausa', { attiva: a.paused }]
    case 'captcha':
      return ['/api/captcha', { id: a.id, testo: a.text }]
    case 'extract':
      return ['/api/estrai', { nome: a.name, password: a.password }]
    case 'cancelExtract':
      return ['/api/annulla', { nome: a.name }]
    case 'delete':
      return ['/api/elimina', { id: linkId(a.id), nome: a.name, cartella: a.withFolder }]
    case 'send': {
      if (!a.server && !a.serverId) throw new InvalidDirectActionError()
      // I percorsi del file manager partono da `/`, quelli della pagina no.
      const body: Record<string, unknown> = { percorso: a.path.replace(/^\/+/, '') }
      if (a.serverId) body.id = a.serverId
      if (a.server) Object.assign(body, serverBody(a.server), { salva: a.save })
      return ['/api/invia', body]
    }
    case 'cancelTransfer':
      return ['/api/invii/annulla', { id: a.id }]
    case 'retryTransfer':
      return ['/api/invii/riprova', { id: a.id, sostituisci: a.replace }]
    case 'removeTransfer':
      return ['/api/invii/togli', { id: a.id }]
    case 'saveServer':
      return ['/api/server/salva', { ...(a.id && { id: a.id }), ...serverBody(a.server) }]
    case 'deleteServer':
      return ['/api/server/elimina', { id: a.id }]
  }
}

export function directRoutes({ client }: { client?: DirectClient }) {
  const routes = new Hono()
  const ready = () => {
    if (!client) throw new DirectUnreachableError('Scarica non configurato')
    return client
  }

  routes.get('/', async (c) => c.json(await ready().state()))

  routes.post('/actions', async (c) => {
    const parsed = schema.safeParse(await c.req.json().catch(() => null))
    if (!parsed.success) throw new InvalidDirectActionError()
    await ready().act(...toRequest(parsed.data))
    return c.body(null, 204)
  })

  return routes
}
