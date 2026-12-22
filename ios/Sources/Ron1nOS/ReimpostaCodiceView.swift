#if canImport(SwiftUI)
  import LocalAuthentication
  import Ron1nKit
  import SwiftUI

  /// Un codice nuovo per ron1nOS senza sapere il vecchio (IOS-095). Prima di
  /// mandarlo si conferma con Face ID o con il codice del telefono: chi ha in
  /// mano il telefono sbloccato non basta.
  struct ReimpostaCodiceView: View {
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    let ricordaConFaceID: Bool
    let fatto: () -> Void

    @State private var nuovo = ""
    @State private var ripetuto = ""
    @State private var avviso: String?
    @State private var inCorso = false

    private var tinta: Color { Modulo.server.colore }

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: 14) {
          IntestazioneCard(titolo: "Codice nuovo", simbolo: "key.fill", tinta: tinta)
          Text(
            "Vale subito anche sul web, al posto di quello vecchio. Gli altri dispositivi dovranno entrare di nuovo."
          )
          .font(.footnote)
          .foregroundStyle(Stile.testoTenue)
          campo("Codice nuovo", testo: $nuovo)
          campo("Ripeti il codice", testo: $ripetuto)
          if let avviso {
            Text(avviso)
              .font(.footnote)
              .foregroundStyle(Stile.brandTesto)
          }
          HStack(spacing: 8) {
            Button {
              Task { await reimposta() }
            } label: {
              HStack(spacing: 8) {
                if inCorso { ProgressView().tint(Stile.inchiostro) }
                Text(inCorso ? "Cambio" : "Cambia codice")
              }
            }
            .pulsantePieno(tinta)
            .disabled(inCorso || nuovo.count != 4 || ripetuto.count != 4)
            Button("Annulla") { chiudi() }
              .glassChip()
              .disabled(inCorso)
          }
          .buttonStyle(StilePremuto())
        }
        .padding(24)
      }
      .background(Stile.sfondo)
      .presentationDetents([.medium, .large])
      .presentationDragIndicator(.visible)
      .preferredColorScheme(.dark)
    }

    private func campo(_ titolo: String, testo: Binding<String>) -> some View {
      VStack(alignment: .leading, spacing: 6) {
        Text(titolo)
          .font(.footnote)
          .foregroundStyle(Stile.testoTenue)
        SecureField(
          "",
          text: Binding(
            get: { testo.wrappedValue },
            set: { testo.wrappedValue = String($0.filter(\.isNumber).prefix(4)) }),
          prompt: Text("····").foregroundStyle(Stile.testoTenue)
        )
        .keyboardType(.numberPad)
        .textContentType(.newPassword)
        .font(.system(.title3, design: .monospaced).weight(.semibold))
        .tracking(10)
        .multilineTextAlignment(.center)
        .foregroundStyle(Stile.testo)
        .frame(minHeight: 48)
        .background(Stile.velo, in: RoundedRectangle(cornerRadius: Stile.raggioPiccolo, style: .continuous))
        .overlay(
          RoundedRectangle(cornerRadius: Stile.raggioPiccolo, style: .continuous).strokeBorder(Stile.bordo)
        )
        .accessibilityLabel(titolo)
      }
    }

    private func reimposta() async {
      guard nuovo == ripetuto else {
        avviso = "I due codici non coincidono."
        return
      }
      inCorso = true
      defer { inCorso = false }
      guard await confermaPersona() else {
        avviso = "Serve Face ID o il codice del telefono."
        return
      }
      do {
        switch try await sessione.autenticazione.reimposta(
          codice: nuovo, ricordaConFaceID: ricordaConFaceID)
        {
        case .fatto:
          fatto()
          sessione.mostra(Avviso("Codice cambiato"))
          chiudi()
        case .nonAttiva:
          avviso = "Sul server la reimpostazione non è attiva."
        case .rifiutata:
          avviso = "Il server non ha riconosciuto Cloudflare Access."
        }
      } catch let errore as APIError {
        if case .accesso = errore {
          avviso = "\(errore.titolo): prima salva quella nuova in Cloudflare Access, qui sotto."
        } else {
          avviso = errore.titolo
        }
      } catch {
        avviso = "Codice cambiato, ma il Portachiavi non l'ha salvato: entra con quello nuovo."
        fatto()
      }
    }

    private func confermaPersona() async -> Bool {
      let contesto = LAContext()
      return
        (try? await contesto.evaluatePolicy(
          .deviceOwnerAuthentication, localizedReason: "Conferma per cambiare il codice di ron1nOS")) ?? false
    }
  }
#endif
