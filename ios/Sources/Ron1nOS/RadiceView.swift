#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  extension Scheda {
    /// Il modulo della scheda: ne dà la tinta alla barra e alla pagina.
    var modulo: Modulo {
      switch self {
      case .home: .home
      case .casa: .casa
      case .nutrizione: .nutrizione
      case .torrent: .torrent
      case .file: .file
      case .impostazioni: .impostazioni
      }
    }
  }

  /// L'app ha sei pagine: Home, Casa, Nutrizione, Torrent, File e Impostazioni. Le
  /// apre la barra fluttuante di vetro in basso (IOS-044), che prende il
  /// posto di quella di sistema; toccare di nuovo la scheda attiva torna
  /// alla sua prima pagina.
  struct RadiceView: View {
    @StateObject private var sessione = Sessione.condivisa
    @Environment(\.scenePhase) private var fase
    /// Cresce quando si ritocca una scheda: la sua pila riparte da capo.
    @State private var radici: [Scheda: Int] = [:]

    var body: some View {
      TabView(selection: $sessione.scheda) {
        scheda(.home) { HomeView(modello: sessione.modelloHome) }
        scheda(.casa) { CasaView(modello: sessione.modelloHome) }
        scheda(.nutrizione) { NutrizioneView() }
        scheda(.torrent) { TorrentView() }
        scheda(.file) { FileManagerView() }
        scheda(.impostazioni) { ImpostazioniView() }
      }
      .tint(sessione.scheda.modulo.colore)
      .overlay(alignment: .bottom) {
        BarraSchede(scheda: $sessione.scheda) { voce in
          if voce == .file { sessione.apriScarica = false }
          withAnimation(Stile.molla) { radici[voce, default: 0] += 1 }
        }
        .padding(.bottom, 2)
        .ignoresSafeArea(.keyboard)
      }
      .sensoryFeedback(.selection, trigger: sessione.scheda)
      .overlay(alignment: .bottom) {
        if let avviso = sessione.avviso {
          VistaAvviso(avviso: avviso) { sessione.eseguiAvviso() }
            .environment(\.modulo, sessione.scheda.modulo)
            .padding(.bottom, BarraSchede.altezza + 76)
            .transition(
              .move(edge: .bottom).combined(with: .opacity).combined(
                with: .scale(scale: 0.9, anchor: .bottom)))
        }
      }
      .animation(Stile.mollaViva, value: sessione.avviso)
      .sheet(item: $sessione.torrentInArrivo) { partenza in
        AggiungiTorrentView(partenza: partenza)
          .environmentObject(sessione)
          .environment(\.modulo, .torrent)
          .buttonStyle(StilePremuto())
      }
      .buttonStyle(StilePremuto())
      .environmentObject(sessione)
      .environment(\.formati, sessione.formati)
      .preferredColorScheme(.dark)
      .task { await sessione.aggiornaPreferenze() }
      .onChange(of: fase) { _, nuova in
        // A ogni apertura i promemoria dei pasti si rifanno.
        if nuova == .active { Task { await sessione.ricalcolaPromemoria() } }
      }
    }

    private func scheda<Pagina: View>(_ scheda: Scheda, @ViewBuilder pagina: () -> Pagina) -> some View {
      NavigationStack { pagina() }
        .id(radici[scheda, default: 0] + (scheda == .file ? sessione.radiceFile : 0))
        // Lo spazio della barra fluttuante lo lascia ogni pagina, con
        // `paginaScheda()`.
        .environment(\.modulo, scheda.modulo)
        .tint(scheda.modulo.colore)
        .toolbar(.hidden, for: .tabBar)
        .tag(scheda)
    }
  }
#endif
