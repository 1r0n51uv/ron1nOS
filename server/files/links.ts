// Link di download diretto (DL-013): `<carico>.<firma>`, con il carico
// (percorso e scadenza) in base64url e la firma HMAC-SHA256. Si aprono senza
// login finché non scadono; non si possono revocare, se non cambiando il
// segreto (FILES_LINK_SECRET).
import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto'

export const DEFAULT_TTL_SECONDS = 24 * 60 * 60
export const MAX_TTL_SECONDS = 30 * 24 * 60 * 60

export class InvalidLinkTtlError extends Error {}

export type Links = ReturnType<typeof createLinks>

export function createLinks(secret = randomBytes(32).toString('hex'), now: () => Date = () => new Date()) {
  const sign = (payload: string) => createHmac('sha256', secret).update(payload).digest('base64url')

  return {
    create(path: string, ttlSeconds: unknown = DEFAULT_TTL_SECONDS) {
      if (
        typeof ttlSeconds !== 'number' ||
        !Number.isInteger(ttlSeconds) ||
        ttlSeconds < 60 ||
        ttlSeconds > MAX_TTL_SECONDS
      ) {
        throw new InvalidLinkTtlError()
      }
      const expires = Math.floor(now().getTime() / 1000) + ttlSeconds
      const payload = Buffer.from(JSON.stringify({ p: path, e: expires })).toString('base64url')
      return { token: `${payload}.${sign(payload)}`, expiresAt: new Date(expires * 1000).toISOString() }
    },

    // Il percorso del token, o null se la firma è sbagliata o è scaduto.
    verify(token: string): string | null {
      const [payload, signature, extra] = token.split('.')
      if (!payload || !signature || extra !== undefined) return null
      const expected = Buffer.from(sign(payload))
      const given = Buffer.from(signature)
      if (given.length !== expected.length || !timingSafeEqual(given, expected)) return null
      try {
        const { p, e } = JSON.parse(Buffer.from(payload, 'base64url').toString()) as {
          p: unknown
          e: unknown
        }
        if (typeof p !== 'string' || typeof e !== 'number' || e * 1000 <= now().getTime()) return null
        return p
      } catch {
        return null
      }
    },
  }
}
