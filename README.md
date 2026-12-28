<div align="center">

<img src="ios/Icon.png" width="112" alt="Sigillo di ron1nOS">

# ron1nOS

**La dashboard dell’homelab: pasti, allenamento, documenti, server e download in un’unica schermata.**

[![CI](https://img.shields.io/github/actions/workflow/status/1r0n51uv/ron1nOS/ci.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/1r0n51uv/ron1nOS/actions/workflows/ci.yml)
[![immagine Docker](https://img.shields.io/github/actions/workflow/status/1r0n51uv/ron1nOS/release.yml?branch=main&label=immagine%20Docker&style=for-the-badge)](https://github.com/1r0n51uv/ron1nOS/actions/workflows/release.yml)
[![app iOS](https://img.shields.io/github/actions/workflow/status/1r0n51uv/ron1nOS/ios.yml?branch=main&label=app%20iOS&style=for-the-badge)](https://github.com/1r0n51uv/ron1nOS/actions/workflows/ios.yml)

[![Ultimo commit](https://img.shields.io/github/last-commit/1r0n51uv/ron1nOS?label=ultimo%20commit&style=flat-square)](https://github.com/1r0n51uv/ron1nOS/commits/main)
[![Commit al mese](https://img.shields.io/github/commit-activity/m/1r0n51uv/ron1nOS?label=commit%20al%20mese&style=flat-square)](https://github.com/1r0n51uv/ron1nOS/commits/main)
[![React](https://img.shields.io/badge/React-19-61DAFB?style=flat-square&logo=react&logoColor=black)](https://react.dev)
[![TypeScript](https://img.shields.io/badge/TypeScript-6-3178C6?style=flat-square&logo=typescript&logoColor=white)](https://www.typescriptlang.org)
[![Hono](https://img.shields.io/badge/Hono-4-E36002?style=flat-square&logo=hono&logoColor=white)](https://hono.dev)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?style=flat-square&logo=postgresql&logoColor=white)](https://www.postgresql.org)
[![Docker](https://img.shields.io/badge/Docker-ghcr.io-2496ED?style=flat-square&logo=docker&logoColor=white)](#deploy)
[![Schermo](https://img.shields.io/badge/Schermo-desktop-555?style=flat-square)](#-funzionalità)
[![Lingua](https://img.shields.io/badge/Lingua-italiano-009246?style=flat-square)](#-funzionalità)

[Installazione](#deploy) · [API](api/openapi.yaml) · [App iOS](ios/README.md) · [Novità](CHANGELOG.md)

![La dashboard](docs/screenshots/dashboard.jpg)

</div>

---

ron1nOS è la dashboard dell'homelab [ron1n](https://github.com/1r0n51uv/ron1n). Gira sul mini PC di casa, dietro Cloudflare Access, e ha un'API sola per il web e per l'[app iOS](ios/README.md). Lo stile è liquid glass su nero, con un solo accento rosso usato come segnale.

## ✨ Funzionalità

### Dashboard

- **Griglia libera**: i widget si spostano, si ridimensionano e si tolgono in modalità modifica. Il layout si salva sul server.
- **Riepilogo in testata**: cosa è acceso, cosa non va e cosa manca alla giornata.
- **Aspetto**: sfondo, profondità del vetro e densità, con rispetto di movimento e trasparenza ridotti.

### Nutrizione

- **Diario** dei pasti del giorno, con kcal, macro, acqua, caffeina e integratori.
- **Piano**: pasti pianificati, template e settimana tipo programmata fino a una data.
- **Ricette** con procedimento, categorie e foto generate dall'agente image-chef del [dojo](https://github.com/1r0n51uv/ron1n-dojo), e **lista della spesa** ricavata dal piano.
- **YAZIO**: diario, prodotti e ricette preferite sincronizzati. **Andamento** su 30 e 90 giorni.

### Allenamento

- **Import** del CSV di Liftin', storico delle sessioni e pagina di ogni esercizio con la foto.
- **Record**, massimale stimato, gruppi muscolari e costanza per settimana.

### Documenti

- **Archivio cifrato** di documenti e allegati, con tipi personalizzati, titolare e documenti in evidenza.
- **Scadenze** con preavviso, copia rapida dei valori e PDF di riepilogo.

### Server e download

- **Server**: CPU, RAM, disco, temperatura, rete e i container che consumano di più, da Glances.
- **Download**: i torrent di qBittorrent, con una procedura guidata per aggiungerne uno e scegliere i file.
- **File** (dall'API, usati dall'app iOS): file manager dei download, link diretti a scadenza, download da link, estrazione degli archivi e invii FTP (con lo stack `pyload` dell'hub).

### Accesso

- **Codice a 4 cifre**, sessioni e token revocabili. Si installa come app (PWA).

> [!NOTE]
> Peso, Casa, Container e Note hanno ancora dati dimostrativi: si collegano alla loro sorgente uno alla volta ([moduli](src/modules/README.md), [specifiche](docs/specs/README.md)). Il layout è solo desktop, da 1024 px.

## 📸 Screenshot

Tutti gli screenshot usano dati di esempio.

|                      Pasti                      |                         Andamento                         |
| :---------------------------------------------: | :-------------------------------------------------------: |
| ![Pasti del giorno](docs/screenshots/pasti.jpg) | ![Andamento di 30 giorni](docs/screenshots/andamento.jpg) |

|                       Ricette e spesa                        |                   Allenamenti                    |
| :----------------------------------------------------------: | :----------------------------------------------: |
| ![Ricette e lista della spesa](docs/screenshots/ricette.jpg) | ![Allenamenti](docs/screenshots/allenamenti.jpg) |

|                  Documenti                   |                    Impostazioni                    |
| :------------------------------------------: | :------------------------------------------------: |
| ![Documenti](docs/screenshots/documenti.jpg) | ![Impostazioni](docs/screenshots/impostazioni.jpg) |

## Deploy

L'immagine Docker (backend Node sulla porta 8080, con la SPA) viene pubblicata su
`ghcr.io/1r0n51uv/ron1nos:main` a ogni push su `main`; `sha-<commit>` resta
per il rollback. Sul server gira come
stack in `ron1n/infra`, aggiornato da Watchtower.

## Stack

React 19, TypeScript, Vite, Tailwind CSS 4, componenti shadcn/ui (Radix),
TanStack Query, React Router.

## Sviluppo

```sh
npm install
cp .env.example .env
node e2e/fake-qbittorrent.ts   # qBittorrent finto sulla 18080, se non ne hai uno vero
docker run -d --name ron1nos-pg -p 5432:5432 \
  -e POSTGRES_USER=ron1nos -e POSTGRES_PASSWORD=ron1nos postgres:16-alpine   # Postgres per test ed e2e
npm run dev:server   # backend su http://localhost:8080
npm run dev          # http://localhost:5173, /api inoltrato al backend
npm run build        # dist/ (SPA) e dist-server/ (backend)
```

### Backend

`server/` è il backend (Hono su Node): serve la build della SPA e l'API JSON
sotto `/api/v1`, la stessa che userà l'app iOS. Il contratto è in
[`api/openapi.yaml`](api/openapi.yaml); ogni rotta nuova si aggiunge lì e
nei test. Le credenziali dei servizi (qBittorrent…) arrivano da variabili
d'ambiente e non escono mai dal backend. Nel frontend i `data.ts` chiamano
l'API con `api` di `src/lib/api.ts`, che trasforma gli errori in `ApiError`
(`code` come `qbittorrent_unreachable`). Variabili in
[`.env.example`](.env.example).

Il modulo Nutrizione ha dati propri in Postgres (`DATABASE_URL`). Le
migrazioni sono file SQL in [`server/migrations`](server/migrations),
numerati (`0002_…sql`) e applicati in ordine all'avvio; quelle già fatte
sono in `schema_migrations` e non si rifanno. Una migrazione già rilasciata
non si modifica: se ne aggiunge una nuova. Se Postgres non risponde il
backend parte lo stesso, riprova da solo e il modulo risponde
`database_unavailable` (503). I test del backend e gli e2e usano un
Postgres vero: in CI è il servizio del job, in locale quello del comando
sopra (`TEST_DATABASE_URL` ed `E2E_DATABASE_URL` per cambiarlo); ogni file
di test lavora in uno schema suo.

YAZIO passa solo da [`server/yazio`](server/yazio): login con password
grant, token cifrati in Postgres con `YAZIO_TOKEN_KEY`, risposte validate con
zod (un formato cambiato diventa `yazio_format_changed`), nuovi tentativi
su 429, 5xx e rete. I test usano il YAZIO finto di
`server/testing/fake-yazio.ts` (negli e2e su `e2e/fake-yazio.ts`), mai quello
vero; le prove con l'account vero
si fanno a mano con [`scripts/yazio-probe`](scripts/yazio-probe/README.md).

### Qualità del codice

| Comando                | Cosa fa                                                        |
| ---------------------- | -------------------------------------------------------------- |
| `npm run format`       | formatta tutto con Prettier (ordina anche le classi Tailwind)  |
| `npm run format:check` | controlla il formato senza modificare                          |
| `npm run lint`         | ESLint, zero warning ammessi                                   |
| `npm run typecheck`    | TypeScript su app, backend, config ed e2e                      |
| `npm test`             | test unitari e di componente con Vitest e Testing Library      |
| `npm run test:e2e`     | test end-to-end con Playwright sulla build servita dal backend |
| `npm run check`        | tutti i passi della CI, in ordine                              |

La prima volta, per gli e2e: `npx playwright install chromium`.

- Unit: accanto al file, `*.test.ts(x)`. I widget si testano sostituendo
  l'hook di `data.ts` con `vi.mock` e usando `renderWithProviders` di
  `src/test/render.tsx`.
- E2E: in `e2e/*.spec.ts`, uno o più scenari per ogni funzionalità visibile,
  cercando gli elementi per ruolo e nome accessibile. Girano sul backend
  compilato collegato a `e2e/fake-qbittorrent.ts`, il cui stato si cambia
  dai test con `POST /__fake/state` (per esempio `{ "online": false }`).
- Backend: test in `server/*.test.ts` con `// @vitest-environment node`; le
  rotte si provano con `app.request()` e un client finto.

### CI e rilascio

- `ci.yml` gira su ogni PR (job `ci`): formato, lint, typecheck, unit, build,
  e2e e build dell'immagine Docker senza push. Se gli e2e falliscono il
  report di Playwright è tra gli artifact del run.
- `release.yml` gira al push su `main` e pubblica
  `ghcr.io/1r0n51uv/ron1nos:main` e `:sha-<commit>`.

## Struttura

```
server/               backend: API /api/v1 e file statici
api/openapi.yaml      contratto dell'API
src/
  components/ui/      componenti shadcn, con lo stile ron1nOS
  components/ron1n/   componenti del design system (HankoMark, ProgressRing, NavRail…)
  modules/<modulo>/   data.ts (tipi, sorgente, hook) + Widget.tsx
  pages/              Dashboard e pagine delle sezioni
  layout/             AppShell e voci di navigazione
  index.css           token del design system e tema shadcn
```

## 📚 Documenti

| Documento                              | Cosa contiene                                 |
| -------------------------------------- | --------------------------------------------- |
| [Specifiche](docs/specs/README.md)     | Cosa fa ogni modulo, requisito per requisito  |
| [Contratto dell'API](api/openapi.yaml) | Tutte le rotte di `/api/v1`                   |
| [Moduli](src/modules/README.md)        | Com'è fatto un modulo e da dove prende i dati |
| [App iOS](ios/README.md)               | L'app che usa la stessa API                   |
| [Novità](CHANGELOG.md)                 | Cosa è cambiato, giorno per giorno            |

## 🙌 Crediti

Dati da [YAZIO](https://www.yazio.com), [Open Food Facts](https://world.openfoodfacts.org) e USDA FoodData Central; foto degli esercizi da [free-exercise-db](https://github.com/yuhonas/free-exercise-db); risorse del server da [Glances](https://github.com/nicolargo/glances). Componenti da [shadcn/ui](https://ui.shadcn.com), icone [Lucide](https://lucide.dev). ron1nOS non è affiliata a nessuno di loro.
