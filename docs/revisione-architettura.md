# Revisione dell'architettura: ron1nOS

_10 novembre 2026 · skill `improve-codebase-architecture` · ambito: hot spot recenti (nutrizione, `server/app.ts`, `api/openapi.yaml`, Impostazioni, `server/index.ts`) più una seconda passata su workout, documenti, download e dashboard_

Non esistono `GLOSSARY.md` né `docs/adr/`. Il linguaggio di dominio viene da `docs/specs/*.md`, con gli ID NUT-, SET-, DL-, AUTH- e DOC-.

**Vocabolario.** _modulo_ (module) · _interfaccia_ (interface) · _implementazione_ · _profondità_ (deep/shallow) · _seam_ · _adapter_ · _leverage_ · _locality_.

## Riepilogo

| #   | Candidato                                                              | Forza            | Dipendenze                       |
| --- | ---------------------------------------------------------------------- | ---------------- | -------------------------------- |
| 1   | Modulo Diario: la policy del giorno fuori dalle rotte della nutrizione | **Strong**       | in-process + ports & adapters    |
| 2   | Profili degli esercizi: immagine e gruppo in un modulo                 | **Strong** (bug) | in-process + local-substitutable |
| 3   | Errori con locality: niente più switch centrale in `onError`           | **Strong**       | in-process                       |
| 4   | Finto qBittorrent con stato, condiviso tra unit ed e2e                 | **Strong**       | local-substitutable              |
| 5   | Una fonte per il contratto: openapi, zod e tipi client                 | Worth exploring  | in-process                       |
| 6   | Cache e invalidazione della nutrizione nel client                      | Worth exploring  | ports & adapters + mock          |
| 7   | Scheduler della sincronizzazione YAZIO                                 | Worth exploring  | ports & adapters                 |
| 8   | Servizio documenti: la logica di modifica fuori dai gestori HTTP       | Worth exploring  | local-substitutable              |
| 9   | Registro dei moduli per rotte, gate e impostazioni                     | Speculative      | in-process                       |
| 10  | Regole della griglia della dashboard condivise                         | Speculative      | in-process                       |

C'è anche un report HTML della prima passata (candidati 1, 3, 5, 6, 7 e 9), con i diagrammi prima/dopo:
`/tmp/claude-1000/-home-ironsiuv-Scrivania-repos/17a935aa-6f3b-4f43-9cd8-2e68aa08ba59/scratchpad/architecture-review-20261110.html`

---

## 1. Modulo Diario: la policy del giorno fuori dalle rotte — **Strong**

**Dipendenze:** in-process, con il Postgres di test (`testDb`) e la porta YAZIO già coperta da `fake-yazio`.

**File**

- `server/nutrition/routes.ts` (653)
- `http.ts`, `schemas.ts`, `day.ts`, `yazio.ts`
- `server/testing/nutrition.ts`

**Prima → Dopo**

```mermaid
flowchart LR
  subgraph Prima
    R["nutritionRoutes · 653 righe<br/>~20 schemi zod · ~60 gestori<br/>dayView · goalsLocked · withoutQueue<br/>precondizioni YAZIO ×3"]
    T[test] --> APP[createApp Hono] --> R
  end
  subgraph Dopo
    R2[rotte: schemi + HTTP] --> D["Diario<br/>dayView · policy YAZIO · precondizioni"]
    T2[test] --> D
  end
```

**Problema.** Le regole di dominio vivono nei gestori delle rotte. I bug che contano stanno nella composizione e si raggiungono solo attraverso l'app Hono intera:

- il mascheramento della coda (`pending` → `local`);
- il fallback di `goalsLocked`;
- `suggestedSlot` calcolato solo per oggi.

Non esiste un `routes.test.ts`. Le precondizioni di "sincronizza ora" sono duplicate per `recipes/yazio/import` e `yazio/products`.

**Benefici**

- Locality: i bug di composizione stanno in un modulo.
- I test usano l'interfaccia del Diario, senza Hono.

---

## 2. Profili degli esercizi — **Strong**

**Dipendenze:** in-process + local-substitutable (`testDb`, `createFakeExercises`).

**File**

- `server/workout/images.ts` (52): `exerciseImages`
- `groups.ts` (74)
- `dictionary.ts`, `catalog.ts`
- sei chiamanti che passano `(db, catalog)`: `summary.ts:74`, `sessions.ts:62`, `detail.ts:83`, `exercise.ts:120`, `exercises.ts:121`, `records.ts:154`
- `muscle_group` letto con join separati in `exercises.ts`, `exercise.ts` e `muscles.ts`

**Bug (verificato)**

