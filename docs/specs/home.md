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

### Prove

I test usano un Home Assistant finto. Con uno vero di prova, mai quello di casa:
un container con `demo:` nella configurazione e un utente non amministratore.
