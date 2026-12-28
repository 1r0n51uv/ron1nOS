# File

ID: `IOS-048`, `IOS-049` · Label: `mod:file` · Parità: `DL-012`…`DL-014`

La scheda File gestisce la cartella dei download del server: prima stava dentro
Torrent. Da qui si arriva a Scarica, che fa dal telefono quello che fa
`scarica.ron1n.space`: link, estrazione degli archivi e invii FTP.

## Requisiti

### IOS-048 · Scheda File

Stato: in corso · Richiesta del proprietario il 2026-12-28 · Parità: DL-012, DL-013

Accettazione:

- [ ] È una scheda della barra, con la sua tinta. Torrent non ha più il pulsante
      File.
- [ ] Si creano cartelle e file; un nome che c'è già non viene sostituito.
- [ ] Un file si scarica, si modifica se è un testo, si rinomina, si sposta, si
      elimina e dà un link diretto.
- [ ] `Scegli` sposta o elimina più voci insieme; se qualcuna non riesce, dice
      quante e perché.
- [ ] Un archivio della cartella principale si estrae, con la percentuale nella
      sua riga.
- [ ] Un file o una cartella si manda a un server FTP.

### IOS-049 · Scarica

Stato: in corso · Richiesta del proprietario il 2026-12-28 · Parità: DL-014

Accettazione:

- [ ] Incollati uno o più link, il server li scarica.
- [ ] Di download, estrazioni e invii si vedono percentuale, velocità e tempo, e
      il motivo se non riescono. Si interrompono e si riprovano.
- [ ] Il server FTP è uno salvato o uno nuovo, da salvare se si vuole; quelli
      salvati si modificano e si eliminano. La password salvata non arriva
      all'app.
- [ ] Un file diverso con lo stesso nome si sostituisce solo su richiesta.
- [ ] Eliminare un download chiede se toglierlo dall'elenco o dal server, con la
      cartella estratta o senza.
- [ ] Un captcha con un testo da leggere si risolve nell'app.
