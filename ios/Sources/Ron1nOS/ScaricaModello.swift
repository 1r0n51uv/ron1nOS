#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Lo stato di link, archivi e invii FTP (IOS-049) e le azioni su di loro:
  /// uguale nella scheda File e nella pagina Scarica.
  @MainActor
  final class ScaricaModello: ObservableObject {
    @Published private(set) var stato = Carico<StatoScarica>.inCorso
    /// Un'azione è partita e il server non ha ancora risposto.
    @Published private(set) var inCorso = false
    /// Cresce a ogni azione riuscita: dà la vibrazione di conferma.
    @Published private(set) var riuscite = 0

    func carica(_ sessione: Sessione) async {
      let client = sessione.client
      let nuovo = await Carico.da { try await client.statoScarica() }
      // Un aggiornamento fallito dopo il primo non cancella i dati.
      if case .fallito = nuovo, stato.valore != nil { return }
      // Uguale a prima: niente da ridisegnare.
      guard nuovo != stato else { return }
      withAnimation(Stile.molla) { stato = nuovo }
    }

    /// Esegue un'azione, ne mostra l'esito e rilegge. Dice se è riuscita.
    @discardableResult
    func esegui(_ azione: AzioneScarica, avviso: String? = nil, sessione: Sessione) async -> Bool {
      inCorso = true
      defer { inCorso = false }
      do {
        try await sessione.client.esegui(azione)
        riuscite += 1
        if let avviso { sessione.mostra(Avviso(avviso)) }
        await carica(sessione)
        return true
      } catch let errore as APIError {
        sessione.mostra(Avviso(errore.titolo))
      } catch {
        sessione.mostra(Avviso("Non riuscito"))
      }
      return false
    }
  }

  /// Una riga con l'avanzamento: nome, barra, stato e numeri, poi le azioni.
  /// La usano i download da link e gli invii.
  struct RigaScarica<Azioni: View>: View {
    let nome: String
    let stato: String
    let dettagli: String
    let fase: FaseScarica
    var avanzamento: Double?
    var nota: String?
    @ViewBuilder var azioni: () -> Azioni

    var body: some View {
      VStack(alignment: .leading, spacing: 8) {
        VStack(alignment: .leading, spacing: 6) {
          Text(nome)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Stile.testo)
            .lineLimit(2)
            .truncationMode(.middle)
          if let avanzamento {
            Barra(valore: avanzamento, tinta: Modulo.file.colore)
          }
          Text(stato)
            .font(.footnote.weight(.medium))
            .foregroundStyle(colore)
            .contentTransition(.numericText())
          if !dettagli.isEmpty {
            Text(dettagli)
              .font(.system(.caption, design: .monospaced))
              .foregroundStyle(Stile.testoTenue)
              .contentTransition(.numericText())
          }
          if let nota {
            Text(nota)
              .font(.caption)
              .foregroundStyle(Stile.testoTenue)
              .lineLimit(3)
          }
        }
        .accessibilityElement(children: .combine)
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) { azioni() }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var colore: Color {
      switch fase {
      case .active: Modulo.file.colore
      case .error: Stile.brandTesto
      case .waiting, .done: Stile.testoTenue
      }
    }
  }

  /// Un'azione piccola sotto una riga.
  struct AzioneRiga: View {
    let titolo: String
    var distruttiva = false
    let azione: () -> Void

    var body: some View {
      Button(action: azione) {
        Text(titolo)
          .glassChip()
          .foregroundStyle(distruttiva ? Stile.brandTesto : Stile.testo)
      }
      .buttonStyle(StilePremuto())
    }
  }

  /// Cosa mandare a un server FTP: apre il foglio di invio.
  struct DaInviare: Identifiable {
    let percorso: String
    var id: String { percorso }
  }
#endif
