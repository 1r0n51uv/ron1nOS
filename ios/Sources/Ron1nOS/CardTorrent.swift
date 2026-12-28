#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Download, mezza larghezza nella Home: la velocità totale e quanti
  /// torrent scaricano. Si apre la pagina Torrent.
  struct CardTorrent: View {
    let carico: Carico<Download>

    var body: some View {
      Card(titolo: "Download", modulo: .torrent, carico: carico, freccia: true) { download in
        VStack(alignment: .leading, spacing: 4) {
          Text(Formato.velocita(download.downloadSpeed))
            .font(.system(.title3, design: .monospaced).weight(.semibold))
            .foregroundStyle(Stile.testo)
            .contentTransition(.numericText())
            .lineLimit(1)
            .minimumScaleFactor(0.6)
          Text(sottotitolo(download))
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(Stile.testoTenue)
            .lineLimit(2)
        }
        .frame(maxHeight: .infinity, alignment: .top)
      }
    }

    private func sottotitolo(_ download: Download) -> String {
      switch download.attivi.count {
      case 0: download.torrents.isEmpty ? "Niente in coda" : "Fermo · \(download.torrents.count) torrent"
      case 1: "1 in download"
      case let n: "\(n) in download"
      }
    }
  }
#endif
