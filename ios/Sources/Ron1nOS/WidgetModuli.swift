#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// Un widget della Home, dal suo tipo (IOS-028).
  struct VistaWidget: View {
    let widget: WidgetHome
    let tipo: TipoWidget
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.formati) private var formati
    let apriCasa: () -> Void
    @State private var scaricando = false

    var body: some View {
      Group {
        switch tipo.id {
        case "nutrition.next-meal": pasto
        case "nutrition.calories": calorie
        case "nutrition.supplements": integratori
        case "downloads.speed": velocita
        case "downloads.summary": torrent
        case "downloads.link": incolla
        case "downloads.space": spazio
        case "server.summary": server
        case "server.metric": risorsa
        case "app.links": collegamenti
        case "app.clock": ora
        default: WidgetCasa(widget: widget, tipo: tipo, modello: modello, apri: apriCasa)
        }
      }
      // Le caselle hanno un'altezza fissa: oltre, il testo non ci starebbe.
      .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private var largo: Bool { widget.misura != .piccolo }

    // MARK: - Nutrizione

    private var slot: String {
      sessione.promemoria.slotCorrente(
        minuti: Promemoria.minutiDi(Date(), fuso: sessione.formati.fuso))
    }

    private var pasto: some View {
      GuscioWidget(
        titolo: GiornoDieta.nomiSlot[slot] ?? "Pasto", simbolo: GiornoDieta.simboliSlot[slot] ?? "fork.knife",
        modulo: .nutrizione, acceso: true, azione: { sessione.scheda = .nutrizione }
      ) {
        ContenutoCarico(carico: modello.giorno) { giorno in
          let pasto = giorno.slotInOrdine.first { $0.slot == slot }
          let vista = pasto?.vista(giorno: giorno.date, oggi: giorno.date) ?? .vuoto
          if let pasto, vista != .vuoto, let nome = pasto.planned?.recipeName ?? pasto.elenco {
            HStack(alignment: .bottom, spacing: 12) {
              if largo, let immagine = pasto.planned?.recipeImage {
                FotoRicetta(indirizzo: immagine, forma: .libera)
                  .frame(width: 96, height: 96)
                  .clipShape(RoundedRectangle(cornerRadius: Stile.raggioPiccolo, style: .continuous))
              }
              VStack(alignment: .leading, spacing: 2) {
                Text(nome)
                  .font(largo ? .headline : .subheadline.weight(.semibold))
                  .foregroundStyle(Stile.testo)
                  .lineLimit(largo ? 3 : 2)
                Text(formati.energia(pasto.kcal ?? 0))
                  .font(.system(.caption, design: .monospaced))
                  .foregroundStyle(Stile.testoTenue)
                Spacer(minLength: 0)
                if !largo { spunta(pasto, vista).frame(maxWidth: .infinity, alignment: .trailing) }
              }
              if largo {
                Spacer(minLength: 0)
                spunta(pasto, vista)
              }
            }
            .frame(maxHeight: .infinity, alignment: .top)
          } else {
            NotaWidget("Niente in programma per adesso", righe: 3)
          }
        }
      }
    }

    @ViewBuilder
    private func spunta(_ pasto: SlotGiorno, _ vista: VistaPasto) -> some View {
      if vista == .mangiato {
        PulsanteMangiato(mangiato: true, abilitato: false) {}
      } else if vista == .pianificato, let id = pasto.planned?.id {
        PulsanteMangiato(mangiato: false, inCorso: modello.confermando == id) {
          Task { await modello.mangiato(id, sessione: sessione) }
        }
      }
    }

    private var calorie: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .nutrizione, azione: apriNutrizione) {
        ContenutoCarico(carico: modello.giorno) { giorno in
          HStack(spacing: 16) {
            Anello(
              valore: giorno.avanzamento ?? 0, tinta: Modulo.nutrizione.colore, spessore: 8,
              segnale: giorno.oltre
            ) {
              VStack(spacing: 0) {
                Text(Formato.numero(formati.valoreEnergia(giorno.totals.kcal)))
                  .font(.system(.headline, design: .monospaced))
                  .foregroundStyle(Stile.testo)
                  .lineLimit(1)
                  .minimumScaleFactor(0.6)
                Text(formati.energyUnit.rawValue).font(.caption2).foregroundStyle(Stile.testoTenue)
              }
              .padding(12)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if largo {
              VStack(alignment: .leading, spacing: 8) {
                if let rimanenti = giorno.testoRimanenti(formati) { NotaWidget(rimanenti, righe: 1) }
                macro("Proteine", "protein", giorno.totals.protein, giorno.goal?.protein)
                macro("Carboidrati", "carbs", giorno.totals.carbs, giorno.goal?.carbs)
                macro("Grassi", "fat", giorno.totals.fat, giorno.goal?.fat)
              }
              .frame(maxWidth: .infinity)
            }
          }
          .accessibilityElement(children: .combine)
        }
      }
    }

    private func macro(_ nome: String, _ chiave: String, _ grammi: Double, _ obiettivo: Double?) -> some View
    {
      VStack(alignment: .leading, spacing: 3) {
        HStack {
          Text(nome).foregroundStyle(Stile.testoTenue)
          Spacer()
          Text("\(Formato.numero(grammi)) g").foregroundStyle(Stile.testo)
        }
        .font(.caption2)
        if let obiettivo, obiettivo > 0 {
          Barra(valore: grammi / obiettivo, tinta: Color(Palette.macro(chiave)), altezza: 4)
        }
      }
    }

    private var integratori: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .nutrizione, azione: apriNutrizione) {
        ContenutoCarico(carico: modello.giorno) { giorno in
          VStack(alignment: .leading, spacing: 6) {
            Text(giorno.testoIntegratori)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Stile.testo)
              .lineLimit(2)
            if let mancano = giorno.mancanoIntegratori { NotaWidget(mancano, righe: 3) }
          }
        }
      }
    }

    private func apriNutrizione() { sessione.scheda = .nutrizione }

    // MARK: - Download e file

    private var velocita: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .torrent, azione: apriTorrent) {
        ContenutoCarico(carico: modello.download) { download in
          VStack(alignment: .leading, spacing: 6) {
            NumeroGrande(testo: Formato.velocita(download.downloadSpeed), misura: largo ? 34 : 24)
            NotaWidget(sottotitolo(download))
          }
        }
      }
    }

    private func sottotitolo(_ download: Download) -> String {
      switch download.attivi.count {
      case 0: download.torrents.isEmpty ? "Niente in coda" : "Fermo · \(download.torrents.count) torrent"
      case 1: "1 in download"
      case let n: "\(n) in download"
      }
    }

    private var torrent: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .torrent, azione: apriTorrent) {
        ContenutoCarico(carico: modello.download) { download in
          let quanti = widget.misura == .grande ? 6 : 2
          VStack(alignment: .leading, spacing: 10) {
            ForEach((download.attivi + download.altri).prefix(quanti), id: \.hash) { t in
              VStack(alignment: .leading, spacing: 4) {
                Text(t.name).font(.footnote).foregroundStyle(Stile.testo).lineLimit(1).truncationMode(.middle)
                Barra(
                  valore: t.progress,
                  tinta: t.state == .downloading ? Modulo.torrent.colore : Stile.testoTenue,
                  segnale: t.state == .error, altezza: 4)
                Text(t.state == .downloading ? t.dettaglio : t.rigaBreve)
                  .font(.system(.caption2, design: .monospaced))
                  .foregroundStyle(Stile.testoTenue)
                  .lineLimit(1)
              }
            }
            if download.torrents.isEmpty { NotaWidget("Nessun torrent") }
          }
        }
      }
    }

    private func apriTorrent() { sessione.scheda = .torrent }

    /// Il link copiato va al server con un tocco.
    private var incolla: some View {
      GuscioWidget(
        titolo: largo ? tipo.nome : "Scarica", simbolo: tipo.simbolo, modulo: .file,
        azione: { Task { await scaricaCopiato() } }
      ) {
        HStack(spacing: 14) {
          ZStack {
            Circle().fill(Modulo.file.colore)
            if scaricando {
              ProgressView().tint(Stile.inchiostro)
            } else {
              Image(systemName: "doc.on.clipboard").font(.title3.weight(.semibold))
                .foregroundStyle(Stile.inchiostro)
            }
          }
          .frame(width: 52, height: 52)
          if largo { NotaWidget("Copia un link, poi tocca qui: lo scarica il server", righe: 3) }
        }
        .frame(maxHeight: .infinity, alignment: largo ? .leading : .center)
        if !largo { NotaWidget("Tocca per incollare il link", righe: 2) }
      }
      .disabled(scaricando)
    }

    private func scaricaCopiato() async {
      guard let testo = UIPasteboard.general.string, !testo.isEmpty else {
        return sessione.mostra(Avviso("Non hai copiato nessun link"))
      }
      scaricando = true
      defer { scaricando = false }
      do throws(APIError) {
        try await sessione.client.esegui(AzioneScarica.aggiungi(testo: testo))
        sessione.mostra(Avviso("Aggiunto, parte da solo", azione: "Apri")) { sessione.mostraScarica() }
        await modello.carica(sessione)
      } catch {
        sessione.mostra(Avviso(error.titolo))
      }
    }

    private var spazio: some View {
      GuscioWidget(
        titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .file, azione: { sessione.scheda = .file }
      ) {
        if let libero = modello.scarica?.freeBytes {
          VStack(alignment: .leading, spacing: 6) {
            NumeroGrande(testo: Formato.dimensione(libero))
            NotaWidget("Sul disco dei download")
          }
        } else {
          NotaWidget("Non disponibile")
        }
      }
    }

    // MARK: - Server

    private var server: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .server) {
        ContenutoCarico(carico: modello.server) { stato in
          VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 0) {
              ForEach(stato.risorse, id: \.nome) { r in
                VStack(spacing: 4) {
                  Anello(
                    valore: r.valore, tinta: Modulo.server.colore, spessore: largo ? 6 : 4, segnale: r.segnale
                  ) {
                    Text(r.testo.replacingOccurrences(of: "%", with: ""))
                      .font(.system(largo ? .footnote : .caption2, design: .monospaced).weight(.semibold))
                      .foregroundStyle(r.segnale ? Stile.brandTesto : Stile.testo)
                      .lineLimit(1)
                      .minimumScaleFactor(0.6)
                      .padding(.horizontal, 5)
                  }
                  .frame(width: largo ? 56 : 38, height: largo ? 56 : 38)
                  Text(r.nome).font(.caption2.weight(.medium)).foregroundStyle(Stile.testoTenue)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(r.nome) \(r.testo)")
              }
            }
            if let caldo = stato.caldo {
              Pillola(testo: caldo, tono: .alert)
            } else {
              NotaWidget(largo ? stato.riepilogo : stato.temperaturaEUptime, righe: 1)
            }
            if widget.misura == .grande {
              ForEach(stato.piuPesanti(4), id: \.name) { c in
                RigaValore(nome: c.name, valore: Formato.memoria(c.memBytes)).lineLimit(1)
              }
            }
          }
        }
      }
    }

    private var risorsa: some View {
      let scelta = widget.scelta ?? "cpu"
      let nome = tipo.opzione?.scelte.first { $0.valore == scelta }?.nome ?? tipo.nome
      return GuscioWidget(titolo: nome, simbolo: tipo.simbolo, modulo: .server) {
        ContenutoCarico(carico: modello.server) { stato in
          if scelta == "net" {
            VStack(alignment: .leading, spacing: 8) {
              if let rete = stato.net {
                Label(Formato.velocita(rete.rxBps), systemImage: "arrow.down")
                Label(Formato.velocita(rete.txBps), systemImage: "arrow.up")
              } else {
                NotaWidget("Rete non misurata")
              }
            }
            .font(.system(largo ? .title3 : .subheadline, design: .monospaced).weight(.semibold))
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
          } else if let r = stato.risorse.first(where: { $0.nome == nome }) {
            if largo {
              VStack(alignment: .leading, spacing: 10) {
                NumeroGrande(testo: r.testo, misura: 38)
                Barra(valore: r.valore, tinta: Modulo.server.colore, segnale: r.segnale, altezza: 8)
              }
            } else {
              Anello(valore: r.valore, tinta: Modulo.server.colore, spessore: 9, segnale: r.segnale) {
                NumeroGrande(testo: r.testo, misura: 22).padding(12)
              }
              .aspectRatio(1, contentMode: .fit)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
          }
        }
      }
    }

    // MARK: - App

    private var collegamenti: some View {
      GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .home) {
        GrigliaCollegamenti(
          quanti: widget.misura == .grande ? 16 : 5, righe: widget.misura == .grande ? 4 : 1)
      }
    }

    private var ora: some View {
      TimelineView(.everyMinute) { tempo in
        let italiano = Locale(identifier: "it_IT")
        GuscioWidget(titolo: tipo.nome, simbolo: tipo.simbolo, modulo: .home) {
          VStack(alignment: .leading, spacing: 4) {
            NumeroGrande(
              testo: tempo.date.formatted(
                .dateTime.hour(.twoDigits(amPM: .omitted)).minute().locale(italiano)),
              misura: largo ? 58 : 38)
            Text(
              tempo.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(italiano))
            )
            .font(.footnote)
            .foregroundStyle(Stile.testoTenue)
            .lineLimit(2)
          }
        }
      }
    }
  }
#endif
