# Changelog

Cosa cambia nella dashboard ron1nOS e nella sua API, il giorno più recente
in alto. Ogni PR aggiunge la sua riga in cima, sotto il giorno del merge.
Il server segue il tag `main` dell'immagine; per tornare indietro c'è
`sha-<commit>`.

## 2027-01-01

- API della casa: pulizie, regolazioni, base e opzioni del robot, telecomando e accensione della TV (HOME-003), comandi della PlayStation e del PC (HOME-004); nell'app iOS stanno nella pagina Casa ([#263](https://github.com/1r0n51uv/ron1nOS/pull/263))

## 2026-12-30

- I pasti di oggi e quello che va preparato, in una risposta sola per il
  pannello di casa (`/api/v1/nutrition/panel`)
  ([#262](https://github.com/1r0n51uv/ron1nos/pull/262))

## 2026-12-28

- API della casa per l'app iOS: stato e comandi di Home Assistant (`/home`, HOME-001, HOME-002) e widget solo dell'iPhone (DASH-013) ([#260](https://github.com/1r0n51uv/ron1nOS/pull/260))
- API per l'app iOS: link, estrazione degli archivi e invii FTP (`/downloads/direct`, DL-014) e creazione di un file (`POST /downloads/files`, DL-012) ([#258](https://github.com/1r0n51uv/ron1nOS/pull/258))

## 2026-12-23

- Revisione dell'architettura del 10 novembre in `docs/revisione-architettura.md`, con il piano in `docs/piano-revisione.md`

## 2026-12-22

- README rifatti, quello dell'app iOS compreso: badge, funzionalità di ogni modulo e screenshot con dati di esempio ([#256](https://github.com/1r0n51uv/ron1nOS/pull/256))
- Il codice a 4 cifre si reimposta con `PUT /auth/code`, senza sapere il vecchio, per chi è passato da Cloudflare Access; servono `ACCESS_TEAM` e `ACCESS_AUD` nel `.env` (AUTH-008)
- L'app iOS entra in questa repo, nella cartella `ios/`, con la sua storia; prima stava in `ron1nos-ios`. La sua CI parte solo quando cambia lei, e una modifica alla sola app non pubblica una nuova immagine del web

## 2026-11-30

- File manager sulla cartella dei download: elenco, lettura e modifica di file di testo, nuova cartella, rinomina, sposta, elimina e scarica sotto `/downloads/files`; ogni file di un torrent ha il suo `path` (DL-012, [#252](https://github.com/1r0n51uv/ron1nOS/pull/252))
- Link di download diretto firmato e a scadenza, apribile senza login: `POST /downloads/files/link` (DL-013, [#252](https://github.com/1r0n51uv/ron1nOS/pull/252))

## 2026-11-15

- Le ricette hanno le categorie (pranzo, cena, spuntino, freddo, caldo) e possono essere composte da altre ricette (portata, contorno, pane o crackers); `PATCH /nutrition/recipes/{id}` cambia le sole categorie (NUT-037)

## 2026-11-14

- L'installazione come app funziona dietro Cloudflare Access: il manifest viene richiesto con i cookie, altrimenti Chrome riceveva la pagina di login (PWA-001) ([#250](https://github.com/1r0n51uv/ron1nOS/pull/250))

## 2026-11-13

- Il login chiede un codice di 4 cifre al posto della password, e la dashboard si installa come app su tablet (manifest, icone, service worker); `AUTH_PASSWORD_HASH` va rigenerato con `npm run auth:hash` (AUTH-007) ([#249](https://github.com/1r0n51uv/ron1nOS/pull/249))
- Le foto generate escono tutte della stessa misura (JPEG 1026×837, come il rapporto di quelle di YAZIO) e pesano meno di 200 KB invece di 2 MB (NUT-036) ([#248](https://github.com/1r0n51uv/ron1nOS/pull/248))
- Le foto generate da image-chef si leggono dalla cartella condivisa col dojo con il nome del file che l'agente indica (o, se manca, l'immagine più recente): `image-chef` non copia più file (NUT-036) ([#247](https://github.com/1r0n51uv/ron1nOS/pull/247))

## 2026-11-12

- Foto delle ricette generate dall'agente image-chef del dojo: `POST /nutrition/recipes/{id}/photo/generate` avvia il lavoro, `GET /nutrition/recipes/{id}/photo` serve il file, `photo` nella ricetta dà lo stato (NUT-036) ([#246](https://github.com/1r0n51uv/ron1nOS/pull/246))
- Azioni collegate alle ricette, come scongelare il pesce la sera prima, e rinvio dei promemoria dei pasti configurabile (NUT-035) ([#245](https://github.com/1r0n51uv/ron1nOS/pull/245))

## 2026-11-11

- L'import YAZIO non si ferma più sulle voci libere dei preferiti ("Sale e pepe, a piacere"), che vanno nelle note, e conta i millilitri come grammi invece di scartarli (NUT-033) ([#243](https://github.com/1r0n51uv/ron1nOS/pull/243))
- Un prodotto YAZIO senza nutrienti lascia fuori il solo ingrediente e non ferma più l'import dei preferiti (NUT-033) ([#244](https://github.com/1r0n51uv/ron1nOS/pull/244))

- L'import YAZIO porta anche i preferiti del catalogo, con il procedimento e gli ingredienti per una porzione (NUT-033), e le foto delle ricette (NUT-034) ([#242](https://github.com/1r0n51uv/ron1nOS/pull/242))

- Nutrizione per programmare: procedimento delle ricette, programmazione di una settimana tipo fino a una data e vista della settimana (NUT-030, NUT-031, NUT-032) ([#241](https://github.com/1r0n51uv/ron1nOS/pull/241))

## 2026-11-10

- API dei download: pausa, ripresa ed eliminazione di uno o più torrent e dettaglio di un torrent con i file (DL-010, DL-011) ([#240](https://github.com/1r0n51uv/ron1nOS/pull/240))

## 2026-11-09

- Import ripetibile dei preferiti YAZIO tra le ricette, da Impostazioni › Nutrizione (NUT-008) ([#239](https://github.com/1r0n51uv/ron1nOS/pull/239))

## 2026-10-28

- Settimane distinte nella striscia dei giorni dei Pasti (DES-006) ([#238](https://github.com/1r0n51uv/ron1nOS/pull/238))
- Tooltip sui pulsanti a icona di Acqua e Caffeina (DES-005) ([#237](https://github.com/1r0n51uv/ron1nOS/pull/237))
- Aree cliccabili da 28px per i link e i pulsanti di testo nelle card (DES-004) ([#236](https://github.com/1r0n51uv/ron1nOS/pull/236))
- Trasparenza ridotta e contrasto alto: vetro opaco e bordi più chiari su richiesta del sistema (DES-003) ([#235](https://github.com/1r0n51uv/ron1nOS/pull/235))
- Movimento ridotto: senza animazioni con la preferenza del sistema (DES-002) ([#234](https://github.com/1r0n51uv/ron1nOS/pull/234))
- Il rosso è solo un segnale: progressi, andamento, tasselli e link in inchiostro (DES-001) ([#233](https://github.com/1r0n51uv/ron1nOS/pull/233))
- Specifica del design e dell'accessibilità (DES-001…006) ([#223](https://github.com/1r0n51uv/ron1nOS/pull/223))
- CHANGELOG del repo ([#222](https://github.com/1r0n51uv/ron1nOS/pull/222))
- Skill apple-design nel repo ([#220](https://github.com/1r0n51uv/ron1nOS/pull/220))

## 2026-10-27

- Token di questo telefono nell'elenco (AUTH-006) ([#218](https://github.com/1r0n51uv/ron1nOS/pull/218))
- Preavvisi nell'elenco dei documenti (DOC-017) ([#216](https://github.com/1r0n51uv/ron1nOS/pull/216))
- Alimenti recenti per la ricerca (NUT-028) ([#214](https://github.com/1r0n51uv/ron1nOS/pull/214))
- Orari dei promemoria nelle preferenze (NUT-027) ([#212](https://github.com/1r0n51uv/ron1nOS/pull/212))
- Griglia dell'iPhone a 4 colonne (DASH-010) ([#211](https://github.com/1r0n51uv/ron1nOS/pull/211))
- Specifiche API per l'app iOS: griglia iPhone, Apple Salute, promemoria ([#207](https://github.com/1r0n51uv/ron1nOS/pull/207))

## 2026-10-24

- Token per l'app iOS e sezione App iOS (AUTH-005, SET-008) ([#206](https://github.com/1r0n51uv/ron1nOS/pull/206))

## 2026-10-23

- nutrizione: ricerca su search.openfoodfacts.org e USDA raggiungibile (NUT-004) ([#205](https://github.com/1r0n51uv/ron1nOS/pull/205))
- yazio: API v15 di default, la v20 è bloccata (NUT-020, NUT-022) ([#203](https://github.com/1r0n51uv/ron1nOS/pull/203))
- download: .torrent selezionabili sul telefono e letti subito in memoria ([#201](https://github.com/1r0n51uv/ron1nOS/pull/201))
- download: cookie QBT_SID_<porta> e 401 di qBittorrent 5 ([#200](https://github.com/1r0n51uv/ron1nOS/pull/200))
- download: login a qBittorrent 5 (204 senza corpo) ([#199](https://github.com/1r0n51uv/ron1nOS/pull/199))
- DASH-009 · Modalità modifica con il pulsante Modifica ([#197](https://github.com/1r0n51uv/ron1nOS/pull/197))
- Specifica: SET-012 fatto (#194), impostazioni completate tranne SET-008 ([#195](https://github.com/1r0n51uv/ron1nOS/pull/195))
- impostazioni: informazioni su versione e stato (SET-012) ([#194](https://github.com/1r0n51uv/ron1nOS/pull/194))
- impostazioni: backup della configurazione (SET-011) ([#193](https://github.com/1r0n51uv/ron1nOS/pull/193))
- impostazioni: formati con fuso orario e unità (SET-010) ([#192](https://github.com/1r0n51uv/ron1nOS/pull/192))
- Allenamento: pagina Allenamenti (GYM-002) ([#191](https://github.com/1r0n51uv/ron1nOS/pull/191))
- impostazioni: ordine della barra di navigazione (SET-006) ([#190](https://github.com/1r0n51uv/ron1nOS/pull/190))
- Allenamento: volume per gruppo muscolare (GYM-012) ([#189](https://github.com/1r0n51uv/ron1nOS/pull/189))
- impostazioni: account con sessioni attive (SET-007) ([#188](https://github.com/1r0n51uv/ron1nOS/pull/188))
- Allenamento: record personali (GYM-010) ([#187](https://github.com/1r0n51uv/ron1nOS/pull/187))
- Allenamento: elenco degli esercizi (GYM-009) ([#185](https://github.com/1r0n51uv/ron1nOS/pull/185))
- impostazioni: integrazioni con stato dei servizi esterni (SET-009) ([#186](https://github.com/1r0n51uv/ron1nOS/pull/186))
- impostazioni: moduli che si spengono (SET-005) ([#184](https://github.com/1r0n51uv/ron1nOS/pull/184))
- Allenamento: gruppo muscolare di un esercizio (GYM-011) ([#183](https://github.com/1r0n51uv/ron1nOS/pull/183))
- impostazioni: sezione Dashboard con testata e widget presenti (SET-004) ([#181](https://github.com/1r0n51uv/ron1nOS/pull/181))
- Allenamento: pagina di un esercizio (GYM-008) ([#182](https://github.com/1r0n51uv/ron1nOS/pull/182))
- Allenamento: dashboard esercizi (GYM-007) ([#180](https://github.com/1r0n51uv/ron1nOS/pull/180))
- impostazioni: aspetto con sfondo, vetro e densità (SET-003) ([#179](https://github.com/1r0n51uv/ron1nOS/pull/179))
- Allenamento: dettaglio ed eliminazione di una sessione (GYM-005, GYM-006) ([#177](https://github.com/1r0n51uv/ron1nOS/pull/177))
- Documenti: PDF di riepilogo (DOC-013) ([#178](https://github.com/1r0n51uv/ron1nOS/pull/178))
- impostazioni: pagina a sezioni con menu laterale (SET-001) ([#176](https://github.com/1r0n51uv/ron1nOS/pull/176))
- Allenamento: storico delle sessioni (GYM-004) ([#173](https://github.com/1r0n51uv/ron1nOS/pull/173))
- Documenti: tipi personalizzati (DOC-016) ([#175](https://github.com/1r0n51uv/ron1nOS/pull/175))
- preferenze: GET e PATCH /api/v1/preferences (SET-002) ([#174](https://github.com/1r0n51uv/ron1nOS/pull/174))
- Allenamento: widget della dashboard (GYM-001) ([#166](https://github.com/1r0n51uv/ron1nOS/pull/166))
- dashboard: primi widget del catalogo (DASH-002) ([#172](https://github.com/1r0n51uv/ron1nOS/pull/172))
- dashboard: ripristino del layout predefinito (DASH-008) ([#171](https://github.com/1r0n51uv/ron1nOS/pull/171))
- dashboard: testata riducibile (DASH-006) ([#169](https://github.com/1r0n51uv/ron1nOS/pull/169))
- Documenti: widget in dashboard, scadenze ed evidenza dalla pagina (DOC-001, DOC-008, DOC-010) ([#167](https://github.com/1r0n51uv/ron1nOS/pull/167))
- dashboard: opzioni del widget (DASH-005) ([#168](https://github.com/1r0n51uv/ron1nOS/pull/168))
- dashboard: modifica sempre attiva (DASH-004) ([#165](https://github.com/1r0n51uv/ron1nOS/pull/165))
- Documenti: pagina a griglia, caricamento e dettaglio (DOC-002, DOC-004…007, DOC-009, DOC-011…014) ([#160](https://github.com/1r0n51uv/ron1nOS/pull/160))
- Allenamento: settimana e giorni di fila (GYM-013) ([#164](https://github.com/1r0n51uv/ron1nOS/pull/164))
- dashboard: griglia libera (DASH-003) ([#162](https://github.com/1r0n51uv/ron1nOS/pull/162))
- Allenamento: immagini degli esercizi (GYM-014) ([#163](https://github.com/1r0n51uv/ron1nOS/pull/163))
- Allenamento: import del CSV di Liftin' (GYM-003) ([#159](https://github.com/1r0n51uv/ron1nOS/pull/159))
- dashboard: layout sul server (DASH-007) ([#161](https://github.com/1r0n51uv/ron1nOS/pull/161))
- dashboard: catalogo dei widget (DASH-001) ([#158](https://github.com/1r0n51uv/ron1nOS/pull/158))
- Specifiche: dashboard personalizzabile (DASH) e impostazioni (SET) ([#129](https://github.com/1r0n51uv/ron1nOS/pull/129))
- Documenti: API di documenti e allegati (DOC-003, DOC-005…008, DOC-011, DOC-012, DOC-014) ([#157](https://github.com/1r0n51uv/ron1nOS/pull/157))
- Allenamento: tabelle e regole di calcolo (#118) ([#136](https://github.com/1r0n51uv/ron1nOS/pull/136))
- Documenti: tabelle, cifratura a riposo e tipi già pronti (DOC-015) ([#135](https://github.com/1r0n51uv/ron1nOS/pull/135))
- Specifiche: modulo Allenamento (GYM-001…014) ([#91](https://github.com/1r0n51uv/ron1nOS/pull/91))
- Login della dashboard (AUTH-001…004) ([#131](https://github.com/1r0n51uv/ron1nOS/pull/131))
- spec documenti e login: griglia scelta, issue #97-#116 ([#117](https://github.com/1r0n51uv/ron1nOS/pull/117))

## 2026-10-22

- Pulizia: README e moduli allineati allo stato attuale ([#96](https://github.com/1r0n51uv/ron1nOS/pull/96))
- nutrizione: andamento (NUT-017) ([#94](https://github.com/1r0n51uv/ron1nOS/pull/94))
- nutrizione: scrittura sul diario YAZIO (NUT-023) ([#93](https://github.com/1r0n51uv/ron1nOS/pull/93))
- nutrizione: lettura dal diario YAZIO (NUT-022) ([#92](https://github.com/1r0n51uv/ron1nOS/pull/92))
- nutrizione: catalogo YAZIO nella ricerca (NUT-021) ([#90](https://github.com/1r0n51uv/ron1nOS/pull/90))
- Spec: modulo Documenti e login della dashboard ([#88](https://github.com/1r0n51uv/ron1nOS/pull/88))
- nutrizione: quota del giorno (NUT-016) ([#89](https://github.com/1r0n51uv/ron1nOS/pull/89))
- nutrizione: obiettivo, attività e peso da YAZIO (NUT-024) ([#87](https://github.com/1r0n51uv/ron1nOS/pull/87))
- nutrizione: collegamento all'account YAZIO (NUT-020) ([#86](https://github.com/1r0n51uv/ron1nOS/pull/86))
- Nutrizione: integratori (NUT-014) ([#85](https://github.com/1r0n51uv/ron1nOS/pull/85))
- Nutrizione: caffeina del giorno (NUT-013) ([#84](https://github.com/1r0n51uv/ron1nOS/pull/84))
- Nutrizione: acqua del giorno (NUT-012) ([#83](https://github.com/1r0n51uv/ron1nOS/pull/83))
- Nutrizione: lista della spesa (NUT-011) ([#82](https://github.com/1r0n51uv/ron1nOS/pull/82))
- Nutrizione: template settimanale (NUT-010) ([#81](https://github.com/1r0n51uv/ron1nOS/pull/81))
- Nutrizione: pianificare un pasto (NUT-009) ([#80](https://github.com/1r0n51uv/ron1nOS/pull/80))
- Nutrizione: ricette (NUT-008) ([#79](https://github.com/1r0n51uv/ron1nOS/pull/79))
- Nutrizione: codice a barre (NUT-005) ([#78](https://github.com/1r0n51uv/ron1nOS/pull/78))
- Nutrizione: correggere un pasto (NUT-007) ([#77](https://github.com/1r0n51uv/ron1nOS/pull/77))
- Nutrizione: widget della dashboard con i dati veri (NUT-001) ([#76](https://github.com/1r0n51uv/ron1nOS/pull/76))
- Nutrizione: alimenti personali (NUT-006) ([#75](https://github.com/1r0n51uv/ron1nOS/pull/75))
- Nutrizione: registrare un pasto (NUT-003) ([#74](https://github.com/1r0n51uv/ron1nOS/pull/74))
- [NUT-004] Ricerca alimenti ([#73](https://github.com/1r0n51uv/ron1nOS/pull/73))
- [NUT-002] Pagina Nutrizione ([#72](https://github.com/1r0n51uv/ron1nOS/pull/72))
- [NUT-015] Obiettivo nutrizionale ([#71](https://github.com/1r0n51uv/ron1nOS/pull/71))
- Nutrizione: adattatore YAZIO (#45) ([#70](https://github.com/1r0n51uv/ron1nOS/pull/70))
- Nutrizione: database ron1nos e migrazioni (#44) ([#69](https://github.com/1r0n51uv/ron1nOS/pull/69))

## 2026-10-21

- docs(nutrition): requisiti pianificati con le loro issue, mockup approvati ([#68](https://github.com/1r0n51uv/ron1nOS/pull/68))
- Nutrizione: storico del peso da YAZIO e link ai mockup ([#43](https://github.com/1r0n51uv/ron1nOS/pull/43))
- Specifica del modulo Nutrizione e analisi YAZIO ([#28](https://github.com/1r0n51uv/ron1nOS/pull/28))
- [SRV-008] GET /api/v1/server/stats con il client di Glances ([#38](https://github.com/1r0n51uv/ron1nOS/pull/38))
- [DL-008] Annullare il wizard senza lasciare tracce ([#42](https://github.com/1r0n51uv/ron1nOS/pull/42))
- [DL-007] Wizard, passo 4: riepilogo e avvio ([#41](https://github.com/1r0n51uv/ron1nOS/pull/41))
- [DL-006] Wizard, passo 3: scelta dei file ([#40](https://github.com/1r0n51uv/ron1nOS/pull/40))
- [DL-005] Wizard, passo 2: magnet, metadati e duplicati ([#39](https://github.com/1r0n51uv/ron1nOS/pull/39))
- [DL-004] Wizard, passo 1: file .torrent, URL o magnet ([#36](https://github.com/1r0n51uv/ron1nOS/pull/36))
- [SRV-007] Aggiornamento ogni 5 s solo con la scheda in primo piano ([#37](https://github.com/1r0n51uv/ron1nOS/pull/37))
- [SRV-006] Stato offline quando Glances non risponde ([#35](https://github.com/1r0n51uv/ron1nOS/pull/35))
- [DL-003] Pulsante Aggiungi e guscio del wizard ([#33](https://github.com/1r0n51uv/ron1nOS/pull/33))
- [SRV-005] Soglie del rosso e pill per la temperatura ([#34](https://github.com/1r0n51uv/ron1nOS/pull/34))
- [SRV-004] Consumo dei 3 container più attivi ([#32](https://github.com/1r0n51uv/ron1nOS/pull/32))
- [DL-002] Widget Download: qBittorrent spento o credenziali errate ([#30](https://github.com/1r0n51uv/ron1nOS/pull/30))
- [SRV-003] Rete ([#31](https://github.com/1r0n51uv/ron1nOS/pull/31))
- [SRV-002] Temperatura e uptime ([#26](https://github.com/1r0n51uv/ron1nOS/pull/26))
- [DL-001] Widget Download sui dati veri di qBittorrent ([#29](https://github.com/1r0n51uv/ron1nOS/pull/29))
- [DL-009] Backend di base: API /api/v1 e client qBittorrent ([#27](https://github.com/1r0n51uv/ron1nOS/pull/27))
- [SRV-001] Anelli CPU, RAM e disco ([#25](https://github.com/1r0n51uv/ron1nOS/pull/25))
- Lint, Prettier, test unit ed e2e, pipeline ci e release ([#24](https://github.com/1r0n51uv/ron1nOS/pull/24))
- Specifica Server: rotta /api/v1, soglia temperatura, issue pianificate ([#22](https://github.com/1r0n51uv/ron1nOS/pull/22))
- Specifica Download: pulsante Aggiungi, API per più client, issue pianificate ([#13](https://github.com/1r0n51uv/ron1nOS/pull/13))
- Specifica del modulo Server (Glances) ([#3](https://github.com/1r0n51uv/ron1nOS/pull/3))
- Specifica del modulo Download (qBittorrent) ([#2](https://github.com/1r0n51uv/ron1nOS/pull/2))
- MVP dashboard desktop con dati mock ([#1](https://github.com/1r0n51uv/ron1nOS/pull/1))
- Initial commit
