#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// Gli accessi rapidi (IOS-026): i siti del server in una griglia, sempre in
  /// fondo alla Home. Un tocco apre Safari, tenendo premuto si copia
  /// l'indirizzo.
  struct CardCollegamenti: View {
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.openURL) private var apri

    private let colonne = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
      VStack(alignment: .leading, spacing: 14) {
        IntestazioneCard(titolo: "Accessi rapidi", simbolo: "link", tinta: Modulo.home.colore)
        LazyVGrid(columns: colonne, spacing: 14) {
          ForEach(Collegamento.tutti) { collegamento in
            if let url = collegamento.url(da: sessione.autenticazione.indirizzo) {
              pulsante(collegamento, url: url)
            }
          }
        }
      }
      .glassPanel()
    }

    private func pulsante(_ collegamento: Collegamento, url: URL) -> some View {
      Button {
        apri(url)
      } label: {
        VStack(spacing: 6) {
          Tessera(simbolo: collegamento.simbolo, tinta: collegamento.modulo.colore, lato: 44)
          Text(collegamento.nome)
            .font(.caption)
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
      }
      .buttonStyle(StilePremuto())
      .contextMenu {
        Button {
          UIPasteboard.general.url = url
          sessione.mostra(Avviso("Indirizzo copiato"))
        } label: {
          Label("Copia indirizzo", systemImage: "doc.on.doc")
        }
      }
      .accessibilityLabel(collegamento.nome)
      .accessibilityHint("Apre \(url.host() ?? "") in Safari")
    }
  }
#endif
