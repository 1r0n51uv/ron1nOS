<div align="center">

<img src="Icon.png" width="112" alt="Icona dell’app">

# ron1nOS iOS

**L’app per iPhone della dashboard ron1nOS, compilata su Linux senza un Mac.**

[![CI](https://img.shields.io/github/actions/workflow/status/1r0n51uv/ron1nOS/ios.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/1r0n51uv/ron1nOS/actions/workflows/ios.yml)

[![iOS](https://img.shields.io/badge/iOS-17%2B-000000?style=flat-square&logo=apple&logoColor=white)](#aggiornamenti)
[![Swift](https://img.shields.io/badge/Swift-6.4-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org)
[![Build](https://img.shields.io/badge/Build-Linux%20%C2%B7%20xtool-FCC624?style=flat-square&logo=linux&logoColor=black)](https://github.com/xtool-org/xtool)
[![Stato](https://img.shields.io/badge/Stato-in%20pausa-lightgrey?style=flat-square)](#aggiornamenti)
[![Lingua](https://img.shields.io/badge/Lingua-italiano-009246?style=flat-square)](#-funzionalità)

[ron1nOS](../README.md) · [Specifiche](docs/specs/README.md) · [Novità](CHANGELOG.md)

</div>

---

L'app iOS di [ron1nOS](../README.md) usa la stessa API `/api/v1` della dashboard web, su `https://home.ron1n.space`, dietro Cloudflare Access. Si compila sul server di casa con [xtool](https://github.com/xtool-org/xtool) e si installa con SideStore: builder e pagina di download sono nell'hub, in [`infra/ios`](https://github.com/1r0n51uv/ron1n/tree/main/infra/ios).

Fino al 22 dicembre 2026 stava nel repo `ron1nos-ios`: i numeri di PR e issue nel suo changelog sono di quel repo. Lo sviluppo è in pausa.

## ✨ Funzionalità

- **Home**: il prossimo pasto da spuntare, server, torrent e accessi rapidi ai siti di casa.
- **Nutrizione**: piano settimanale, ricette con categorie e procedimento, lista della spesa.
- **Torrent**: aggiunta guidata, gestione, notifiche.
- **File**: i file dei download (crea, sposta, rinomina, elimina, link diretti a scadenza), download da link, estrazione degli archivi e invii FTP.
- **Accesso** con codice a 4 cifre e Face ID.

## Sviluppo

La compilazione avviene sempre in un container, mai sul computer di
sviluppo: la CI di GitHub usa `swift:6.4.1-noble` per formato, lint, build
e test della logica; l'app vera la compila xtool nel container del builder
sul server. Sul computer di sviluppo può mancare la libc di sviluppo e
`swift build` non parte: non è un errore del progetto, si guarda la CI.

I comandi si lanciano da questa cartella. Per provare la logica a mano serve Swift 6.4 per Linux, meglio nel
container `swift:6.4.1-noble`:

```sh
swift format --in-place -r Sources Tests Package.swift   # formato
swift format lint --strict -r Sources Tests Package.swift
swift build && swift test                                # logica, su Linux
```

Su Linux `Sources/Ron1nOS` (SwiftUI) compila vuoto: l'interfaccia si
compila solo con l'SDK iOS, cioè con il builder sul server:

```sh
cd /opt/ron1n
docker compose -f infra/ios/compose.yaml run --rm ios-builder build
```

## Aggiornamenti

Quando la compilazione automatica è accesa (dal 22 dicembre 2026 è in pausa),
ogni merge su `main` che tocca `ios/` arriva da solo: il server controlla `main` ogni 5
minuti, compila e pubblica la nuova versione nella source di SideStore.
In SideStore, una volta: **Sources → +** e
`https://ios.ron1n.space/store/source.json`, poi installa ron1nOS da
lì. Le versioni nuove compaiono in **Updates**.

La versione la scrive il builder: `0.1.N`, con N il numero di commit di
`main`, anche come `CFBundleVersion`. Nell'`Info.plist` contano solo major
e minor (`0.1`); il resto si sovrascrive a ogni build.

Una build di prova di un altro branch, a mano, si scarica dalla pagina
`https://ios.ron1n.space` e si apre con **Condividi → SideStore**.

## Accesso

Il backend sta dietro Cloudflare Access, e l'app entra con il service
token `ron1nos-ios`. Sul server è in `~/.cf-home/ron1nos-ios.json`:
copia il contenuto, poi nell'app tocca **Accesso → Incolla → Salva**. Il
token resta nel Portachiavi del telefono e scade dopo un anno.

Con il login di ron1nOS acceso serve anche la password della dashboard:
nell'app tocca **Accesso**, scrivila e tocca **Entra**. La sessione dura 30
giorni; con **Ricorda con Face ID** acceso la password resta nel Portachiavi
e, quando la sessione scade, l'app la rifà da sola con Face ID.