- `images.ts:30` definisce `known(id) = id && (!catalog || catalog.get(id))`.
- `catalog.get` restituisce `entries?.get(id)`, che vale undefined finché il catalogo è in caricamento (`void catalog.ready()` in `index.ts:61`).
- In quella finestra spariscono anche le immagini scelte **a mano**. `GET /exercises?incomplete=true` mette allora tutti gli esercizi in "Da completare".
- Senza catalogo, invece, passano URL che poi rispondono 503.

**Prima → Dopo**

```mermaid
flowchart LR
  subgraph Prima
    Q1[summary] & Q2[sessions] & Q3[detail] & Q4[exercise] & Q5[exercises] & Q6[records] --> EI["exerciseImages(db, catalog)"]
    EI -.stato del catalogo.-> C[(catalog)]
  end
  subgraph Dopo
    P["exerciseProfiles<br/>profiles(keys) · setImage · setGroup<br/>policy 'catalogo non pronto'"]
    Q[le 6 query] --> P
  end
```

**Benefici**

- La politica "catalogo assente / in caricamento / pronto" è decisa in un posto.
- Un test con i tre stati copre tutte e sei le letture.
- Le query smettono di ricevere `catalog`.

---

## 3. Errori con locality — **Strong**

**Dipendenze:** in-process.

**File**

- `server/app.ts` (316): `app.onError` con 25 rami `instanceof` (~120 righe)
- le classi di errore in `drafts.ts`, `qbittorrent.ts`, `glances.ts`, `documents/routes.ts`, `preferences/*`, `dashboard/layout.ts`, `workout/catalog.ts`

**Problema**

- `app.ts` importa ~30 simboli da 8 moduli.
- Aggiungere un errore significa toccare tre file: il modulo, `app.ts` e `openapi.yaml`.

Deletion test: se elimini la catena, la complessità torna nei moduli, dove deve stare. La catena è una centralizzazione shallow.

**Soluzione.** Ogni errore porta con sé la propria mappatura HTTP. Le rotte dei download, oggi scritte in linea in `app.ts` (~80 righe di parsing multipart, magnet e URL), escono in `downloadsRoutes` come per gli altri moduli.

**Benefici**

- Un errore nuovo si aggiunge in un modulo solo.
- `app.test.ts` si riduce ai casi trasversali.

---

## 4. Finto qBittorrent con stato — **Strong**

**Dipendenze:** oggi mock, dopo local-substitutable.

**File**

- `server/testing/fake-qbt.ts` (41): solo `vi.fn`, senza stato
- `e2e/fake-qbittorrent.ts` (279): finto HTTP con stato vero
- `server/drafts.ts` (272), `server/qbittorrent.ts` (182)
- lo stesso vale per `e2e/fake-glances.ts` (70)

**Prima → Dopo**

| Prima                                                                              | Dopo                                                                                              |
| ---------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| due finti con semantiche diverse                                                   | `createFakeQbittorrent()` in `server/testing` (app Hono con `.fetch`), come `createFakeExercises` |
| i test di `drafts` controllano la sequenza delle chiamate (`toHaveBeenCalledWith`) | i test di `drafts` controllano lo stato finale                                                    |
| login, 403 e `Fails.` provati solo negli e2e                                       | il client HTTP vero gira sul finto anche negli unit test                                          |

**Problema.** Il rollback in `start()` e la ripresa di una bozza orfana si testano solo scrivendo a mano liste che il mock non aggiorna. Per foods, yazio ed exercises lo schema giusto c'è già: qBittorrent e Glances sono le eccezioni.

**Benefici**

- Leverage: un finto solo.
- Alcuni e2e `add-torrent-*` possono scendere a unit test.

---

## 5. Una fonte per il contratto — Worth exploring

**Dipendenze:** in-process.

**File**

- `api/openapi.yaml` (3869 righe, 112 operazioni)
- `server/openapi.test.ts` (19): controlla solo che i `$ref` si risolvano
- gli schemi zod in `routes.ts`
- `src/modules/*/data.ts`

**Problema.** I tipi sono duplicati a mano: `Food` ricalca `Candidate`, `MealInput` esiste due volte, `SlotId` ripete `SLOTS`. Nessun test confronta le risposte vere con la spec.

**Soluzione.** Rendere autorevole lo zod (o la spec) e derivare il resto, oppure aggiungere un contract test sulle risposte.

**Collegamento.** Anche l'app iOS ha circa 127 modelli scritti a mano contro la stessa spec (candidato 6 del report di ron1nos-ios). Conviene decidere insieme.

---

## 6. Cache e invalidazione della nutrizione nel client — Worth exploring

**Dipendenze:** ports & adapters + mock (gli `xSource`).

**File:** `src/modules/nutrition/data.ts` (577).

