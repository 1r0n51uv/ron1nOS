#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// La pagina Scarica (IOS-049, DL-014): un link incollato lo scarica il
  /// server. Sotto, i download con l'avanzamento, l'estrazione degli archivi e
  /// gli invii FTP. Si aggiorna ogni 3 secondi.
  struct ScaricaView: View {
    @EnvironmentObject private var sessione: Sessione
    @StateObject private var modello = ScaricaModello()
    @State private var link = ""
    @State private var risposta = ""
    @State private var password = ""
    @State private var daSbloccare: VoceScarica?
    @State private var daEliminare: VoceScarica?
    @State private var daFermare: VoceScarica?
    @State private var daInviare: DaInviare?
    @FocusState private var scrive: Bool

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: Stile.traCard) {
          nuovoLink
            .comparsa(0)
          switch modello.stato {
          case .inCorso:
            Scheletro(righe: 5).glassPanel().transition(.blurReplace)
          case .spento:
            Text("Il modulo Download è spento.")
              .font(.subheadline)
              .foregroundStyle(Stile.testoTenue)
          case .fallito(let errore):
            if errore == .stato(503) {
              StatoVuoto(
                simbolo: "bolt.slash.fill", titolo: "Scarica non risponde",
                testo: "Sul server dev'essere acceso lo stack pyload. Riprovo da solo.",
                tinta: Modulo.file.colore)
            } else {
              SezioneErrore(errore: errore).glassPanel()
            }
          case .pronto(let stato):
            if let captcha = stato.captcha { chiede(captcha) }
            download(stato)
              .comparsa(1)
            if !stato.transfers.isEmpty { invii(stato) }
          }
        }
        .padding(.horizontal, Stile.margine)
        .padding(.bottom, 24)
      }
      .scrollDismissesKeyboard(.interactively)
      .paginaScheda()
      .navigationTitle("Scarica")
      .navigationBarTitleDisplayMode(.inline)
      .sensoryFeedback(.success, trigger: modello.riuscite)
      .task(id: sessione.versione) { await modello.carica(sessione) }
      .aggiornaOgni(3) { await modello.carica(sessione) }
      .refreshable { await modello.carica(sessione) }
      .alert("Password dell'archivio", isPresented: presente($daSbloccare)) {
        TextField("Password", text: $password)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
        Button("Estrai") { [voce = daSbloccare, password] in
          if let voce { esegui(.estrai(nome: voce.name, password: password)) }
        }
        Button("Annulla", role: .cancel) {}
      }
      .confirmationDialog(
        "Interrompere il download?", isPresented: presente($daFermare), titleVisibility: .visible
      ) {
        Button("Interrompi", role: .destructive) { [voce = daFermare] in
          if let voce { esegui(.togli(id: voce.id)) }
        }
        Button("Continua", role: .cancel) {}
      }
      .confirmationDialog(
        "Eliminare \(daEliminare?.name ?? "")?", isPresented: presente($daEliminare),
        titleVisibility: .visible
      ) {
        if let voce = daEliminare { sceltePerEliminare(voce) }
      }
      .sheet(item: $daInviare) { cosa in
        InvioView(percorso: cosa.percorso, modello: modello)
          .environmentObject(sessione)
          .environment(\.modulo, .file)
          .buttonStyle(StilePremuto())
      }
    }

    // MARK: - Aggiungere

    private var nuovoLink: some View {
      VStack(alignment: .leading, spacing: 12) {
        TextField("Incolla uno o più link", text: $link, axis: .vertical)
          .lineLimit(2...6)
          .focused($scrive)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .foregroundStyle(Stile.testo)
          .padding(12)
          .background(
            Stile.velo, in: RoundedRectangle(cornerRadius: Stile.raggioPiccolo, style: .continuous))
        HStack(spacing: 8) {
          Button {
            guard let testo = UIPasteboard.general.string, !testo.isEmpty else {
              return sessione.mostra(Avviso("Non hai copiato nessun testo"))
            }
            link = link.isEmpty ? testo : "\(link)\n\(testo)"
          } label: {
            Text("Incolla").glassChip()
          }
          Button {
            scrive = false
            Task {
              if await modello.esegui(
                .aggiungi(testo: link), avviso: "Aggiunto, parte da solo", sessione: sessione)
              {
                link = ""
              }
            }
          } label: {
            Text("Scarica").frame(maxWidth: .infinity).pulsantePieno(Modulo.file.colore)
          }
          .disabled(vuoto(link) || modello.inCorso)
        }
        .buttonStyle(StilePremuto())
      }
      .glassPanel(tinta: Modulo.file.colore)
    }

    /// Un captcha con un testo da leggere si risolve qui; gli altri in pyLoad.
    private func chiede(_ captcha: CaptchaScarica) -> some View {
      VStack(alignment: .leading, spacing: 12) {
        IntestazioneCard(
          titolo: "Serve un captcha", simbolo: "person.fill.questionmark", tinta: Modulo.file.colore)
        if let dati = captcha.dati, let immagine = UIImage(data: dati) {
          Image(uiImage: immagine)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: 120)
            .background(.white, in: RoundedRectangle(cornerRadius: Stile.raggioPiccolo))
            .accessibilityLabel("Immagine con il testo da scrivere")
          TextField("Scrivi quello che leggi", text: $risposta)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .foregroundStyle(Stile.testo)
            .glassChip()
          Button {
            esegui(.captcha(id: captcha.id, testo: risposta))
            risposta = ""
          } label: {
            Text("Invia").frame(maxWidth: .infinity).pulsantePieno(Modulo.file.colore)
          }
          .disabled(vuoto(risposta))
        } else {
          Text("Questo si risolve solo in pyLoad, dagli accessi rapidi della Home.")
            .font(.subheadline)
            .foregroundStyle(Stile.testoTenue)
        }
      }
      .glassPanel()
    }

    // MARK: - Download

    @ViewBuilder
    private func download(_ stato: StatoScarica) -> some View {
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text("Download").font(.headline).foregroundStyle(Stile.testo)
          Text(
            [
              stato.speed > 0 ? Formato.velocita(stato.speed) : nil,
              "\(Formato.dimensione(stato.freeBytes)) liberi",
            ]
            .compactMap { $0 }.joined(separator: " · ")
          )
          .font(.system(.caption, design: .monospaced))
          .foregroundStyle(Stile.testoTenue)
          .contentTransition(.numericText())
        }
        Spacer(minLength: 8)
        if stato.pulibile {
          AzioneRiga(titolo: "Pulisci") { esegui(.pulisci) }
        }
        if stato.paused || !stato.items.isEmpty {
          AzioneRiga(titolo: stato.paused ? "Riprendi" : "Pausa") { esegui(.pausa(!stato.paused)) }
        }
      }
      .padding(.top, 8)
      if stato.items.isEmpty {
        StatoVuoto(
          simbolo: "link", titolo: "Nessun download",
          testo: "Incolla un link qui sopra: lo scarica il server, anche ad app chiusa.",
          tinta: Modulo.file.colore)
      } else {
        VStack(alignment: .leading, spacing: 18) {
          ForEach(stato.items) { voce in riga(voce, server: stato.servers != nil) }
        }
        .glassPanel()
      }
    }

    private func riga(_ voce: VoceScarica, server: Bool) -> some View {
      RigaScarica(
        nome: voce.name, stato: voce.titoloStato, dettagli: voce.dettagli, fase: voce.fase,
        avanzamento: voce.avanzamento, nota: voce.detail
      ) {
        if voce.archive?.job?.state.inCorso == true {
          AzioneRiga(titolo: "Interrompi", distruttiva: true) { esegui(.fermaEstrazione(nome: voce.name)) }
        } else {
          switch voce.group {
          case .active:
            AzioneRiga(titolo: "Interrompi", distruttiva: true) { daFermare = voce }
          case .waiting:
            AzioneRiga(titolo: "Togli") { esegui(.togli(id: voce.id)) }
          case .error:
            AzioneRiga(titolo: "Riprova") { esegui(.riprova(id: voce.id)) }
            AzioneRiga(titolo: "Togli") { esegui(.togli(id: voce.id)) }
          case .done:
            if voce.estraibile { estrai(voce) }
            if server {
              AzioneRiga(titolo: "Invia") { daInviare = DaInviare(percorso: voce.percorso) }
            }
            AzioneRiga(titolo: "Elimina", distruttiva: true) { daEliminare = voce }
          }
        }
      }
    }

    @ViewBuilder
    private func estrai(_ voce: VoceScarica) -> some View {
      if voce.archive?.job?.needsPassword == true {
        AzioneRiga(titolo: "Password") {
          password = ""
          daSbloccare = voce
        }
      } else {
        AzioneRiga(titolo: voce.archive?.job == nil ? "Estrai" : "Riprova") {
          esegui(.estrai(nome: voce.name))
        }
      }
    }

    @ViewBuilder
    private func sceltePerEliminare(_ voce: VoceScarica) -> some View {
      let cartella = voce.archive?.extracted == true
      Button(cartella ? "Elimina solo l'archivio" : "Elimina dal server", role: .destructive) {
        esegui(.elimina(id: voce.id, nome: voce.name, conCartella: false), avviso: "Eliminato")
      }
      if cartella {
        Button("Elimina anche la cartella estratta", role: .destructive) {
          esegui(.elimina(id: voce.id, nome: voce.name, conCartella: true), avviso: "Eliminato")
        }
      }
      if !voce.external {
        Button("Togli solo dall'elenco") { esegui(.togli(id: voce.id)) }
      }
      Button("Annulla", role: .cancel) {}
    }

    // MARK: - Invii

    @ViewBuilder
    private func invii(_ stato: StatoScarica) -> some View {
      Text("Invii FTP")
        .font(.headline)
        .foregroundStyle(Stile.testo)
        .padding(.top, 8)
      VStack(alignment: .leading, spacing: 18) {
        ForEach(stato.transfers) { invio in
          RigaScarica(
            nome: invio.name, stato: invio.titoloStato, dettagli: invio.dettagli, fase: invio.state,
            avanzamento: invio.state == .active ? Double(invio.percent) / 100 : nil,
            nota: invio.state == .active && invio.file != invio.name ? invio.file : nil
          ) {
            if invio.state.inCorso {
              AzioneRiga(titolo: "Interrompi", distruttiva: true) { esegui(.fermaInvio(id: invio.id)) }
            } else {
              if invio.state == .error {
                AzioneRiga(titolo: invio.conflict ? "Sostituisci" : "Riprova", distruttiva: invio.conflict) {
                  esegui(.riprovaInvio(id: invio.id, sostituisci: invio.conflict))
                }
              }
              AzioneRiga(titolo: "Togli") { esegui(.togliInvio(id: invio.id)) }
            }
          }
        }
      }
      .glassPanel()
    }

    // MARK: - Utilità

    private func esegui(_ azione: AzioneScarica, avviso: String? = nil) {
      Task { await modello.esegui(azione, avviso: avviso, sessione: sessione) }
    }

    private func vuoto(_ testo: String) -> Bool {
      testo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func presente<V>(_ valore: Binding<V?>) -> Binding<Bool> {
      Binding(get: { valore.wrappedValue != nil }, set: { if !$0 { valore.wrappedValue = nil } })
    }
  }
#endif
