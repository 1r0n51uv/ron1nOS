#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Il foglio dei comandi di un dispositivo: titolo, "Fine" e le sezioni.
  private struct FoglioCasa<Contenuto: View>: View {
    let titolo: String
    @ObservedObject var modello: ModelloHome
    @ViewBuilder var contenuto: () -> Contenuto
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi

    var body: some View {
      NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: Stile.traCard) { contenuto() }
            .padding(Stile.margine)
        }
        .sfondoPagina()
        .navigationTitle(titolo)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { chiudi() } } }
        .sensoryFeedback(.success, trigger: modello.riusciti)
        .aggiornaOgni(4) { await modello.caricaCasa(sessione) }
      }
    }
  }

  private struct SezioneCasa<Contenuto: View>: View {
    let titolo: String
    var nota: String?
    var allarme = false
    @ViewBuilder var contenuto: () -> Contenuto

    var body: some View {
      VStack(alignment: .leading, spacing: 10) {
        VStack(alignment: .leading, spacing: 2) {
          Text(titolo).font(.headline).foregroundStyle(Stile.testo)
          if let nota {
            Text(nota).font(.caption).foregroundStyle(allarme ? Stile.brandTesto : Stile.testoTenue)
          }
        }
        contenuto()
      }
      .glassPanel()
    }
  }

  /// Un comando a capsula con la scritta; gira finché la casa non risponde.
  private struct CapsulaCasa: View {
    let nome: String
    var simbolo: String?
    var pieno = false
    var attesa = false
    let azione: () -> Void

    var body: some View {
      Button(action: azione) {
        HStack(spacing: 8) {
          if attesa {
            ProgressView().controlSize(.small).tint(pieno ? Stile.inchiostro : Stile.testo)
          } else if let simbolo {
            Image(systemName: simbolo)
          }
          Text(nome).lineLimit(1)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(pieno ? Stile.inchiostro : Stile.testo)
        .padding(.horizontal, 16)
        .frame(minHeight: 44)
        .background(pieno ? Modulo.casa.colore : Stile.velo, in: Capsule())
        .overlay(Capsule().strokeBorder(Stile.bordo))
      }
      .buttonStyle(StilePremuto())
      .disabled(attesa)
    }
  }

  /// Un'impostazione: il nome e, a destra, il menu con le sue voci.
  private struct RigaScelta: View {
    let scelta: SceltaCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      HStack {
        Text(scelta.name).font(.subheadline).foregroundStyle(Stile.testoTenue)
        Spacer(minLength: 12)
        Menu {
          Picker(
            scelta.name,
            selection: Binding(
              get: { scelta.value ?? "" },
              set: { modello.comanda(.scegli(scelta.id, $0), sessione: sessione) })
          ) {
            ForEach(scelta.options) { Text($0.name).tag($0.value) }
          }
        } label: {
          HStack(spacing: 6) {
            if modello.inAttesa.contains(scelta.id) { ProgressView().controlSize(.small) }
            Text(scelta.adesso).lineLimit(1)
            Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
          }
          .font(.subheadline.weight(.medium))
          .foregroundStyle(Stile.testo)
          .frame(minHeight: 44)
          .contentShape(Rectangle())
        }
        .disabled(modello.inAttesa.contains(scelta.id))
        .accessibilityLabel(scelta.name)
        .accessibilityValue(scelta.adesso)
      }
    }
  }

  /// Il robot (HOME-003): pulizie per stanza, come pulisce, base e opzioni.
  struct RobotView: View {
    let id: String
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      let dispositivo = modello.casa.valore?.dispositivo(id)
      FoglioCasa(titolo: dispositivo?.name ?? "Robot", modello: modello) {
        if let d = dispositivo, let r = modello.casa.valore?.comandi(id) {
          stato(d, r)
          if !r.routines.isEmpty { pulizie(r) }
          if !r.settings.isEmpty {
            SezioneCasa(titolo: "Come pulisce", nota: "Vale per la prossima pulizia avviata da qui") {
              ForEach(r.settings) { RigaScelta(scelta: $0, modello: modello) }
            }
            .disabled(!d.reachable)
          }
          if !r.base.isEmpty { base(d, r) }
          if r.volume != nil || !r.switches.isEmpty { opzioni(r) }
        } else {
          NotaWidget("Il robot non risponde")
        }
      }
    }

    private func stato(_ d: DispositivoCasa, _ r: RobotCasa) -> some View {
      SezioneCasa(titolo: d.descrizione) {
        HStack(spacing: 10) {
          ComandiRobot(robot: d, modello: modello)
          Spacer(minLength: 0)
          if r.locate {
            CapsulaCasa(nome: "Trova", simbolo: "bell.fill") {
              modello.comanda(
                .robot(d.id, .locate), avviso: "\(d.name) · si fa sentire", sessione: sessione)
            }
            .disabled(!d.reachable)
          }
        }
      }
    }

    private func pulizie(_ r: RobotCasa) -> some View {
      SezioneCasa(titolo: "Pulizie", nota: r.senzaCloud ? "Il cloud del robot non risponde" : nil) {
        ForEach(r.pulizie) { gruppo in
          if let stanza = gruppo.stanza {
            HStack(spacing: 8) {
              Text(stanza).font(.subheadline).foregroundStyle(Stile.testo).lineLimit(1)
              Spacer(minLength: 8)
              ForEach(gruppo.routine) { capsula($0, nome: $0.job ?? $0.name) }
            }
          } else {
            ForEach(gruppo.routine) { capsula($0, nome: $0.name) }
          }
        }
      }
    }

    private func capsula(_ routine: RobotCasa.Routine, nome: String) -> some View {
      CapsulaCasa(nome: nome, attesa: modello.inAttesa.contains(routine.id)) {
        modello.comanda(.premi(routine.id), avviso: "\(routine.name) · avviata", sessione: sessione)
      }
      .disabled(!routine.ready)
      .accessibilityLabel(routine.name)
    }

    private func base(_ d: DispositivoCasa, _ r: RobotCasa) -> some View {
      let lontano = d.state != "docked"
      let avviso = r.alerts.isEmpty ? nil : r.alerts.joined(separator: " · ")
      return SezioneCasa(
        titolo: "Base", nota: avviso ?? (lontano ? "Prima il robot deve tornare alla base" : nil),
        allarme: avviso != nil
      ) {
        ForEach(r.base) { lavoro in
          HStack {
            Text(lavoro.name).font(.subheadline).foregroundStyle(Stile.testo)
            Spacer(minLength: 12)
            CapsulaCasa(
              nome: lavoro.running ? "Ferma" : "Avvia", pieno: lavoro.running,
              attesa: modello.inAttesa.contains(lavoro.id)
            ) {
              modello.comanda(.accendi(lavoro.id, !lavoro.running), sessione: sessione)
            }
            .disabled(!lavoro.ready)
            .accessibilityLabel("\(lavoro.running ? "Ferma" : "Avvia"): \(lavoro.name)")
          }
        }
      }
    }

    private func opzioni(_ r: RobotCasa) -> some View {
      SezioneCasa(titolo: "Opzioni") {
        if let volume = r.volume {
          HStack(spacing: 12) {
            Text("Volume").font(.subheadline).foregroundStyle(Stile.testo)
            Spacer(minLength: 0)
            TondoCasa(simbolo: "speaker.wave.1.fill", nome: "Abbassa la voce del robot") {
              modello.comanda(.voceRobot(r.id, volume.value - 10), sessione: sessione)
            }
            Text("\(volume.value)%")
              .font(.system(.subheadline, design: .monospaced).weight(.semibold))
              .foregroundStyle(Stile.testo)
              .contentTransition(.numericText())
            TondoCasa(simbolo: "speaker.wave.3.fill", nome: "Alza la voce del robot") {
              modello.comanda(.voceRobot(r.id, volume.value + 10), sessione: sessione)
            }
          }
        }
        ForEach(r.switches) { i in
          Toggle(
            isOn: Binding(
              get: { i.on == true },
              set: { modello.comanda(.accendi(i.id, $0), sessione: sessione) })
          ) {
            Text(i.name).font(.subheadline).foregroundStyle(Stile.testo)
          }
          .tint(Modulo.casa.colore)
          .disabled(i.on == nil || modello.inAttesa.contains(i.id))
          .frame(minHeight: 44)
        }
      }
    }
  }

  /// La PlayStation nella pagina Casa, con il foglio dei suoi comandi.
  struct CardConsole: View {
    let console: ConsoleCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @State private var aperta = false

    var body: some View {
      VStack(alignment: .leading, spacing: 10) {
        IntestazioneCard(
          titolo: console.name, simbolo: "gamecontroller.fill", tinta: Modulo.casa.colore
        ) {
          if console.haComandi { Apri(titolo: "Comandi") { aperta = true } }
        }
        DatiConsole(console: console, conTrofei: true)
        if let sveglia = console.wake {
          CapsulaCasa(nome: "Accendi", simbolo: "power", attesa: modello.inAttesa.contains(sveglia)) {
            modello.comanda(
              .premi(sveglia), avviso: "\(console.name) · si accende tra poco", sessione: sessione)
          }
        }
      }
      .glassPanel()
      .sheet(isPresented: $aperta) {
        ConsoleView(modello: modello).environmentObject(sessione).environment(\.modulo, .casa)
      }
    }
  }

  /// Misure, giochi da avviare, luce, riposo e spegnimento (HOME-004).
  struct ConsoleView: View {
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    /// Il comando che aspetta la conferma.
    @State private var daConfermare: Comando?

    private struct Comando: Identifiable {
      let id: String
      let nome: String
      let domanda: String
    }

    var body: some View {
      let console = modello.casa.valore?.console
      FoglioCasa(titolo: console?.name ?? "PlayStation", modello: modello) {
        if let c = console, c.haComandi {
          contenuto(c)
        } else {
          NotaWidget(console?.descrizione ?? "La console non risponde")
        }
      }
      .confirmationDialog(
        daConfermare?.domanda ?? "",
        isPresented: Binding(get: { daConfermare != nil }, set: { if !$0 { daConfermare = nil } }),
        titleVisibility: .visible, presenting: daConfermare
      ) { comando in
        Button(comando.nome, role: .destructive) {
          modello.comanda(.premi(comando.id), avviso: "PlayStation · \(comando.nome)", sessione: sessione)
        }
        Button("Annulla", role: .cancel) {}
      }
    }

    @ViewBuilder
    private func contenuto(_ c: ConsoleCasa) -> some View {
      SezioneCasa(titolo: c.game ?? c.descrizione, nota: c.game != nil ? c.descrizione(Date()) : nil) {
        ForEach(c.stats?.righe ?? []) { RigaValore(nome: $0.nome, valore: $0.valore) }
        if let t = c.trophy { NotaWidget("Ultimo trofeo · \(t.name) · \(t.grade)") }
      }
      if let giochi = c.games {
        SezioneCasa(
          titolo: "Avvia un gioco", nota: giochi.ready ? nil : "Prima chiudi dalla console quello in corso"
        ) {
          ForEach(giochi.options) { g in
            HStack {
              Text(g.name).font(.subheadline).foregroundStyle(Stile.testo).lineLimit(2)
              Spacer(minLength: 12)
              TondoCasa(simbolo: "play.fill", nome: "Avvia \(g.name)") {
                modello.comanda(
                  .gioco(giochi.id, g.value), avviso: "\(g.name) · si apre sulla PlayStation",
                  sessione: sessione)
              }
              .disabled(!giochi.ready || modello.inAttesa.contains(giochi.id))
            }
          }
        }
      }
      if let luce = c.light {
        SezioneCasa(titolo: "Luce") { RigaScelta(scelta: luce, modello: modello) }
      }
      if c.rest != nil || c.off != nil {
        HStack(spacing: 10) {
          if let riposo = c.rest {
            CapsulaCasa(nome: "Riposo", simbolo: "moon.fill", attesa: modello.inAttesa.contains(riposo)) {
              daConfermare = Comando(id: riposo, nome: "Riposo", domanda: "Mettere a riposo la PlayStation?")
            }
          }
          if let spegni = c.off {
            CapsulaCasa(nome: "Spegni", simbolo: "power", attesa: modello.inAttesa.contains(spegni)) {
              daConfermare = Comando(id: spegni, nome: "Spegni", domanda: "Spegnere la PlayStation?")
            }
          }
        }
      }
    }
  }

  /// Il PC nella pagina Casa: gli ultimi giochi, accendi e spegni.
  struct CardPc: View {
    let pc: PcCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @State private var chiede = false

    var body: some View {
      VStack(alignment: .leading, spacing: 10) {
        IntestazioneCard(titolo: "PC", simbolo: "desktopcomputer", tinta: Modulo.casa.colore) {
          Text(pc.descrizione).font(.caption).foregroundStyle(Stile.testoTenue)
        }
        ForEach(Array(pc.games.prefix(3).enumerated()), id: \.offset) { _, g in
          RigaValore(nome: g.title, valore: Formato.ore(minuti: g.minutes) ?? "·")
        }
        if let sveglia = pc.wake {
          CapsulaCasa(nome: "Accendi", simbolo: "power", attesa: modello.inAttesa.contains(sveglia)) {
            modello.comanda(.premi(sveglia), avviso: "PC · si accende tra poco", sessione: sessione)
          }
        }
        if let spegni = pc.off {
          CapsulaCasa(nome: "Spegni", simbolo: "power", attesa: modello.inAttesa.contains(spegni)) {
            chiede = true
          }
          .confirmationDialog("Spegnere il PC?", isPresented: $chiede, titleVisibility: .visible) {
            Button("Spegni", role: .destructive) {
              modello.comanda(.premi(spegni), avviso: "PC · si spegne tra poco", sessione: sessione)
            }
            Button("Annulla", role: .cancel) {}
          }
        }
      }
      .glassPanel()
    }
  }

  /// La barra di un video, con il tempo passato e la durata.
  struct TempoLettore: View {
    let tempo: TempoCasa
    let scorre: Bool

    var body: some View {
      TimelineView(.periodic(from: .now, by: 1)) { ora in
        let adesso = tempo.secondi(ora.date, scorre: scorre)
        VStack(spacing: 4) {
          Barra(valore: Double(adesso) / Double(max(1, tempo.duration)), tinta: Modulo.casa.colore)
          HStack {
            Text(TempoCasa.orologio(adesso))
            Spacer()
            Text(TempoCasa.orologio(tempo.duration))
          }
          .font(.system(.caption2, design: .monospaced))
          .foregroundStyle(Stile.testoTenue)
        }
      }
    }
  }
#endif
