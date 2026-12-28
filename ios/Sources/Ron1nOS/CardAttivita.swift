#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// In corso (IOS-027): tutto quello che si muove, a tutta larghezza nella
  /// Home. Torrent, download da link, estrazioni e invii FTP, ognuno con la
  /// sua barra. C'è solo quando qualcosa è attivo.
  struct CardAttivita: View {
    let attivita: [Attivita]
    let apri: (Attivita) -> Void

    var body: some View {
      VStack(alignment: .leading, spacing: 14) {
        IntestazioneCard(titolo: "In corso", simbolo: "arrow.up.arrow.down", tinta: Modulo.home.colore) {
          Text("\(attivita.count)")
            .font(.system(.footnote, design: .monospaced).weight(.semibold))
            .foregroundStyle(Stile.testoTenue)
            .contentTransition(.numericText())
        }
        ForEach(attivita.prefix(Attivita.visibili)) { voce in
          Button {
            apri(voce)
          } label: {
            riga(voce)
          }
          .buttonStyle(StilePremuto())
          .accessibilityHint(voce.genere == .torrent ? "Apre Torrent" : "Apre Scarica")
        }
        if attivita.count > Attivita.visibili {
          Text("+\(attivita.count - Attivita.visibili) in corso")
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(Stile.testoTenue)
        }
      }
      .glassPanel()
    }

    private func riga(_ voce: Attivita) -> some View {
      HStack(alignment: .top, spacing: 12) {
        Tessera(simbolo: voce.simbolo, tinta: voce.modulo.colore, lato: 32)
        VStack(alignment: .leading, spacing: 6) {
          Text(voce.nome)
            .font(.subheadline)
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .truncationMode(.middle)
          Barra(valore: voce.avanzamento, tinta: voce.modulo.colore)
          HStack(spacing: 8) {
            Text(voce.dettaglio)
              .foregroundStyle(Stile.testo.opacity(0.85))
              .contentTransition(.numericText())
            Spacer(minLength: 0)
            Text(voce.etichetta).foregroundStyle(Stile.testoTenue)
          }
          .font(.system(.caption, design: .monospaced))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
        }
      }
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
    }
  }
#endif
