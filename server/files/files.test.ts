// @vitest-environment node
import { mkdir, mkdtemp, readFile, rm, symlink, writeFile } from 'node:fs/promises'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

import { afterEach, beforeEach, describe, expect, it } from 'vitest'

import { createApp } from '../app.ts'
import { fakeQbt, qbtTorrent } from '../testing/fake-qbt.ts'
import { createLinks } from './links.ts'
import { createFilesStore } from './store.ts'

let dir: string
let outside: string
let now = new Date('2026-11-30T10:00:00Z')

beforeEach(async () => {
  dir = await mkdtemp(join(tmpdir(), 'ron1nos-files-'))
  outside = await mkdtemp(join(tmpdir(), 'ron1nos-outside-'))
  await mkdir(join(dir, 'Film'))
  await writeFile(join(dir, 'Film', 'a.txt'), 'ciao')
  await writeFile(join(dir, 'b.bin'), Buffer.from([1, 0, 2]))
  await writeFile(join(outside, 'segreto.txt'), 'no')
  await symlink(outside, join(dir, 'fuga'))
})
afterEach(async () => {
  await rm(dir, { recursive: true, force: true })
  await rm(outside, { recursive: true, force: true })
})

function appFor(list = [qbtTorrent({ hash: 'a'.repeat(40), save_path: `${dir}/Film` })]) {
  return createApp({
    qbt: fakeQbt(
      { files: async () => [{ index: 0, name: 'a.txt', size: 4, progress: 1, priority: 1 }] },
      list,
    ),
    files: {
      store: createFilesStore(dir),
      links: createLinks('segreto', () => now),
      publicUrl: 'https://home.test',
    },
  })
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const lei = (res: Response) => res.json() as Promise<any>
const json = (method: string, body: unknown) => ({
  method,
  headers: { 'content-type': 'application/json' },
  body: JSON.stringify(body),
})
const url = (path: string, q = '') => `/api/v1/downloads/files${path}${q}`

describe('elenco', () => {
  it('prima le cartelle, poi i file', async () => {
    const res = await appFor().request(url('', '?path=/'))
    const { entries } = await lei(res)
    expect(entries.map((e: { name: string }) => e.name)).toEqual(['Film', 'fuga', 'b.bin'])
    expect(entries[0]).toMatchObject({ kind: 'folder', path: '/Film' })
    expect(entries[2]).toMatchObject({ kind: 'file', size: 3 })
  })

  it('non esce dalla radice, né con .. né con un link simbolico', async () => {
    const app = appFor()
    // `..` oltre la radice si ferma alla radice.
    expect((await lei(await app.request(url('', '?path=/../')))).path).toBe('/')
    expect((await app.request(url('', '?path=/Film/../../x'))).status).toBe(404)
    expect((await app.request(url('', '?path=/fuga'))).status).toBe(400)
    expect((await app.request(url('/content', '?path=/fuga/segreto.txt'))).status).toBe(400)
    expect((await app.request(url('', '?path=/nonce'))).status).toBe(404)
  })

  it('senza FILES_DIR risponde 503', async () => {
    const app = createApp({ qbt: fakeQbt() })
    const res = await app.request(url(''))
    expect(res.status).toBe(503)
    expect((await lei(res)).error).toBe('files_disabled')
  })
})

describe('testo', () => {
  it('legge e riscrive un file di testo', async () => {
    const app = appFor()
    expect((await lei(await app.request(url('/content', '?path=/Film/a.txt')))).content).toBe('ciao')
    const put = await app.request(url('/content'), json('PUT', { path: '/Film/a.txt', content: 'nuovo' }))
    expect(put.status).toBe(204)
    expect(await readFile(join(dir, 'Film', 'a.txt'), 'utf8')).toBe('nuovo')
  })

  it('rifiuta i file binari', async () => {
    const res = await appFor().request(url('/content', '?path=/b.bin'))
    expect(res.status).toBe(415)
  })
})

describe('cartelle, rinomina, sposta, elimina', () => {
  it('crea una cartella e rifiuta un nome doppio o con barre', async () => {
    const app = appFor()
    const ok = await app.request(url('/folders'), json('POST', { path: '/', name: 'Serie' }))
    expect(ok.status).toBe(201)
    expect((await lei(ok)).path).toBe('/Serie')
    expect((await app.request(url('/folders'), json('POST', { path: '/', name: 'Serie' }))).status).toBe(409)
    expect((await app.request(url('/folders'), json('POST', { path: '/', name: 'a/b' }))).status).toBe(400)
  })

  it('crea un file, vuoto o con un testo, senza sostituirne uno', async () => {
    const app = appFor()
    const vuoto = await app.request(url(''), json('POST', { path: '/', name: 'nota.txt' }))
    expect(vuoto.status).toBe(201)
    expect(await lei(vuoto)).toMatchObject({ path: '/nota.txt', kind: 'file', size: 0 })
    await app.request(url(''), json('POST', { path: '/Film', name: 'b.txt', content: 'due' }))
    expect(await readFile(join(dir, 'Film', 'b.txt'), 'utf8')).toBe('due')
    expect((await app.request(url(''), json('POST', { path: '/Film', name: 'a.txt' }))).status).toBe(409)
    expect(await readFile(join(dir, 'Film', 'a.txt'), 'utf8')).toBe('ciao')
    for (const body of [
      { path: '/', name: '../x' },
      { path: '/fuga', name: 'x' },
      { path: '/', name: 'x', content: 3 },
    ]) {
      expect((await app.request(url(''), json('POST', body))).status).toBe(400)
    }
  })

  it('rinomina e sposta', async () => {
    const app = appFor()
    const r = await app.request(url('/move'), json('POST', { path: '/Film/a.txt', name: 'z.txt' }))
    expect((await lei(r)).path).toBe('/Film/z.txt')
    const m = await app.request(url('/move'), json('POST', { path: '/Film/z.txt', to: '/' }))
    expect((await lei(m)).path).toBe('/z.txt')
    expect(await readFile(join(dir, 'z.txt'), 'utf8')).toBe('ciao')
  })

  it('non sposta una cartella in se stessa né la radice', async () => {
    const app = appFor()
    await mkdir(join(dir, 'Film', 'sotto'))
    expect((await app.request(url('/move'), json('POST', { path: '/Film', to: '/Film/sotto' }))).status).toBe(
      400,
    )
    expect((await app.request(url('/move'), json('POST', { path: '/', name: 'x' }))).status).toBe(400)
    expect((await app.request(url('', '?path=/'), { method: 'DELETE' })).status).toBe(400)
  })

  it('elimina file e cartelle', async () => {
    const app = appFor()
    expect((await app.request(url('', '?path=/Film'), { method: 'DELETE' })).status).toBe(204)
    expect((await app.request(url('', '?path=/Film'))).status).toBe(404)
  })
})

describe('download e link', () => {
  it('scarica un file, anche a intervalli', async () => {
    const app = appFor()
    const res = await app.request(url('/download', '?path=/Film/a.txt'))
    expect(res.headers.get('content-disposition')).toContain('attachment; filename="a.txt"')
    expect(await res.text()).toBe('ciao')
    const part = await app.request(url('/download', '?path=/Film/a.txt'), { headers: { range: 'bytes=1-2' } })
    expect(part.status).toBe(206)
    expect(part.headers.get('content-range')).toBe('bytes 1-2/4')
    expect(await part.text()).toBe('ia')
  })

  it('il link firmato si apre, poi scade', async () => {
    const app = appFor()
    const res = await app.request(url('/link'), json('POST', { path: '/Film/a.txt', ttlSeconds: 3600 }))
    const link = await lei(res)
    expect(link.url.startsWith('https://home.test/api/v1/downloads/files/shared/')).toBe(true)
    expect(link.expiresAt).toBe('2026-11-30T11:00:00.000Z')
    const path = link.url.replace('https://home.test', '')
    expect(await (await app.request(path)).text()).toBe('ciao')
    now = new Date('2026-11-30T11:00:01Z')
    expect((await app.request(path)).status).toBe(404)
    now = new Date('2026-11-30T10:00:00Z')
  })

  it('un link manomesso non vale; una cartella non ha link', async () => {
    const app = appFor()
    const { url: link } = await lei(await app.request(url('/link'), json('POST', { path: '/b.bin' })))
    const [payload] = link.split('/shared/')[1].split('.')
    expect((await app.request(url(`/shared/${payload}.xxxx`))).status).toBe(404)
    expect((await app.request(url('/link'), json('POST', { path: '/Film' }))).status).toBe(400)
    expect((await app.request(url('/link'), json('POST', { path: '/b.bin', ttlSeconds: 5 }))).status).toBe(
      400,
    )
  })
})

describe('dettaglio torrent', () => {
  it('dà il percorso di ogni file per il file manager', async () => {
    const res = await appFor().request(`/api/v1/downloads/${'a'.repeat(40)}`)
    expect((await lei(res)).files[0].path).toBe('/Film/a.txt')
  })
})
