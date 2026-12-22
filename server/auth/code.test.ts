// @vitest-environment node
import { createSign, generateKeyPairSync } from 'node:crypto'

import { afterAll, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest'

import { createApp } from '../app.ts'
import { testDb } from '../testing/db.ts'
import { fakeQbt } from '../testing/fake-qbt.ts'
import { createAccessVerifier } from './access.ts'
import { hashPassword } from './password.ts'
import { createToken } from './tokens.ts'

const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 })
const altra = generateKeyPairSync('rsa', { modulusLength: 2048 })
const b64 = (v: unknown) => Buffer.from(JSON.stringify(v)).toString('base64url')
const ora = () => Math.floor(Date.now() / 1000)

function jwt(claims: object = {}, head: object = {}, chiave = privateKey) {
  const parti = `${b64({ alg: 'RS256', kid: 'k1', ...head })}.${b64({
    iss: 'https://casa.cloudflareaccess.com',
    aud: ['aud-casa'],
    exp: ora() + 60,
    common_name: 'app.access',
    ...claims,
  })}`
  return `${parti}.${createSign('sha256').update(parti).sign(chiave).toString('base64url')}`
}

const certs = vi.fn(async () =>
  Response.json({ keys: [{ ...publicKey.export({ format: 'jwk' }), kid: 'k1', alg: 'RS256' }] }),
) as unknown as typeof fetch
const access = createAccessVerifier({ team: 'casa', audience: 'aud-casa' }, { fetch: certs })

let db: Awaited<ReturnType<typeof testDb>>
let passwordHash: string
beforeAll(async () => {
  db = await testDb()
  passwordHash = await hashPassword('4827')
})
afterAll(() => db.drop())
beforeEach(async () => {
  await db.query('delete from auth_code')
  await db.query('delete from auth_sessions')
  await db.query('delete from auth_tokens')
})

const app = (auth: object = { access }) =>
  createApp({ qbt: fakeQbt(), database: { db, status: () => 'ok' }, auth: { passwordHash, ...auth } })
const invia = (a: ReturnType<typeof app>, metodo: string, path: string, body: unknown, headers = {}) =>
  a.request(path, {
    method: metodo,
    headers: { 'content-type': 'application/json', ...headers },
    body: JSON.stringify(body),
  })
const reimposta = (a: ReturnType<typeof app>, code: unknown, assertion?: string, headers = {}) =>
  invia(
    a,
    'PUT',
    '/api/v1/auth/code',
    { code },
    {
      ...(assertion ? { 'cf-access-jwt-assertion': assertion } : {}),
      ...headers,
    },
  )
const entra = (a: ReturnType<typeof app>, password: string) =>
  invia(a, 'POST', '/api/v1/auth/login', { password })
const cookieOf = (res: Response) => res.headers.get('set-cookie')?.split(';')[0] ?? ''

describe('reimpostare il codice (AUTH-008)', () => {
  it('con la prova di Access il codice nuovo vale al posto del vecchio', async () => {
    const a = app()
    const vecchia = cookieOf(await entra(a, '4827'))
    const { token } = await createToken(db, 'Chopper')
    const res = await reimposta(a, '1590', jwt())
    expect(res.status).toBe(200)
    const me = (headers: Record<string, string>) => a.request('/api/v1/auth/me', { headers })
    expect((await me({ cookie: cookieOf(res) })).status).toBe(200)
    expect((await me({ cookie: vecchia })).status).toBe(401)
    expect((await me({ authorization: `Bearer ${token}` })).status).toBe(200)
    expect((await entra(a, '4827')).status).toBe(401)
    // Vale anche per un backend riavviato: sta nel database.
    expect((await entra(app(), '1590')).status).toBe(200)
    const { rows } = await db.query<{ hash: string }>('select hash from auth_code')
    expect(rows).toHaveLength(1)
    expect(rows[0].hash).toMatch(/^scrypt\$/)
  })

  it('senza una prova valida non cambia niente', async () => {
    const a = app()
    const [testa, corpo] = jwt().split('.')
    for (const prova of [
      undefined,
      'non.un.jwt',
      jwt({}, {}, altra.privateKey),
      jwt({ aud: ['altra-app'] }),
      jwt({ iss: 'https://altri.cloudflareaccess.com' }),
      jwt({ exp: ora() - 3600 }),
      jwt({ exp: undefined }),
      jwt({ nbf: ora() + 3600 }),
      jwt({}, { kid: 'sconosciuto' }),
      `${b64({ alg: 'none', kid: 'k1' })}.${corpo}.x`,
      `${testa}.${corpo}.`,
    ]) {
      const res = await reimposta(a, '1590', prova)
      expect(res.status, prova).toBe(403)
      expect(res.headers.get('set-cookie')).toBeNull()
    }
    expect((await entra(a, '4827')).status).toBe(200)
  })

  it('solo 4 cifre, solo dalla stessa origine, solo se è attiva', async () => {
    const a = app()
    for (const code of ['123', '12345', 'abcd', 1234]) {
      expect((await reimposta(a, code, jwt())).status).toBe(400)
    }
    expect((await reimposta(a, '1590', jwt(), { origin: 'https://altrove.it' })).status).toBe(403)
    expect((await reimposta(app({}), '1590', jwt())).status).toBe(409)
    expect((await reimposta(app({ access, passwordHash: undefined }), '1590', jwt())).status).toBe(409)
  })
})
