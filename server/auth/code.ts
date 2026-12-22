// Il codice valido adesso (AUTH-008): quello scelto dall'app, se c'è, o quello
// di AUTH_PASSWORD_HASH.
import type { Queryable } from '../db.ts'

export async function currentHash(db: Queryable, fallback: string) {
  const { rows } = await db.query<{ hash: string }>('select hash from auth_code')
  return rows[0]?.hash ?? fallback
}

export async function saveHash(db: Queryable, hash: string) {
  await db.query(
    `insert into auth_code (hash) values ($1)
     on conflict (id) do update set hash = excluded.hash, updated_at = now()`,
    [hash],
  )
}
