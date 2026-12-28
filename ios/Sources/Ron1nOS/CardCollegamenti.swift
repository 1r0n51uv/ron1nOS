#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// Gli accessi rapidi (IOS-026): i siti del server, nel loro widget. Un tocco
  /// apre Safari, tenendo premuto si copia l'indirizzo.
  struct GrigliaCollegamenti: View {
    let quanti: Int
    let righe: Int
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.openURL) private var apri

    private var voci: [(Collegamento, URL)] {
      Collegamento.tutti.prefix(quanti).compactMap { voce in
        voce.url(da: sessione.autenticazione.indirizzo).map { (voce, $0) }
      }
    }

    var body: some View {
      let perRiga = max(1, quanti / righe)
      VStack(spacing: 4) {
        ForEach(0..<righe, id: \.self) { riga in
          HStack(spacing: 4) {
            ForEach(0..<perRiga, id: \.self) { colonna in
              let indice = riga * perRiga + colonna
              if indice < voci.count {
                pulsante(voci[indice].0, url: voci[indice].1)
              } else {
                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
              }
            }
          }
        }
      }
    }

    private func pulsante(_ collegamento: Collegamento, url: URL) -> some View {
      Button {
        apri(url)
      } label: {
        VStack(spacing: 5) {
          Tessera(simbolo: collegamento.simbolo, tinta: collegamento.modulo.colore, lato: 40)
          Text(collegamento.nome)
            .font(.caption2)
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