**Problema.** L'interfaccia è larga quanto l'implementazione: circa 50 hook `useX` di una riga ciascuno, più tre helper di mutazione quasi identici. Le regole di invalidazione sono sparse:

- `['nutrition']` invalidato ovunque;
- la chiave della spesa invalidata in un punto solo;
- `setQueryData` sul giorno in un altro.

**Soluzione.** Un modulo di cache con una regola sola per le scritture del diario: il server restituisce il giorno aggiornato, quindi `setQueryData` più invalidazione.

**Benefici**

- Un test per "cosa si aggiorna dopo una scrittura".

---

## 7. Scheduler della sincronizzazione YAZIO — Worth exploring

**Dipendenze:** ports & adapters (`fake-yazio`).

**File**

- `server/index.ts` (121)
- il default `createSyncRunner` in `routes.ts` (~170)
- `yazio.ts`, `diarywrite.ts`, `diaryread.ts`, `preferences/modules.ts`

**Problema**

- Il runner si costruisce in due posti.
- `index.ts` contiene una seconda implementazione del gate dei moduli (SET-005).
- Gli intervalli di 30 s, 15 min e 60 s non sono testabili perché `index.ts` ha effetti collaterali al caricamento.

**Soluzione.** Uno scheduler che costruisce il runner una volta e riceve un orologio e il gate.

**Benefici**

- Il comportamento con il modulo spento si testa senza avviare il server.

---

## 8. Servizio documenti — Worth exploring

**Dipendenze:** local-substitutable (`testDb` + `createVault`).

**File**

- `server/documents/routes.ts` (409): `PATCH /documents/:id` e `PATCH /types/:id`
- `store.ts`, `files.ts`, `types.ts`
- `src/modules/documents/form.ts`

**Problema**

- `PATCH /types/:id` lavora in una transazione con `for update`. `PATCH /documents/:id` fa read-modify-write senza transazione, quindi corre contro un cambio di tipo in parallelo.
- `typeOf(...).catch(() => null)` nasconde un tipo cancellato.
- `WARNINGS = [90, 30, 7]` e il titolare `'Io'` sono duplicati fra client e server.

**Soluzione.** Un servizio con `create`, `edit`, `retypeAll` e `detail`. Le rotte fanno solo il parsing zod. Le costanti si esportano come già succede per `catalog.ts`.

**Benefici**

- Test diretti su `MAX_EXTRA` dopo un cambio di tipo e sul PATCH concorrente.

---

## 9. Registro dei moduli — Speculative

**Dipendenze:** in-process.

**File**

- `src/pages/Settings.tsx` (110), `pages/settings/sections.ts`
- `src/App.tsx`: `gate()` ripetuto 14 volte
- `modules/nutrition/settings/*Panel.tsx`

**Problema.** Per una sezione delle impostazioni ci sono tre liste parallele. `sections.ts` non supera il deletion test. `Settings.tsx` importa 5 pannelli interni della nutrizione.

**Soluzione.** Ogni modulo dichiara rotta, etichetta, gate e pannello. Si accorda con `dashboard/catalog.ts`.

---

## 10. Regole della griglia della dashboard — Speculative

**Dipendenze:** in-process.

**File**

- `src/widgets/grid.ts` (103)
- `server/dashboard/layout.ts` (193): ha un `overlaps` privato a L86

**Problema.** `overlaps` è duplicato. `place()` limita la larghezza a `GRID_COLUMNS` e non al `min`/`max` del widget, quindi il server può rispondere 422.

**Soluzione.** Le operazioni di editing passano in un modulo condiviso accanto a `catalog.ts`. Un test di proprietà verifica che `validateLayout(place(...))` non lanci mai. Da fare solo se la 422 compare davvero.

---

## Note sui test

- Gli e2e (~90 spec) girano contro finti: è una buona disciplina dei seam.
- Senza test:
  - `server/index.ts`
  - la composizione delle rotte della nutrizione
  - `foodsearch.ts` (182)
  - `src/modules/nutrition/data.ts`
- Auth, preferences e integrations sono coerenti e ben testate: nessun candidato.

## Termini di dominio da mettere in un GLOSSARY.md

giorno · slot · pasto e piano · quota e obiettivo · giro di sync, flush e coda · modulo acceso/spento · source (`xSource`) · integrazione · bozza · vault · catalogo · layout · profilo dell'esercizio (nuovo) · diario (nuovo).

## Raccomandazione principale

**Prima il #2, poi il #1.**

Il #2 è un bug reale e circoscritto, con gli adapter di test già pronti. Il #1 tocca il file più cambiato della storia del repo e porta le regole del giorno dove si possono testare.
