#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// La scheda Casa (IOS-029), anche dai widget della Home: scene, stanze con i loro
  /// dispositivi, robot, cosa suona, PlayStation, consumi e automazioni.
  struct CasaView: View {
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione

    private let colonne = [
      GridItem(.flexible(), spacing: Stile.traCard), GridItem(.flexible(), spacing: Stile.traCard),
    ]

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: Stile.traCard) {
          switch modello.casa {
          case .inCorso:
            Scheletro(righe: 6).glassPanel()
          case .spento:
            NotaWidget("Il modulo Casa è spento.")
          case .fallito(.stato(503)):
            StatoVuoto(
              simbolo: "house.fill", titolo: "Casa non ancora collegata",
              testo: "Sul server manca il token di Home Assistant (HASS_TOKEN).", tinta: Modulo.casa.colore)
          case .fallito(let errore):
            SezioneErrore(errore: errore).glassPanel()
          case .pronto(let casa):
            contenuto(casa)
          }
        }
        .padding(.horizontal, Stile.margine)
        .padding(.bottom, 24)
      }
      .paginaScheda()
      .environment(\.modulo, .casa)
      .navigationTitle("Casa")
      .sensoryFeedback(.success, trigger: modello.riusciti)
      .task(id: sessione.versione) { await modello.caricaCasa(sessione) }
      .aggiornaOgni(4) { await modello.caricaCasa(sessione) }
      .refreshable { await modello.caricaCasa(sessione) }
    }

    @ViewBuilder
    private func contenuto(_ casa: StatoCasa) -> some View {
      HStack {
        Text(casa.riassunto).font(.subheadline).foregroundStyle(Stile.testoTenue)
        Spacer()
        if let m = casa.weather, let gradi = m.temperature {
          Label("\(gradi)°", systemImage: m.simbolo).font(.subheadline).foregroundStyle(Stile.testo)
        }
      }
      if !casa.scenes.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(casa.scenes) { s in
              Button {
                modello.comanda(.scena(s.id), avviso: "Scena \(s.name)", sessione: sessione)
              } label: {
                HStack(spacing: 8) {
                  if modello.inAttesa.contains(s.id) {
                    ProgressView().controlSize(.small)
                  } else {
                    Image(systemName: s.simbolo).foregroundStyle(Modulo.casa.colore)
                  }
                  Text(s.name)
                }
                .glassChip()
              }
              .buttonStyle(StilePremuto())
            }
          }
        }
      }
      ForEach(casa.stanze) { stanza in
        titolo(stanza.nome, sotto: stanza.testo)
        LazyVGrid(columns: colonne, spacing: Stile.traCard) {
          ForEach(stanza.dispositivi) { d in
            TesseraDispositivo(dispositivo: d, modello: modello).frame(height: 150)
          }
        }
      }
      ForEach(casa.players) { l in
        VStack(alignment: .leading, spacing: 10) {
          IntestazioneCard(titolo: l.name, simbolo: "play.circle.fill", tinta: Modulo.casa.colore)
          Text(l.title).font(.headline).foregroundStyle(Stile.testo).lineLimit(2)
          if let sotto = l.subtitle { NotaWidget(sotto) }
          ComandiLettore(lettore: l, modello: modello)
        }
        .glassPanel()
      }
      if let console = casa.console {
        VStack(alignment: .leading, spacing: 10) {
          IntestazioneCard(titolo: console.name, simbolo: "gamecontroller.fill", tinta: Modulo.casa.colore)
          DatiConsole(console: console, conTrofei: true)
        }
        .glassPanel()
      }
      if let consumi = casa.energy {
        VStack(alignment: .leading, spacing: 10) {
          IntestazioneCard(titolo: "Consumi di oggi", simbolo: "bolt.fill", tinta: Modulo.casa.colore)
          NumeroGrande(testo: consumi.testo)
          BarreConsumi(consumi: consumi).frame(height: 70)
          NotaWidget("Ultime \(consumi.hours.count) ore, delle prese che misurano")
        }
        .glassPanel()
      }
      if !casa.automations.isEmpty {
        VStack(alignment: .leading, spacing: 10) {
          IntestazioneCard(
            titolo: "Automazioni", simbolo: "clock.arrow.2.circlepath", tinta: Modulo.casa.colore)
          ForEach(casa.automations) { RigaAutomazione(automazione: $0, modello: modello) }
        }
        .glassPanel()
      }
    }

    private func titolo(_ testo: String, sotto: String) -> some View {
      HStack(alignment: .firstTextBaseline) {
        Text(testo).font(.headline).foregroundStyle(Stile.testo)
        Spacer()
        Text(sotto).font(.caption).foregroundStyle(Stile.testoTenue)
      }
      .padding(.top, 8)
    }
  }
#endif
