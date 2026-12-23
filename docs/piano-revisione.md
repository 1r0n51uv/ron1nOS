# Piano di revisione di ron1nOS

_Bozza del 10 novembre 2026, da discutere. Deriva da `docs/revisione-architettura.md` e dalle decisioni prese in conversazione._

## Perché

L'app è troppo instabile, complicata e poco funzionale. Ha troppi pulsanti e troppa navigazione.

Oggi ha:

- 16 rotte, di cui 3 sono segnaposto;
- 10 sezioni di impostazioni;
- 117 componenti, per circa 11.800 righe;
- circa 150 pulsanti.

Delle cose che si usano davvero ogni settimana restano solo **download** e **stato del server**. Proprio queste non hanno una pagina propria: esistono solo come widget della dashboard e come wizard per aggiungere torrent. La rotta `/server` è ancora un segnaposto.

## Decisioni

| Tema                          | Decisione                                                                                                                                    |
| ----------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| Client                        | Il **web** è il client principale. L'app iOS è **in pausa**: congelata, non segue le modifiche.                                              |
| Approccio                     | **Revisione progressiva**. Server, dati e API restano. Il sistema funziona a ogni passo.                                                     |
| Pasti, Allenamenti, Documenti | **Spenti** (SET-005): dati e API restano. Si rifanno **uno alla volta**, in versione minima, solo dopo aver deciso insieme cosa devono fare. |
| Home                          | **Fissa e semplice**: stato del server, download in corso, azione "Aggiungi torrent". Niente editor di layout né layout per dispositivo.     |
| Navigazione                   | **Barra attuale**, invariata.                                                                                                                |
| Impostazioni                  | **Integrazioni**, **Aspetto e formati**, **Backup configurazione**, più il **cambio password**. Tutto il resto esce.                         |
| Account                       | Resta solo il cambio password. Spariscono l'elenco delle sessioni e i token delle app.                                                       |
| Login e sessione              | Rimandato.                                                                                                                                   |

## Fasi

### Fase 0 · Spegnere i moduli (subito, senza codice)

Da Impostazioni › Moduli si spengono Pasti, Allenamenti e Documenti, insieme ai segnaposto Note e Casa.

Un modulo spento:

- sparisce dalla barra e dalla home;
- ha le API che rispondono 404;
- ferma i suoi job in background, compresa la sincronizzazione YAZIO.

Questo elimina subito una fonte di instabilità.

### Fase 1 · Home fissa

Una pagina che mostra:

- lo stato del server: CPU, RAM, disco, temperatura e container (requisiti SRV-001…008);
- i download in corso (DL-001, DL-002);
- il pulsante "Aggiungi" (DL-003), che apre il wizard già esistente.

Esce la griglia modificabile: editor, layout per dispositivo e catalogo dei widget, circa 2.900 righe fra `Dashboard`, `src/widgets` e `server/dashboard`. Esce anche la sezione Impostazioni › Dashboard.

### Fase 2 · Impostazioni ridotte

Restano:

- Integrazioni;
- Aspetto e formati, uniti in una sezione;
- Backup;
- Account, ridotto al cambio password.

Escono Dashboard, Navigazione, App iOS, Informazioni e la gestione di sessioni e token.

### Fase 3 · Stabilità di ciò che si usa

Dal report di architettura restano attuali solo i candidati che toccano download e server:

- **#4 Finto qBittorrent con stato**, condiviso fra unit ed e2e. I test di `drafts` verificano lo stato finale, non la sequenza delle chiamate.
- **Rotte dei download fuori da `app.ts`** in un modulo `downloadsRoutes`, come per gli altri moduli (parte di #3).
- **#3 Errori con locality**, almeno per download e server.

Il problema "cambia troppo spesso" si affronta qui: test sull'interfaccia dei moduli che si usano, non sui dettagli.

### Fase 4 · Un modulo alla volta

Per ogni modulo da riaccendere:

1. si decide insieme cosa deve fare nella versione minima;
2. si riscrive la UI di conseguenza;
3. si applicano i candidati del report che lo riguardano.

| Modulo      | Candidati del report |
| ----------- | -------------------- |
| Pasti       | #1, #5, #6, #7       |
| Allenamenti | #2                   |
| Documenti   | #8                   |

## Candidati del report ora superati

- **#9 Registro dei moduli** e **#10 Regole della griglia**: con home fissa e meno impostazioni non servono più.
- **#1, #2, #5–#8**: sospesi finché il loro modulo è spento.

## Punti aperti

- **Impostazioni › Moduli** non è fra le sezioni tenute, ma serve per riaccendere un modulo. Va tenuta, nascosta, oppure si riaccende un modulo da Backup?
- **Barra di navigazione**: resta com'è, ma la sezione Impostazioni › Navigazione esce. La barra diventa fissa, ordinata dal codice?
- **Login e sessione**: da riprendere, partendo dai log del server.
- **`/server`**: la home contiene già lo stato del server. La rotta resta come pagina di dettaglio (consumo per container, SRV-004) o sparisce?
