// Prova che una richiesta è passata da Cloudflare Access (AUTH-008). Access
// firma ogni richiesta con un JWT in `Cf-Access-Jwt-Assertion`; qui si
// controllano firma, applicazione, emittente e scadenza. Il solo header non
// basta: chi sta sulla rete Docker del server può scriverne uno qualsiasi.
import { createPublicKey, verify, type JsonWebKey, type KeyObject } from 'node:crypto'

export type AccessConfig = { team: string; audience: string }
// Chi è entrato (email o service token), o null se la prova non vale.
export type AccessVerifier = (assertion: string | undefined) => Promise<string | null>

type Jwk = JsonWebKey & { kid?: string }
type Claims = {
  aud?: string | string[]
  iss?: string
  exp?: number
  nbf?: number
  email?: string
  common_name?: string
}

const KEYS_MAX_AGE_MS = 60 * 60_000
// Un kid sconosciuto fa rileggere le chiavi, ma non a ogni richiesta.
const KEYS_MIN_AGE_MS = 30_000
const CLOCK_SKEW_S = 30

const decode = (part: string) => JSON.parse(Buffer.from(part, 'base64url').toString('utf8')) as unknown

export function createAccessVerifier(
  { team, audience }: AccessConfig,
  { fetch: load = fetch, now = Date.now }: { fetch?: typeof fetch; now?: () => number } = {},
): AccessVerifier {
  const issuer = `https://${team}.cloudflareaccess.com`
  let keys = new Map<string, KeyObject>()
  let loadedAt = 0

  async function key(kid: string) {
    const age = now() - loadedAt
    if (age > KEYS_MAX_AGE_MS || (!keys.has(kid) && age > KEYS_MIN_AGE_MS)) {
      const res = await load(`${issuer}/cdn-cgi/access/certs`, { signal: AbortSignal.timeout(10_000) })
      if (!res.ok) throw new Error(`chiavi di Access: ${res.status}`)
      const body = (await res.json()) as { keys?: Jwk[] }
      keys = new Map(
        (body.keys ?? []).flatMap((k) =>
          k.kid && k.kty === 'RSA' ? [[k.kid, createPublicKey({ key: k, format: 'jwk' })]] : [],
        ),
      )
      loadedAt = now()
    }
    return keys.get(kid)
  }

  return async (assertion) => {
    const [head, body, signature, extra] = assertion?.split('.') ?? []
    if (!head || !body || !signature || extra !== undefined) return null
    try {
      const { alg, kid } = decode(head) as { alg?: string; kid?: string }
      if (alg !== 'RS256' || !kid) return null
      const publicKey = await key(kid)
      const signed = Buffer.from(`${head}.${body}`)
      if (!publicKey || !verify('sha256', signed, publicKey, Buffer.from(signature, 'base64url'))) return null
      const claims = decode(body) as Claims
      const seconds = now() / 1000
      if (claims.iss !== issuer || ![claims.aud].flat().includes(audience)) return null
      if (typeof claims.exp !== 'number' || claims.exp < seconds - CLOCK_SKEW_S) return null
      if (typeof claims.nbf === 'number' && claims.nbf > seconds + CLOCK_SKEW_S) return null
      return claims.email || claims.common_name || null
    } catch (err) {
      console.warn(`prova di Access non verificata: ${(err as Error).message}`)
      return null
    }
  }
}
