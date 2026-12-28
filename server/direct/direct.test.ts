// @vitest-environment node
import { describe, expect, it } from 'vitest'

import { createApp } from '../app.ts'
import { fakeQbt } from '../testing/fake-qbt.ts'
import type { RawDirectState } from './client.ts'
import { createDirectClient } from './client.ts'

const server = {
  id: 'a1',
  nome: 'data-pkgs',
  indirizzo: '192.0.2.1',
  porta: 2121,
  utente: '',
  cartella: '/data/pkgs',
  cifrato: false,
}
const raw: RawDirectState = {
  pausa: false,
  velocita: 50,
  spazio: 1000,
  captcha: { id: 7 },
  download: [
    {
      id: 1,
      nome: 'a.mkv',
      sito: 's.example',
      gruppo: 'attivo',
      stato: 'Scarica',
      totale: 100,
      percento: 60,
      fatti: 60,
      velocita: 50,
      restano: 1,
    },
    {
      id: 2,
      nome: 'b.zip',
      sito: 's.example',
      gruppo: 'finito',
      stato: 'Completato',
      totale: 9,
      archivio: {
        cartella: 'b',
        estratto: false,
        lavoro: { stato: 'attivo', percento: 45, errore: '', password: false },
      },
    },
    { id: 3, nome: 'c', sito: '', gruppo: 'errore', stato: 'Non riuscito', dettaglio: 'boh', totale: 0 },
    {
      id: 'archivio:d.rar',
      nome: 'd.rar',
      sito: '',
      gruppo: 'finito',
      stato: 'Nella cartella',
      totale: 5,
      fuori: true,
      archivio: { cartella: 'd', estratto: true, lavoro: null },
    },
  ],
  invii: [
    {
      id: 4,
      nome: 'b',
      server: 'data-pkgs',
      stato: 'errore',
      errore: 'C’è già',
      conflitto: true,
      file: 'x',
      totale: 10,
      fatti: 5,
      percento: 50,
      velocita: 0,
      restano: 0,
    },
  ],
  server: [server],
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const lei = (res: Response) => res.json() as Promise<any>

type Call = { path: string; method: string; headers: Headers; body: unknown }

function appWith(reply: () => Response) {
  const calls: Call[] = []
  const fetch = (async (url: string, init?: RequestInit) => {
    calls.push({
      path: new URL(url).pathname,
      method: init?.method ?? 'GET',
      headers: new Headers(init?.headers),
      body: init?.body ? JSON.parse(init.body as string) : undefined,
    })
    return reply()
  }) as typeof globalThis.fetch
  const app = createApp({
    qbt: fakeQbt({}, []),
    direct: createDirectClient({ url: 'http://scarica:8080', fetch }),
  })
  const act = (body: unknown) =>
    app.request('/api/v1/downloads/direct/actions', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    })
  return { app, act, calls }
}
const ok = () => Response.json({ ok: true })

describe('stato', () => {
  it('traduce link, archivi, invii e server', async () => {
    const { app } = appWith(() => Response.json(raw))
    const res = await app.request('/api/v1/downloads/direct')
    expect(res.status).toBe(200)
    const s = await lei(res)
    expect(s).toMatchObject({ paused: false, speed: 50, freeBytes: 1000, captcha: { id: 7, image: null } })
    expect(s.items.map((i: { id: string; group: string }) => [i.id, i.group])).toEqual([
      ['1', 'active'],
      ['2', 'done'],
      ['3', 'error'],
      ['archivio:d.rar', 'done'],
    ])
    expect(s.items[0]).toMatchObject({ percent: 60, downloaded: 60, etaSeconds: 1, archive: null })
    expect(s.items[1].archive).toEqual({
      folder: 'b',
      extracted: false,
      job: { state: 'active', percent: 45, error: null, needsPassword: false },
    })
    expect(s.items[2]).toMatchObject({ detail: 'boh', percent: null, external: false })
    expect(s.items[3]).toMatchObject({ external: true, archive: { extracted: true, job: null } })
    expect(s.transfers[0]).toMatchObject({ state: 'error', conflict: true, sent: 5, etaSeconds: null })
    expect(s.servers).toEqual([
      {
        id: 'a1',
        name: 'data-pkgs',
        host: '192.0.2.1',
        port: 2121,
        user: '',
        folder: '/data/pkgs',
        tls: false,
      },
    ])
  })

  it('senza invio FTP i server sono null', async () => {
    const { app } = appWith(() => Response.json({ ...raw, server: null }))
    expect((await lei(await app.request('/api/v1/downloads/direct'))).servers).toBeNull()
  })

  it('503 se la pagina non risponde o non è configurata', async () => {
    const giu = appWith(() => {
      throw new Error('giù')
    })
    for (const app of [
      giu.app,
      createApp({ qbt: fakeQbt({}, []) }),
      appWith(() => Response.json({ errore: 'x' }, { status: 502 })).app,
    ]) {
      const res = await app.request('/api/v1/downloads/direct')
      expect(res.status).toBe(503)
      expect((await lei(res)).error).toBe('direct_unreachable')
    }
  })
})

