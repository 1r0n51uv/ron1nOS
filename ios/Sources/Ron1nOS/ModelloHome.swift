#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// I dati e la disposizione della Home (IOS-028). Chiede al server solo quello
  /// che serve ai widget presenti; la casa la usa anche la pagina Casa.
  @MainActor
  final class ModelloHome: ObservableObject {
    @Published private(set) var server = Carico<StatoServer>.inCorso
    @Published private(set) var download = Carico<Download>.inCorso
    @Published private(set) var giorno = Carico<GiornoDieta>.inCorso
    @Published private(set) var casa = Carico<StatoCasa>.inCorso
    @Published private(set) var scarica: StatoScarica?
    @Published private(set) var disposizione: DisposizioneHome
    /// Le entità con un comando in corso: il loro widget gira.
    @Published private(set) var inAttesa: Set<String> = []
    /// Il pasto che il server sta confermando: la sua spunta gira.
    @Published private(set) var confermando: String?
    /// Cresce a ogni comando riuscito: dà la vibrazione di conferma.
    @Published private(set) var riusciti = 0
    /// Una modifica non ancora salvata sul server.
    private var daSalvare = false

    private static let chiave = "disposizioneHome"

    init() {
      // L'ultima vista, così la Home si apre già al suo posto anche senza rete.
      let salvata = UserDefaults.standard.data(forKey: ModelloHome.chiave)
      disposizione =
        salvata.flatMap { try? JSONDecoder().decode(DisposizioneHome.self, from: $0) } ?? .predefinita
    }

    // MARK: - Lettura

    func carica(_ sessione: Sessione, tuttaLaCasa: Bool = false) async {
      let client = sessione.client
      let moduli = Set(disposizione.widget.compactMap { $0.tipo?.modulo })
      async let nuovoServer = moduli.contains(.server) ? Carico.da { try await client.statoServer() } : nil
      async let nuovoGiorno = moduli.contains(.nutrizione) ? Carico.da { try await client.dieta() } : nil
      async let nuovaCasa =
        tuttaLaCasa || moduli.contains(.casa) ? Carico.da { try await client.casa() } : nil
      // Torrent e Scarica sempre: servono a In corso e agli avvisi.
      async let nuoviDownload = Carico.da { try await client.download() }
      async let nuovoScarica = try? await client.statoScarica()
      let (s, g, c, d, f) = await (nuovoServer, nuovoGiorno, nuovaCasa, nuoviDownload, nuovoScarica)
      withAnimation(Stile.molla) {
        if let s { aggiorna(&server, s) }
        if let g { aggiorna(&giorno, g) }
        if let c { aggiorna(&casa, c) }
        aggiorna(&download, d)
        if f != scarica { scarica = f }
      }
      if let valore = d.valore { sessione.letti(valore) }
    }

    /// Un intoppo passeggero non svuota un widget che ha già i dati; se manca
    /// l'accesso, invece, bisogna dirlo.
    private func aggiorna<V>(_ vecchio: inout Carico<V>, _ nuovo: Carico<V>) {
      if case .fallito(let errore) = nuovo, vecchio.valore != nil {
        switch errore {
        case .login, .accesso: break
        default: return
        }
      }
      if nuovo != vecchio { vecchio = nuovo }
    }

    func caricaCasa(_ sessione: Sessione) async {
      let client = sessione.client
      let nuova = await Carico.da { try await client.casa() }
      withAnimation(Stile.molla) { aggiorna(&casa, nuova) }
    }

    /// La disposizione salvata sul server, uguale su ogni iPhone.
    func caricaDisposizione(_ sessione: Sessione) async {
      guard !daSalvare, let letta = try? await sessione.client.disposizione(), !daSalvare else { return }
      if letta != disposizione { withAnimation(Stile.molla) { disposizione = letta } }
      ricorda()
    }

    // MARK: - Disposizione

    func modifica(_ cambia: (inout DisposizioneHome) -> Void) {
      var nuova = disposizione
      cambia(&nuova)
      guard nuova != disposizione else { return }
      withAnimation(Stile.mollaViva) { disposizione = nuova }
      daSalvare = true
      ricorda()
    }

    func salva(_ sessione: Sessione) async {
      guard daSalvare else { return }
      let mandata = disposizione
      do throws(APIError) {
        try await sessione.client.salva(mandata)
        // Se intanto è cambiata ancora, si risalva alla prossima.
        if mandata == disposizione { daSalvare = false }
      } catch {
        sessione.mostra(Avviso("Home salvata solo su questo telefono · \(error.titolo)"))
      }
    }

    func ripristina(_ sessione: Sessione) async {
      do throws(APIError) {
        let nuova = try await sessione.client.ripristinaDisposizione()
        withAnimation(Stile.molla) { disposizione = nuova }
        daSalvare = false
        ricorda()
      } catch {
        sessione.mostra(Avviso(error.titolo))
      }
    }

    private func ricorda() {
      if let dati = try? JSONEncoder().encode(disposizione) {
        UserDefaults.standard.set(dati, forKey: ModelloHome.chiave)
      }
    }

    // MARK: - Comandi

    func mangiato(_ piano: String, sessione: Sessione) async {
      confermando = piano
      defer { confermando = nil }
      if await sessione.conferma(piano: piano) {
        sessione.mostra(Avviso("Mangiato"))
        await carica(sessione)
      } else {
        sessione.mostra(.nonSalvato)
      }
    }

    /// Manda un comando alla casa e rilegge finché non si vede l'effetto: un
    /// dispositivo ci mette un momento a rispondere.
    func comanda(_ azione: AzioneCasa, avviso: String? = nil, sessione: Sessione) {
      guard !inAttesa.contains(azione.id) else { return }
      withAnimation(Stile.molla) { _ = inAttesa.insert(azione.id) }
      let prima = casa.valore
      Task {
        defer { withAnimation(Stile.molla) { _ = inAttesa.remove(azione.id) } }
        do throws(APIError) {
          try await sessione.client.esegui(azione)
        } catch {
          sessione.mostra(Avviso(error == .stato(404) ? "Ora non disponibile" : error.titolo))
          return
        }
        riusciti += 1
        if let avviso { sessione.mostra(Avviso(avviso)) }
        guard azione.siVede else { return }
        for _ in 0..<4 {
          await caricaCasa(sessione)
          if casa.valore != prima { break }
          try? await Task.sleep(nanoseconds: 700_000_000)
        }
      }
    }
  }
#endif
