# Home

ID: `IOS-020`…`029` · Label: `mod:home`

La Home è la prima pagina dell'app: la testata e lo stato di Server e
Torrent, in sola lettura, più gli accessi rapidi ai siti del server. È fissa: non ha modalità Modifica né layout
salvato. La Home personalizzabile con i widget (IOS-020…024) è stata
rimossa con la riscrittura (IOS-100).

## Requisiti

### IOS-025 · Home fissa

Stato: in corso

Accettazione:

- [ ] In cima la data in monospazio e il saluto (`Buongiorno`,
      `Buon pomeriggio`, `Buonasera`).
- [ ] La card Server mostra CPU, RAM e disco con una barra, rossa oltre
      l'80%, poi temperatura, da quanto è acceso e la rete
      (`GET /server/stats`).
- [ ] La card Torrent mostra la velocità totale, i primi tre download
      attivi con barra e tempo rimanente (nella card In corso, IOS-027)
      (`GET /downloads`).
- [ ] La Home si aggiorna ogni 5 secondi e con il gesto di tirare giù.
- [ ] Senza accesso valido (401) la Home mostra solo l'invito ad accedere
      da Impostazioni, al posto delle card.
- [ ] Una card in errore mostra il titolo dell'errore e il codice, senza
      bloccare l'altra.

### IOS-028 · Home personalizzabile

Stato: in corso · Richiesta del proprietario il 2026-12-28 · Parità: DASH-007, DASH-010, DASH-013

Prende il posto di IOS-025, tranne la testata.

Accettazione:

- [ ] I widget stanno su 4 colonne in tre forme: quadrato, rettangolo, quadrato
      grande. Due quadrati si affiancano e non restano buchi.
- [ ] In modifica si trascinano tenendoli premuti, con la pagina che scorre
      vicino ai bordi; si tolgono, cambiano forma e contenuto; fuori,
      lo stesso menu si apre tenendo premuto.
- [ ] Il catalogo è diviso per gruppo e non offre quello che c'è già.
- [ ] La disposizione sta sul server e sul telefono: senza rete la Home si apre
      come l'ultima volta.
- [ ] L'app chiede solo i dati dei widget presenti.
- [ ] Con VoiceOver si sposta e si toglie senza trascinare.

### IOS-029 · Casa

Stato: in corso · Richiesta del proprietario il 2026-12-28 · Parità: HOME-001…HOME-004, repo `ron1n-home`

Accettazione:

- [ ] I widget e la pagina Casa mostrano e comandano quello che c'è sul tablet
      all'ingresso, tranne Nuvio e il PIN.
- [ ] Casa è una scheda della barra; ci portano anche i suoi widget.
- [ ] Un tocco si vede subito; il dispositivo gira finché non risponde.
- [ ] Un dispositivo con l'etichetta `conferma` chiede prima di spegnersi.
- [ ] Il robot, la PlayStation, il PC e la TV hanno gli stessi comandi del
      tablet; riposo e spegnimento di console e PC chiedono conferma.
- [ ] Senza Home Assistant collegato i widget lo dicono, e il resto funziona.

### IOS-027 · In corso

Stato: in corso · Richiesta del proprietario il 2026-12-28

Accettazione:

- [ ] Quando qualcosa si muove, una card mostra torrent, download da link,
      estrazioni e invii FTP, ognuno con barra, percentuale, velocità e tempo.
- [ ] Se è tutto fermo la card non c'è. Chi è solo in coda non compare.
- [ ] Un tocco apre Torrent o Scarica.
- [ ] Se i link e gli invii non rispondono, la Home non mostra errori.

### IOS-026 · Accessi rapidi

Stato: in corso · Richiesta del proprietario il 2026-12-22

Accettazione:

- [ ] In fondo alla Home una card con i siti pubblicati sul dominio del
      server, tutti quelli del Caddyfile dell'hub: un test confronta l'elenco.
- [ ] Un tocco apre il sito in Safari; tenendo premuto si copia l'indirizzo.
- [ ] C'è anche senza accesso a ron1nOS.
- [ ] Gli indirizzi seguono il dominio dell'API. `vault` rimanda a Tailscale.