describe('azioni', () => {
  const ftp = {
    name: 'NAS',
    host: '192.0.2.1',
    port: 2121,
    user: 'u',
    password: 'p',
    folder: '/x',
    tls: true,
  }
  const pagina = {
    nome: 'NAS',
    indirizzo: '192.0.2.1',
    porta: 2121,
    utente: 'u',
    password: 'p',
    cartella: '/x',
    cifrato: true,
  }

  it.each([
    [{ action: 'add', text: 'https://a' }, '/api/aggiungi', { testo: 'https://a' }],
    [{ action: 'retry', id: '3' }, '/api/riprova', { id: 3 }],
    [{ action: 'remove', id: '3' }, '/api/rimuovi', { id: 3 }],
    [{ action: 'clean' }, '/api/pulisci', {}],
    [{ action: 'pause', paused: true }, '/api/pausa', { attiva: true }],
    [{ action: 'captcha', id: 7, text: 'x' }, '/api/captcha', { id: 7, testo: 'x' }],
    [{ action: 'extract', name: 'b.zip', password: 'p' }, '/api/estrai', { nome: 'b.zip', password: 'p' }],
    [{ action: 'cancelExtract', name: 'b.zip' }, '/api/annulla', { nome: 'b.zip' }],
    [
      { action: 'delete', id: 'archivio:d.rar', name: 'd.rar', withFolder: true },
      '/api/elimina',
      { id: 'archivio:d.rar', nome: 'd.rar', cartella: true },
    ],
    [{ action: 'send', path: '/b/x', serverId: 'a1' }, '/api/invia', { percorso: 'b/x', id: 'a1' }],
    [
      { action: 'send', path: '/b', server: ftp, save: true },
      '/api/invia',
      { percorso: 'b', ...pagina, salva: true },
    ],
    [{ action: 'cancelTransfer', id: 4 }, '/api/invii/annulla', { id: 4 }],
    [{ action: 'retryTransfer', id: 4, replace: true }, '/api/invii/riprova', { id: 4, sostituisci: true }],
    [{ action: 'removeTransfer', id: 4 }, '/api/invii/togli', { id: 4 }],
    [{ action: 'saveServer', id: 'a1', server: ftp }, '/api/server/salva', { id: 'a1', ...pagina }],
    [{ action: 'deleteServer', id: 'a1' }, '/api/server/elimina', { id: 'a1' }],
  ])('%o', async (action, path, body) => {
    const { act, calls } = appWith(ok)
    expect((await act(action)).status).toBe(204)
    expect(calls).toHaveLength(1)
    expect(calls[0]).toMatchObject({ path, method: 'POST', body })
    expect(calls[0].headers.get('x-scarica')).toBe('1')
  })

  it.each([
    null,
    {},
    { action: 'altro' },
    { action: 'add', text: '' },
    { action: 'send', path: '/b' },
    { action: 'cancelTransfer', id: 'x' },
    { action: 'saveServer', server: { ...ftp, port: 70_000 } },
  ])('rifiuta %o senza chiamare la pagina', async (action) => {
    const { act, calls } = appWith(ok)
    expect((await act(action)).status).toBe(400)
    expect(calls).toEqual([])
  })

  it('porta fino al client il motivo di un rifiuto', async () => {
    const { act } = appWith(() => Response.json({ errore: 'Lo sto già inviando' }, { status: 400 }))
    const res = await act({ action: 'clean' })
    expect(res.status).toBe(422)
    expect(await res.json()).toEqual({ error: 'direct_rejected', message: 'Lo sto già inviando' })
  })
})
