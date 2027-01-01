# Casa

Prefisso ID: `HOME` · Label: `mod:home`

La casa comandata da Home Assistant (stack `homeassistant` dell'hub ron1n), per
l'app iOS. Il pannello sul tablet all'ingresso è un'altra app
([`ron1n-home`](https://github.com/1r0n51uv/ron1n-home)) e parla direttamente con
Home Assistant: qui valgono le sue stesse regole su cosa mostrare e come.

## Requisiti

### HOME-001 · Stato della casa

Stato: in corso · Richiesta del proprietario il 2026-12-28

Accettazione:

- [x] `GET /home` dà scene, luci, prese, TV e robot con la loro stanza, cosa
      suona, la PlayStation, il meteo, le automazioni e i consumi di oggi.
- [x] Il backend tiene un solo collegamento a Home Assistant e lo riapre quando
      cade. Stanze e nomi si rileggono ogni minuto, le previsioni ogni 15, i
      consumi ogni 5.
- [x] Il token è di un utente non amministratore, sta solo sul server
      (`HASS_TOKEN`) e non arriva ai client. Senza, 503 `home_disabled`.
- [x] Senza previsioni o consumi il resto si vede lo stesso.

### HOME-002 · Comandi

Stato: in corso · Richiesta del proprietario il 2026-12-28

Accettazione:

- [x] `POST /home/actions` accende e spegne, regola luminosità e tinta, comanda
      robot e lettori, attiva scene, sospende automazioni.
- [x] Si comanda solo quello che `GET /home` mostra: niente servizi o entità
      liberi, né gli interruttori della base del robot.

### HOME-003 · Robot e TV come sul tablet

Stato: in corso · Richiesta del proprietario il 2027-01-01

Accettazione:

- [x] Del robot: le pulizie preparate nella sua app, modo, aspirazione, acqua,
      percorso e svuotamento, i lavori della base con cosa le manca, volume, non
      disturbare, blocco bambini e la ricerca. Quello che non sa fare non c'è.
- [x] I lavori della base si avviano solo con il robot sopra.
- [x] Una TV uscita dalla rete si accende se in Home Assistant c'è
      `script.accendi_` e il nome della sua entità, o `script.accendi_tv` se è
      una sola. Con il telecomando si salta e si regola il volume.
- [x] Titolo e tempo della TV vengono da `sensor.tv_in_onda`.

### HOME-004 · PlayStation e PC

Stato: in corso · Richiesta del proprietario il 2027-01-01

Accettazione:

- [x] La PlayStation dà le misure, l'ultimo trofeo, i giochi da avviare, la luce,
      il riposo e lo spegnimento, se la console li offre; spenta, si accende con
      `script.accendi_ps5`.
- [x] Il PC dà i giochi con le ore e si accende con `script.accendi_pc` e si
      spegne con il pulsante di c0n50le, se ci sono.
- [x] Un comando che ora non si può dare è null, e mandarlo risponde 404.

### Prove

I test usano un Home Assistant finto. Con uno vero di prova, mai quello di casa:
un container con `demo:` nella configurazione e un utente non amministratore.
