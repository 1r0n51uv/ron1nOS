#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Il foglio per mandare un file o una cartella a un server FTP (IOS-049):
  /// uno salvato, o uno nuovo da usare e, volendo, salvare.
  struct InvioView: View {
    let percorso: String
    @ObservedObject var modello: ScaricaModello
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    @AppStorage("ultimoServerFTP") private var ultimo = ""
    /// Il server scelto; nil per uno nuovo.
    @State private var scelto: String?
    /// Il server salvato di cui si stanno cambiando i dati.
    @State private var modificato: String?
    @State private var dati = DatiServerFTP()
    @State private var salva = true
    @State private var daEliminare: ServerFTP?
    @State private var pronto = false

    init(percorso: String, modello: ScaricaModello) {
      self.percorso = percorso
      self.modello = modello
      // Subito il server giusto: con i campi che comparivano e sparivano il
      // foglio si apriva in movimento.
      let server = modello.stato.valore?.servers ?? []
      let ultimo = UserDefaults.standard.string(forKey: "ultimoServerFTP") ?? ""
      _scelto = State(initialValue: server.contains { $0.id == ultimo } ? ultimo : server.first?.id)
      _pronto = State(initialValue: modello.stato.valore != nil)
    }

    private var server: [ServerFTP] { modello.stato.valore?.servers ?? [] }
    private var conCampi: Bool { scelto == nil || modificato != nil }

    var body: some View {
      NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: Stile.traCard) {
            HStack(spacing: 12) {
              Tessera(simbolo: "paperplane.fill", tinta: Modulo.file.colore, lato: 36)
              Text(PercorsoFile.nome(percorso))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Stile.testo)
                .lineLimit(3)
                .truncationMode(.middle)
            }
            .glassPanel()
            if modificato == nil { elenco }
            if conCampi { campi }
          }
          .padding(.horizontal, Stile.margine)
          .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .sfondoPagina()
        .navigationTitle(modificato == nil ? "Invia via FTP" : "Modifica server")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button(modificato == nil ? "Annulla" : "Indietro") {
              if modificato == nil { chiudi() } else { withAnimation(Stile.molla) { modificato = nil } }
            }
          }
        }
        .azioniInBasso {
          AzioneBarra(
            titolo: modificato == nil ? "Invia" : "Salva",
            simbolo: modificato == nil ? "paperplane.fill" : "checkmark", principale: true,
            inCorso: modello.inCorso
          ) {
            Task { await conferma() }
          }
          .disabled(conCampi && !dati.valido)
        }
        .confirmationDialog(
          "Eliminare il server \(daEliminare?.name ?? "")?",
          isPresented: Binding(get: { daEliminare != nil }, set: { if !$0 { daEliminare = nil } }),
          titleVisibility: .visible
        ) {
          Button("Elimina", role: .destructive) { [voce = daEliminare] in
            guard let voce else { return }
            Task {
              if await modello.esegui(.eliminaServer(id: voce.id), sessione: sessione), scelto == voce.id {
                scelto = server.first?.id
              }
            }
          }
          Button("Annulla", role: .cancel) {}
        }
        .task {
          if modello.stato.valore == nil { await modello.carica(sessione) }
          guard !pronto else { return }
          pronto = true
          scelto = server.contains { $0.id == ultimo } ? ultimo : server.first?.id
        }
      }
    }

    // MARK: - Server salvati

    private var elenco: some View {
      VStack(alignment: .leading, spacing: 4) {
        ForEach(server) { voce in
          HStack(spacing: 4) {
            scelta(voce.name, sotto: voce.indirizzo, attiva: scelto == voce.id) { scelto = voce.id }
            Menu {
              Button("Modifica", systemImage: "pencil") {
                dati = DatiServerFTP(voce)
                withAnimation(Stile.molla) { modificato = voce.id }
              }
              Button("Elimina", systemImage: "trash", role: .destructive) { daEliminare = voce }
            } label: {
              Image(systemName: "ellipsis")
                .foregroundStyle(Stile.testoTenue)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(StilePremuto())
            .accessibilityLabel("Altro per \(voce.name)")
          }
        }
        scelta("Nuovo server", sotto: nil, attiva: scelto == nil) {
          dati = DatiServerFTP()
          scelto = nil
        }
      }
      .glassPanel()
      .sensoryFeedback(.selection, trigger: scelto)
    }

    private func scelta(
      _ titolo: String, sotto: String?, attiva: Bool, azione: @escaping () -> Void
    ) -> some View {
      Button {
        withAnimation(Stile.molla) { azione() }
      } label: {
        HStack(spacing: 12) {
          Image(systemName: attiva ? "checkmark.circle.fill" : "circle")
            .font(.title3)
            .foregroundStyle(attiva ? Modulo.file.colore : Stile.testoTenue)
            .contentTransition(.symbolEffect(.replace))
          VStack(alignment: .leading, spacing: 2) {
            Text(titolo).font(.subheadline).foregroundStyle(Stile.testo)
            if let sotto {
              Text(sotto)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Stile.testoTenue)
                .lineLimit(1)
                .truncationMode(.middle)
            }
          }
          Spacer(minLength: 0)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
      }
      .buttonStyle(StilePremuto())
      .accessibilityAddTraits(attiva ? .isSelected : [])
    }

    // MARK: - Dati di un server

    private var campi: some View {
      VStack(alignment: .leading, spacing: 14) {
        campo("Nome", "Per esempio NAS", $dati.name)
        campo("Indirizzo", "192.168.1.10", $dati.host, tastiera: .URL)
        VStack(alignment: .leading, spacing: 6) {
          etichetta("Porta")
          TextField("21", value: $dati.port, format: .number.grouping(.never))
            .keyboardType(.numberPad)
            .foregroundStyle(Stile.testo)
            .glassChip()
        }
        campo("Utente", "Vuoto se non serve", $dati.user)
        VStack(alignment: .leading, spacing: 6) {
          etichetta("Password")
          SecureField(
            modificato == nil ? "Vuota se non serve" : "Vuota: resta quella salvata", text: $dati.password
          )
          .foregroundStyle(Stile.testo)
          .glassChip()
        }
        campo("Cartella", "/", $dati.folder)
        Toggle("Collegamento cifrato (FTPS)", isOn: $dati.tls)
        if modificato == nil { Toggle("Salva questo server", isOn: $salva) }
      }
      .font(.subheadline)
      .foregroundStyle(Stile.testo)
      .tint(Modulo.file.colore)
      .glassPanel()
      .sensoryFeedback(.selection, trigger: dati.tls)
      .sensoryFeedback(.selection, trigger: salva)
    }

    private func etichetta(_ testo: String) -> some View {
      Text(testo).font(.footnote).foregroundStyle(Stile.testoTenue)
    }

    private func campo(
      _ nome: String, _ esempio: String, _ testo: Binding<String>, tastiera: UIKeyboardType = .default
    ) -> some View {
      VStack(alignment: .leading, spacing: 6) {
        etichetta(nome)
        TextField(esempio, text: testo)
          .keyboardType(tastiera)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .foregroundStyle(Stile.testo)
          .glassChip()
      }
    }

    private func conferma() async {
      if let modificato {
        if await modello.esegui(
          .salvaServer(id: modificato, dati: dati), avviso: "Salvato", sessione: sessione)
        {
          withAnimation(Stile.molla) { self.modificato = nil }
        }
        return
      }
      let azione: AzioneScarica =
        scelto.map { .invia(percorso: percorso, server: $0) }
        ?? .inviaNuovo(percorso: percorso, dati: dati, salva: salva)
      if await modello.esegui(azione, avviso: "Invio avviato", sessione: sessione) {
        if let scelto { ultimo = scelto }
        chiudi()
      }
    }
  }
#endif
