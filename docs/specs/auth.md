# Login

Prefisso ID: `AUTH` · Label: `mod:auth`

Oggi la dashboard non ha login: chi è nella tailnet vede tutto. Con il
modulo Documenti ([documents.md](documents.md)) servono dati che non
devono bastare la rete per leggerli, quindi la dashboard e le sue API
passano dietro un login. Vale per tutti i moduli, non solo per Documenti.

Un solo utente, il proprietario. L'accesso resta comunque solo dalla
tailnet via Caddy: il login si aggiunge, non sostituisce Tailscale.

Non fa, per ora: più utenti, ruoli, login con Apple/Google, 2FA.

**Stato del documento: confermato il 2026-10-22.** Mockup della pagina
di login nel
[canvas Modulo Documenti](https://claude.ai/artifact/5qreuPuuYCu468dGvmbULg).

## Requisiti

#### AUTH-001 · Pagina di login

Stato: fatto (#97)

Accettazione:

- [ ] Senza sessione valida ogni pagina porta a `/login`, con il solo
      campo del codice e il marchio ron1n.
- [ ] Dopo il login si torna alla pagina richiesta.
- [ ] Codice sbagliato: `Codice non valido`, senza dire altro.
- [ ] `Esci` nelle impostazioni chiude la sessione.

#### AUTH-002 · Sessione web

Stato: fatto (#98)

Accettazione:

- [ ] La password si confronta con l'hash `AUTH_PASSWORD_HASH` (scrypt,
      `node:crypto`) nel `.env`; uno script `npm run auth:hash` lo genera.
- [ ] La sessione è un cookie `HttpOnly`, `Secure`, `SameSite=Strict`,
      con un id casuale salvato (come hash) in Postgres.
- [ ] Durata 30 giorni, rinnovata a ogni uso; le sessioni si possono
      chiudere tutte dalle impostazioni.
- [ ] Le richieste che cambiano dati controllano l'header `Origin`.

#### AUTH-003 · API protette

Stato: fatto (#99)

Accettazione:

- [ ] Tutte le rotte `/api/v1/*` rispondono `401` senza sessione o
      token, tranne `GET /api/v1/health` e `POST /api/v1/auth/login`.
- [ ] Rotte `POST /auth/login`, `POST /auth/logout`, `GET /auth/me` in
      `api/openapi.yaml`.
- [ ] I test e2e entrano con un login fatto una volta per tutta la suite.

#### AUTH-004 · Limite ai tentativi

Stato: fatto (#100)

Accettazione:

- [ ] Dopo 5 codici sbagliati in 15 minuti dallo stesso indirizzo il
      login risponde `429` per 15 minuti.
- [ ] I tentativi falliti finiscono nei log senza la password.

#### AUTH-005 · Token per l'app iOS

Stato: fatto (#206)

Accettazione:

- [x] Dalle impostazioni si crea un token con un nome (`iPhone`), mostrato
      una volta sola; in Postgres se ne salva solo l'hash.
- [x] L'app lo manda come `Authorization: Bearer`; vale per tutte le
      rotte come la sessione web. Un token sbagliato risponde 401 senza
      ripiegare sul cookie.
- [x] Elenco dei token con ultimo uso (aggiornato al più una volta l'ora)
      e revoca.

#### AUTH-006 · Token di questo telefono

Stato: fatto (#218)

L'app iOS segna nell'elenco il token del telefono e lo revoca con `Esci da
questo iPhone` (IOS-092).

Accettazione:

- [x] `GET /auth/tokens` segna con `current: true` il token della
      richiesta (`Authorization: Bearer`); dal sito, con il cookie, tutti
      `false`.

#### AUTH-007 · Codice a 4 cifre

Stato: fatto

Al posto della password lunga si entra con un codice di 4 cifre, comodo da
digitare sul tablet. Il resto non cambia: stesso hash scrypt in
`AUTH_PASSWORD_HASH`, stessa sessione, stesso limite ai tentativi.

Accettazione:

- [x] La pagina di login ha il solo campo `Codice`, con tastiera numerica;
      alla quarta cifra il codice parte da solo, e se è sbagliato il campo
      si svuota.
- [x] Codice sbagliato: `Codice non valido`, senza dire altro.
- [x] Il backend accetta solo 4 cifre (`^[0-9]{4}$`); `npm run auth:hash`
      chiede un codice di 4 cifre.
- [x] La pagina di login si adatta anche a un tablet in verticale.

Chi aveva già un `AUTH_PASSWORD_HASH` di una password lunga deve generarne
uno nuovo: la vecchia password non entra più.

#### AUTH-008 · Reimpostare il codice

Stato: in corso · Richiesta del proprietario il 2026-12-22

Chi ha dimenticato il codice ne sceglie uno nuovo dall'app iOS.

Accettazione:

- [ ] `PUT /auth/code` accetta 4 cifre senza chiedere quelle vecchie.
- [ ] Passa solo con la prova di Cloudflare Access: firma, applicazione,
      emittente e scadenza del JWT, non il solo header.
- [ ] Senza `ACCESS_TEAM` e `ACCESS_AUD` la rotta risponde 409.
- [ ] Il codice nuovo vale subito e ovunque, al posto di `AUTH_PASSWORD_HASH`;
      nel database c'è solo il suo hash.
- [ ] Le altre sessioni si chiudono; i token dell'app e di Chopper restano.

Chi ha la chiave di Access dell'app può quindi cambiare il codice: è il
prezzo per poterlo recuperare.

## Decisioni

Prese il 2026-10-22.

1. **Login generale** al posto di un PIN del solo modulo Documenti
   (decisione 5 di [documents.md](documents.md)).
