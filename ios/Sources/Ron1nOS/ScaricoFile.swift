#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// Il foglio di condivisione di iOS: salva in File, AirDrop, copia…
  struct FoglioCondivisione: UIViewControllerRepresentable {
    let elementi: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
      UIActivityViewController(activityItems: elementi, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
  }

  /// Cosa si condivide: un file scaricato o un link di download diretto.
  struct DaCondividere: Identifiable {
    let id = UUID()
    let elementi: [Any]
  }

  /// Scarico di un file del server e link diretto (DL-012, DL-013), uguale
  /// nel file manager e nel dettaglio di un torrent.
  @MainActor
  final class ScaricoFile: ObservableObject {
    /// Il percorso su cui si sta lavorando, per il giro di caricamento.
    @Published var inCorso: String?
    @Published var condividi: DaCondividere?
    /// Cresce a ogni esito riuscito: dà la vibrazione di conferma.
    @Published var riuscite = 0

    /// Scarica il file in una cartella temporanea e apre il foglio di
    /// condivisione, da cui si salva dove si vuole.
    func scarica(_ path: String, sessione: Sessione) {
      guard inCorso == nil else { return }
      let richiesta = sessione.client.richiestaScarico(file: path)
      inCorso = path
      Task {
        defer { inCorso = nil }
        do {
          let (temporaneo, risposta) = try await URLSession.shared.download(for: richiesta)
          guard (risposta as? HTTPURLResponse)?.statusCode == 200 else {
            sessione.mostra(Avviso("Download non riuscito"))
            return
          }
          let cartella = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString, isDirectory: true)
          try FileManager.default.createDirectory(at: cartella, withIntermediateDirectories: true)
          let destinazione = cartella.appendingPathComponent(PercorsoFile.nome(path))
          try FileManager.default.moveItem(at: temporaneo, to: destinazione)
          riuscite += 1
          condividi = DaCondividere(elementi: [destinazione])
        } catch {
          sessione.mostra(Avviso("Download non riuscito"))
        }
      }
    }

    /// Crea il link, lo copia negli appunti e apre il foglio di condivisione.
    func link(_ path: String, durata: DurataLink, sessione: Sessione) {
      guard inCorso == nil else { return }
      inCorso = path
      Task {
        defer { inCorso = nil }
        do {
          let link = try await sessione.client.link(file: path, durata: durata)
          UIPasteboard.general.url = link.url
          riuscite += 1
          sessione.mostra(Avviso("Link copiato · vale \(durata.titolo)"))
          condividi = DaCondividere(elementi: [link.url])
        } catch let errore as APIError {
          sessione.mostra(Avviso(errore.titolo))
        } catch {
          sessione.mostra(Avviso("Non riuscito"))
        }
      }
    }
  }

  /// Le durate di un link da cui scegliere, nel menu di un file.
  struct MenuLink: View {
    let path: String
    @ObservedObject var scarico: ScaricoFile
    /// Un foglio di azioni (`confirmationDialog`) non mostra un menu dentro
    /// un menu: lì le durate sono pulsanti in fila, uno per durata.
    var piatto = false
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      if piatto {
        ForEach(DurataLink.allCases, id: \.self) { durata in
          Button("Link diretto · vale \(durata.titolo)", systemImage: "link") {
            scarico.link(path, durata: durata, sessione: sessione)
          }
        }
      } else {
        Menu("Link diretto", systemImage: "link") {
          ForEach(DurataLink.allCases, id: \.self) { durata in
            Button("Vale \(durata.titolo)") { scarico.link(path, durata: durata, sessione: sessione) }
          }
        }
      }
    }
  }
#endif
