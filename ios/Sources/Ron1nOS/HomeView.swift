#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// La Home (IOS-043): la testata, il pasto di adesso con la spunta, poi
  /// Server e Download affiancati, quello che è in corso se si muove qualcosa e
  /// in fondo gli accessi rapidi ai siti del server.
  /// Si aggiorna ogni 5 secondi e con il gesto di tirare giù.
  struct HomeView: View {
    @EnvironmentObject private var sessione: Sessione
    @State private var server = Carico<StatoServer>.inCorso
    @State private var download = Carico<Download>.inCorso
    @State private var scarica: StatoScarica?
    @State private var giornoNutrizione = Carico<GiornoDieta>.inCorso
    @State private var aggiornando = false
    /// Il pasto che il server sta confermando: la sua spunta gira.
    @State private var confermando: String?

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: Stile.traCard) {
          testata
            .comparsa(0)
          if daAccedere {
            invito
              .comparsa(1)
          } else {
            CardPasto(
              carico: giornoNutrizione, slot: slotCorrente, confermando: confermando,
              conferma: { id in Task { await mangiato(id) } },
              apri: { sessione.scheda = .nutrizione }
            )
            .comparsa(1)
            HStack(alignment: .top, spacing: Stile.traCard) {
              CardServer(carico: server)
              Button {
                sessione.scheda = .torrent
              } label: {
                CardTorrent(carico: download)
              }
              .buttonStyle(StilePremuto())
            }
            .fixedSize(horizontal: false, vertical: true)
            .comparsa(2)
            if !attivita.isEmpty {
              CardAttivita(attivita: attivita) { voce in
                if voce.genere == .torrent { sessione.scheda = .torrent } else { sessione.mostraScarica() }
              }
              .transition(.opacity.combined(with: .move(edge: .top)))
              .comparsa(3)
            }
          }
          // Anche senza accesso: gli indirizzi servono sempre.
          CardCollegamenti()
            .comparsa(4)
        }
        .padding(.horizontal, Stile.margine)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .animation(Stile.molla, value: attivita.map(\.id))
      }
      .paginaScheda()
      .navigationBarTitleDisplayMode(.inline)
      .task(id: sessione.versione) { await carica(visibile: true) }
      .aggiornaOgni(5) { await carica() }
      .refreshable { await carica() }
    }

    /// Torrent, link, estrazioni e invii FTP che si muovono adesso.
    private var attivita: [Attivita] { Attivita.inCorso(torrent: download.valore, scarica: scarica) }

    private var testata: some View {
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 8) {
          Text(
            Date.now.formatted(
              .dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "it_IT"))
            )
            .uppercased()
          )
          .font(.system(.caption, design: .monospaced).weight(.medium))
          .tracking(1.2)
          .foregroundStyle(Stile.brandTesto)
          Spacer(minLength: 0)
          InAggiornamento(attivo: aggiornando)
        }
        .animation(Stile.molla, value: aggiornando)
        Text(saluto)
          .font(.largeTitle.weight(.bold))
          .foregroundStyle(Stile.testo)
      }
      .padding(.bottom, 4)
      .accessibilityElement(children: .combine)
    }

    private var saluto: String {
      switch Calendar.current.component(.hour, from: Date.now) {
      case 5..<12: "Buongiorno"
      case 12..<18: "Buon pomeriggio"
      default: "Buonasera"
      }
    }

    /// Senza sessione le rotte rispondono 401, senza la chiave giusta le ferma
    /// Cloudflare: in tutti e due i casi la Home manda all'accesso.
    private var daAccedere: Bool {
      for errore in [erroreDi(server), erroreDi(download), erroreDi(giornoNutrizione)] {
        if let errore, case .login = errore { return true }
        if let errore, case .accesso = errore { return true }
      }
      return false
    }

    private func erroreDi<V>(_ carico: Carico<V>) -> APIError? {
      if case .fallito(let errore) = carico { return errore }
      return nil
    }

    /// La chiave di Cloudflare viene prima del codice: senza, il codice non
    /// arriva nemmeno al server.
    private var erroreAccess: APIError? {
      [erroreDi(server), erroreDi(download), erroreDi(giornoNutrizione)].compactMap { $0 }
        .first { if case .accesso = $0 { true } else { false } }
    }

    private var invito: some View {
      StatoVuoto(
        simbolo: "key.fill", titolo: erroreAccess?.titolo ?? "Manca l'accesso",
        testo: erroreAccess?.suggerimento
          ?? "Entra con il codice di ron1nOS: serve una volta, poi lo ricorda Face ID.",
        tinta: Stile.brandTesto
      ) {
        Button("Vai all'accesso") { sessione.scheda = .impostazioni }
          .pulsantePieno(Stile.brandTesto)
          .buttonStyle(StilePremuto())
      }
    }

    /// Lo slot che corrisponde all'ora, secondo gli orari dei pasti.
    private var slotCorrente: String {
      sessione.promemoria.slotCorrente(
        minuti: Promemoria.minutiDi(Date(), fuso: sessione.formati.fuso))
    }

    private func mangiato(_ piano: String) async {
      confermando = piano
      defer { confermando = nil }
      if await sessione.conferma(piano: piano) {
        sessione.mostra(Avviso("Mangiato"))
        await carica()
      } else {
        sessione.mostra(.nonSalvato)
      }
    }

    /// Legge le tre card insieme. Con `visibile` (all'apertura e quando
    /// cambia l'accesso) la pillola Aggiorno dice che sta caricando; il
    /// giro dei 5 secondi resta silenzioso. I dati nuovi entrano con una
    /// molla, i numeri scorrono.
    private func carica(visibile: Bool = false) async {
      if visibile { aggiornando = true }
      defer { if visibile { aggiornando = false } }
      let client = sessione.autenticazione.client()
      async let nuovoServer = Carico.da { try await client.statoServer() }
      async let nuoviDownload = Carico.da { try await client.download() }
      async let nuovoGiorno = Carico.da { try await client.dieta() }
      // Senza lo stack pyload la Home resta com'è: niente errore, niente card.
      async let nuovoScarica = try? await client.statoScarica()
      let (letti, scaricati, giorno) = await (nuovoServer, nuoviDownload, nuovoGiorno)
      let statoScarica = await nuovoScarica
      withAnimation(Stile.molla) {
        server = letti
        download = scaricati
        scarica = statoScarica
        giornoNutrizione = giorno
      }
      if let valore = scaricati.valore { sessione.letti(valore) }
    }
  }
#endif
