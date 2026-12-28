#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// La Home (IOS-028): la testata, quello che è in corso se si muove qualcosa,
  /// poi i widget scelti nella loro griglia. `Modifica` li sposta, ne cambia la
  /// misura, li toglie e ne aggiunge; la disposizione resta sul server. Si
  /// aggiorna ogni 5 secondi e con il gesto di tirare giù.
  struct HomeView: View {
    @EnvironmentObject private var sessione: Sessione
    @ObservedObject var modello: ModelloHome
    @State private var modifica = false
    @State private var trascina: Trascinamento?
    @State private var larghezza: CGFloat = 0
    @State private var aggiungi = false
    @State private var chiedeRipristino = false
    @State private var aggiornando = false

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: Stile.traCard) {
          testata
            .comparsa(0)
          if daAccedere {
            invito
              .comparsa(1)
          }
          if !attivita.isEmpty, !modifica {
            CardAttivita(attivita: attivita) { voce in
              if voce.genere == .torrent { sessione.scheda = .torrent } else { sessione.mostraScarica() }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
          }
          griglia
            .comparsa(2)
          piede
        }
        .padding(.horizontal, Stile.margine)
        .padding(.top, 4)
        .padding(.bottom, 24)
        .animation(Stile.molla, value: attivita.map(\.id))
        .animation(Stile.molla, value: modifica)
      }
      .paginaScheda()
      .navigationBarTitleDisplayMode(.inline)
      .sensoryFeedback(.impact(weight: .medium), trigger: modifica)
      .sensoryFeedback(.success, trigger: modello.riusciti)
      .sheet(isPresented: $aggiungi) {
        AggiungiWidgetView(modello: modello)
          .environmentObject(sessione)
          .environment(\.modulo, .home)
          .buttonStyle(StilePremuto())
      }
      .confirmationDialog(
        "Rimettere la Home di partenza?", isPresented: $chiedeRipristino, titleVisibility: .visible
      ) {
        Button("Ripristina", role: .destructive) { Task { await modello.ripristina(sessione) } }
        Button("Annulla", role: .cancel) {}
      }
      .task(id: sessione.versione) {
        await modello.caricaDisposizione(sessione)
        await carica(visibile: true)
      }
      .aggiornaOgni(5) { if !modifica { await carica() } }
      .refreshable { await carica() }
      // Un widget nuovo vuole subito i suoi dati; fuori dalla modifica, anche
      // un cambio fatto dal menu si salva.
      .onChange(of: modello.disposizione) { prima, dopo in
        Task {
          // Spostare non chiede dati: solo un widget in più.
          if !Set(dopo.widget.map(\.id)).isSubset(of: prima.widget.map(\.id)) { await carica() }
          if !modifica { await modello.salva(sessione) }
        }
      }
      .onDisappear { if modifica { fine() } }
    }

    private var griglia: some View {
      GrigliaHome {
        ForEach(modello.disposizione.posti, id: \.widget.id) { posto in
          if let tipo = posto.widget.tipo {
            CasellaWidget(
              widget: posto.widget, tipo: tipo, modifica: modifica,
              sollevato: trascina?.id == posto.widget.id,
              modello: modello, entra: { modifica = true }, trascina: { trascinamento(posto.widget.id, $0) }
            ) {
              VistaWidget(widget: posto.widget, tipo: tipo, modello: modello) { sessione.scheda = .casa }
            }
            .layoutValue(key: GrigliaHome.Cella.self, value: posto)
            .transition(.scale(scale: 0.8).combined(with: .opacity))
          }
        }
      }
      .onGeometryChange(for: CGFloat.self) {
        $0.size.width
      } action: {
        larghezza = $0
      }
      // La copia che segue il dito, sopra a tutti.
      .overlay(alignment: .topLeading) {
        if let t = trascina, let widget = modello.disposizione.widget.first(where: { $0.id == t.id }),
          let tipo = widget.tipo
        {
          VistaWidget(widget: widget, tipo: tipo, modello: modello) {}
            .background(
              Stile.sfondo.opacity(0.85), in: RoundedRectangle(cornerRadius: Stile.raggio, style: .continuous)
            )
            .frame(width: t.partenza.larga, height: t.partenza.alta)
            .scaleEffect(1.05)
            .shadow(color: .black.opacity(0.5), radius: 18, y: 10)
            .offset(x: t.x, y: t.y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
        }
      }
      .zIndex(1)
    }

    /// Il dito sopra la griglia: il widget prende il posto di quello che ha
    /// sotto, e gli altri scorrono.
    private func trascinamento(_ id: String, _ fase: TrascinaWidget.Fase) {
      let geometria = GeometriaHome(larghezza: larghezza, spazio: GrigliaHome.spazio)
      switch fase {
      case .inizia:
        guard let posto = modello.disposizione.posti.first(where: { $0.widget.id == id }) else { return }
        withAnimation(Stile.molla) { trascina = Trascinamento(id: id, partenza: geometria.cornice(posto)) }
      case .muove(let mosso):
        guard var t = trascina, t.id == id else { return }
        t.mosso = mosso
        let sotto = geometria.bersaglio(
          di: id, x: t.x + t.partenza.larga / 2, y: t.y + t.partenza.alta / 2, in: modello.disposizione.posti)
        if let sotto, sotto != t.ultimo {
          UISelectionFeedbackGenerator().selectionChanged()
          modello.modifica { $0.sposta(id, al: sotto) }
        }
        t.ultimo = sotto
        trascina = t
      case .finisce:
        withAnimation(Stile.molla) { trascina = nil }
      }
    }

    /// Torrent, link, estrazioni e invii FTP che si muovono adesso.
    private var attivita: [Attivita] {
      Attivita.inCorso(torrent: modello.download.valore, scarica: modello.scarica)
    }

    // MARK: - Testata e piede

    private var testata: some View {
      HStack(alignment: .bottom, spacing: 8) {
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
            InAggiornamento(attivo: aggiornando)
          }
          Text(modifica ? "Modifica Home" : saluto)
            .font(.largeTitle.weight(.bold))
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .contentTransition(.opacity)
        }
        .accessibilityElement(children: .combine)
        Spacer(minLength: 0)
        if modifica {
          Button {
            aggiungi = true
          } label: {
            Image(systemName: "plus").glassIcona()
          }
          .accessibilityLabel("Aggiungi widget")
        }
        Button {
          if modifica { fine() } else { modifica = true }
        } label: {
          Image(systemName: modifica ? "checkmark" : "square.grid.2x2")
            .contentTransition(.symbolEffect(.replace))
            .glassIcona()
        }
        .accessibilityLabel(modifica ? "Fine" : "Modifica Home")
      }
      .buttonStyle(StilePremuto())
      .animation(Stile.molla, value: aggiornando)
      .padding(.bottom, 4)
    }

    @ViewBuilder
    private var piede: some View {
      if modello.disposizione.widget.isEmpty, !modifica {
        StatoVuoto(
          simbolo: "square.grid.2x2.fill", titolo: "Home vuota",
          testo: "Scegli cosa vedere appena apri l'app.",
          tinta: Stile.brandTesto
        ) {
          Button("Aggiungi widget") { aggiungi = true }
            .pulsantePieno(Stile.brandTesto)
            .buttonStyle(StilePremuto())
        }
      }
      if modifica {
        HStack(spacing: 8) {
          Button("Aggiungi widget") { aggiungi = true }.glassChip()
          Button("Ripristina") { chiedeRipristino = true }.glassChip()
        }
        .buttonStyle(StilePremuto())
        .frame(maxWidth: .infinity)
        NotaWidget(
          "Tieni premuto un widget e trascinalo. Il pulsante in basso a destra cambia forma e contenuto."
        )
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
      }
    }

    private func fine() {
      modifica = false
      trascina = nil
      Task { await modello.salva(sessione) }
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
      for errore in [erroreDi(modello.server), erroreDi(modello.download), erroreDi(modello.giorno)] {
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
      [erroreDi(modello.server), erroreDi(modello.download), erroreDi(modello.giorno)].compactMap { $0 }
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

    private func carica(visibile: Bool = false) async {
      if visibile { aggiornando = true }
      defer { if visibile { aggiornando = false } }
      await modello.carica(sessione)
    }
  }
#endif
