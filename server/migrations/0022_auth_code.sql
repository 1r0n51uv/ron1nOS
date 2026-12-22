-- Codice della dashboard scelto dall'app (AUTH-008). Una riga sola: se c'è
-- vince su AUTH_PASSWORD_HASH. Solo l'hash scrypt, come nel .env.
create table auth_code (
  id boolean primary key default true check (id),
  hash text not null,
  updated_at timestamptz not null default now()
);
