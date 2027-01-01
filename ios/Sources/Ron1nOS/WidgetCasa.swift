#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  extension Color {
    init(_ tinta: TintaLuce) { self.init(tinta.colore) }
  }

  /// I widget della casa (IOS-029), come sul tablet all'ingresso.
  struct WidgetCasa: View {
    let widget: WidgetHome
    let tipo: TipoWidget
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    let apri: () -> Void

    var body: some View {
      switch tipo.id {
      case "home.device": dispositivo
      case "home.active": adesso
      case "home.scenes": scene
      case "home.rooms": stanze
      case "home.robot": robot
      case "home.weather": meteo
      case "home.energy": consumi
      case "home.player": lettore
      case "home.console": console
      default: automazioni
      }
    }

    private func guscio<C: View>(
      _ titolo: String? = nil, simbolo: String? = nil, acceso: Bool = false, azione: (() -> Void)? = nil,
      @ViewBuilder _ contenuto: @escaping (StatoCasa) -> C
    ) -> some View {
      GuscioWidget(
        titolo: titolo ?? tipo.nome, simbolo: simbolo ?? tipo.simbolo, modulo: .casa, acceso: acceso,
        azione: azione ?? apri
      ) {
        ContenutoCarico(carico: modello.casa, spento: "Il modulo Casa è spento", contenuto: contenuto)
      }
    }

    @ViewBuilder
    private var dispositivo: some View {
      if let d = modello.casa.valore?.dispositivo(widget.dispositivo) {
        TesseraDispositivo(dispositivo: d, modello: modello)
      } else {
        guscio { _ in NotaWidget("Questo dispositivo non c'è più in Home Assistant", righe: 4) }
      }
    }

    private var adesso: some View {
      guscio(acceso: modello.casa.valore?.adesso.contains(where: \.on) == true) { casa in
        VStack(alignment: .leading, spacing: 8) {
          Text(casa.riassunto)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Stile.testo)
            .lineLimit(2)
          let quanti = widget.misura == .grande ? 7 : widget.misura == .medio ? 2 : 1
          ForEach(casa.adesso.prefix(quanti)) { d in
            HStack(spacing: 8) {
              Circle().fill(d.problema ? Stile.brand : Modulo.casa.colore).frame(width: 7, height: 7)
              Text(d.name).font(.footnote).foregroundStyle(Stile.testo).lineLimit(1)
              if widget.misura != .piccolo {
                Spacer(minLength: 4)
                NotaWidget(d.descrizione, righe: 1)
              }
            }
          }
          if casa.adesso.count > quanti { NotaWidget("+\(casa.adesso.count - quanti)", righe: 1) }
        }
      }
    }

    private var scene: some View {
      guscio { casa in
        let quante = widget.misura == .piccolo ? 2 : 4
        if casa.scenes.isEmpty {
          NotaWidget("Creale in Home Assistant e compaiono qui", righe: 3)
        } else if widget.misura == .piccolo {
          VStack(spacing: 6) {
            ForEach(casa.scenes.prefix(quante)) { s in
              Button {
                attiva(s)
              } label: {
                HStack(spacing: 8) {
                  icona(s, lato: 30)
                  Text(s.name).font(.footnote.weight(.medium)).foregroundStyle(Stile.testo).lineLimit(1)
                  Spacer(minLength: 0)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
              }
              .buttonStyle(StilePremuto())
            }
          }
        } else {
          HStack(spacing: 4) {
            ForEach(casa.scenes.prefix(quante)) { s in
              Button {
                attiva(s)
              } label: {
                VStack(spacing: 6) {
                  icona(s, lato: 48)
                  Text(s.name).font(.caption.weight(.medium)).foregroundStyle(Stile.testo).lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
              }
              .buttonStyle(StilePremuto())
            }
          }
        }
      }
    }

    private func icona(_ s: ScenaCasa, lato: CGFloat) -> some View {
      ZStack {
        Circle().fill(Modulo.casa.colore.opacity(0.18))
        if modello.inAttesa.contains(s.id) {
          ProgressView().tint(Modulo.casa.colore)
        } else {
          Image(systemName: s.simbolo).font(.system(size: lato * 0.42, weight: .semibold))
            .foregroundStyle(Modulo.casa.colore)
        }
      }
      .frame(width: lato, height: lato)
    }

    private func attiva(_ s: ScenaCasa) {
      modello.comanda(.scena(s.id), avviso: "Scena \(s.name)", sessione: sessione)
    }

    private var stanze: some View {
      guscio { casa in
        let quante = widget.misura == .grande ? 6 : 2
        VStack(alignment: .leading, spacing: widget.misura == .grande ? 12 : 8) {
          ForEach(casa.stanze.prefix(quante)) { RigaStanza(stanza: $0, lato: 34) }
          if casa.stanze.isEmpty {
            NotaWidget("Assegna i dispositivi alle stanze in Home Assistant", righe: 3)
          }
        }
      }
    }

    private var robot: some View {
      let r = modello.casa.valore?.robot
      return guscio(r?.name, acceso: r?.on == true) { casa in
        if let r = casa.robot {
          VStack(alignment: .leading, spacing: 8) {
            NotaWidget(r.descrizione)
            Spacer(minLength: 0)
            ComandiRobot(robot: r, modello: modello, esteso: widget.misura == .medio)
          }
        } else {
          NotaWidget("Nessun robot in Home Assistant", righe: 3)
        }
      }
    }

    private var meteo: some View {
      guscio(modello.casa.valore?.weather?.descrizione, simbolo: modello.casa.valore?.weather?.simbolo) {
        casa in
        if let m = casa.weather {
          HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
              NumeroGrande(testo: m.temperature.map { "\($0)°" } ?? "·", misura: 40)
              if let estremi = m.estremi { NotaWidget(estremi, righe: 1) }
            }
            if widget.misura == .medio { OreMeteo(ore: Array(m.hours.prefix(5))) }
          }
        } else {
          NotaWidget("Meteo non disponibile")
        }
      }
    }

    private var consumi: some View {
      guscio { casa in
        if let c = casa.energy {
          VStack(alignment: .leading, spacing: 8) {
            NumeroGrande(testo: c.testo, misura: widget.misura == .medio ? 28 : 22)
            NotaWidget("Oggi", righe: 1)
            BarreConsumi(consumi: c)
          }
        } else {
          NotaWidget("Nessuna presa misura i consumi", righe: 3)
        }
      }
    }

    private var lettore: some View {
      guscio(modello.casa.valore?.players.first?.name) { casa in
        if let l = casa.players.first {
          VStack(alignment: .leading, spacing: 4) {
            Text(l.title).font(.headline).foregroundStyle(Stile.testo).lineLimit(1)
            if let sotto = l.subtitle { NotaWidget(sotto, righe: 1) }
            Spacer(minLength: 0)
            ComandiLettore(lettore: l, modello: modello)
          }
        } else {
          NotaWidget("Niente in riproduzione")
        }
      }
    }

    private var console: some View {
      guscio(acceso: modello.casa.valore?.console?.game != nil) { casa in
        if let c = casa.console {
          DatiConsole(console: c, conTrofei: widget.misura == .medio)
        } else {
          NotaWidget("Nessuna PlayStation in Home Assistant", righe: 3)
        }
      }
    }

    private var automazioni: some View {
      guscio { casa in
        let quante = widget.misura == .grande ? 6 : 2
        VStack(spacing: 6) {
          ForEach(casa.automations.prefix(quante)) { RigaAutomazione(automazione: $0, modello: modello) }
          if casa.automations.isEmpty {
            NotaWidget("Creale in Home Assistant e compaiono qui", righe: 3)
              .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
    }
  }

  /// Un dispositivo in un quadrato: un tocco lo accende o lo spegne. Le luci
  /// che si regolano hanno il pulsante per luminosità e colore.
  struct TesseraDispositivo: View {
    let dispositivo: DispositivoCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @State private var chiede = false
    @State private var regola = false

    var body: some View {
      let d = dispositivo
      let tinta = d.light?.tint.map { Color($0) } ?? Modulo.casa.colore
      Button {
        tocca()
      } label: {
        VStack(alignment: .leading, spacing: 0) {
          ZStack {
            Circle().fill(d.on ? tinta : Stile.velo)
            if modello.inAttesa.contains(d.id) {
              ProgressView().tint(d.on ? Stile.inchiostro : Stile.testo)
            } else {
              Image(systemName: d.simbolo)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(d.on ? Stile.inchiostro : d.problema ? Stile.brandTesto : Stile.testo)
                .contentTransition(.symbolEffect(.replace))
            }
          }
          .frame(width: 42, height: 42)
          Spacer(minLength: 6)
          Text(d.name)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Stile.testo)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
          Text(d.descrizione)
            .font(.caption)
            .foregroundStyle(d.problema ? Stile.brandTesto : Stile.testoTenue)
            .lineLimit(1)
            .contentTransition(.numericText())
          if let room = d.room { NotaWidget(room, righe: 1) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .glassPanel(tinta: d.on ? tinta : nil, spazio: 14)
        .contentShape(RoundedRectangle(cornerRadius: Stile.raggio, style: .continuous))
      }
      .buttonStyle(StilePremuto())
      .disabled(!d.comandabile)
      .overlay(alignment: .topTrailing) {
        if d.reachable, d.light != nil || modello.casa.valore?.comandi(d.id) != nil {
          Button {
            regola = true
          } label: {
            Image(systemName: "slider.horizontal.3")
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Stile.testo)
              .frame(width: 48, height: 48)
              .contentShape(Rectangle())
          }
          .buttonStyle(StilePremuto())
          .padding(6)
          .accessibilityLabel("Regola \(d.name)")
        }
      }
      .accessibilityHint(d.on ? "Spegne" : "Accende")
      .confirmationDialog("Spegnere \(d.name)?", isPresented: $chiede, titleVisibility: .visible) {
        Button("Spegni", role: .destructive) { manda(false) }
        Button("Annulla", role: .cancel) {}
      }
      .sheet(isPresented: $regola) {
        Group {
          if d.kind == .robot {
            RobotView(id: d.id, modello: modello).presentationDetents([.large])
          } else {
            RegolaLuceView(id: d.id, modello: modello).presentationDetents([.height(340)])
          }
        }
        .environmentObject(sessione)
        .environment(\.modulo, .casa)
      }
    }

    private func tocca() {
      if dispositivo.kind == .robot {
        modello.comanda(.robot(dispositivo.id, dispositivo.on ? .dock : .start), sessione: sessione)
      } else if dispositivo.on, dispositivo.confirm {
        chiede = true
      } else {
        manda(!dispositivo.on)
      }
    }

    private func manda(_ acceso: Bool) {
      let sveglia = acceso && dispositivo.asleep
      modello.comanda(
        .accendi(dispositivo.id, acceso), avviso: sveglia ? "\(dispositivo.name) · si accende" : nil,
        sessione: sessione)
    }
  }

  /// Luminosità e colore di una luce.
  struct RegolaLuceView: View {
    let id: String
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    /// Il valore sotto il dito; nil quando comanda la luce.
    @State private var dito: Double?

    var body: some View {
      NavigationStack {
        Group {
          if let luce = modello.casa.valore?.dispositivo(id) {
            VStack(alignment: .leading, spacing: 20) {
              VStack(alignment: .leading, spacing: 8) {
                HStack {
                  Text("Luminosità").foregroundStyle(Stile.testoTenue)
                  Spacer()
                  Text("\(Int(dito ?? Double(luce.percent ?? 0)))%")
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .contentTransition(.numericText())
                }
                .font(.subheadline)
                Slider(
                  value: Binding(get: { dito ?? Double(luce.percent ?? 1) }, set: { dito = $0 }), in: 1...100,
                  step: 1
                ) { muove in
                  if !muove, let valore = dito {
                    modello.comanda(.luminosita(id, Int(valore)), sessione: sessione)
                  }
                }
                .tint(luce.light?.tint.map { Color($0) } ?? Modulo.casa.colore)
              }
              if let tinte = luce.light?.tints, !tinte.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 52), spacing: 10)], spacing: 10) {
                  ForEach(tinte, id: \.self) { t in
                    Button {
                      modello.comanda(.tinta(id, t), sessione: sessione)
                    } label: {
                      Circle()
                        .fill(Color(t))
                        .frame(width: 44, height: 44)
                        .padding(3)
                        .overlay(
                          Circle().strokeBorder(luce.light?.tint == t ? Stile.testo : .clear, lineWidth: 2.5))
                    }
                    .buttonStyle(StilePremuto())
                    .accessibilityLabel(t.nome)
                    .accessibilityAddTraits(luce.light?.tint == t ? .isSelected : [])
                  }
                }
              }
              Spacer(minLength: 0)
            }
            .foregroundStyle(Stile.testo)
            .padding(Stile.margine)
            .navigationTitle(luce.name)
            .onChange(of: luce.percent) { _, _ in dito = nil }
            .sensoryFeedback(.selection, trigger: Int((dito ?? 0) / 10))
          } else {
            NotaWidget("La luce non risponde").padding(Stile.margine)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .sfondoPagina()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { chiudi() } } }
        .sensoryFeedback(.success, trigger: modello.riusciti)
      }
    }
  }

  // MARK: - Pezzi, anche per la pagina Casa

  struct RigaStanza: View {
    let stanza: StatoCasa.Stanza
    var lato: CGFloat = 40

    var body: some View {
      HStack(spacing: 10) {
        Image(systemName: stanza.simbolo)
          .font(.system(size: lato * 0.42, weight: .semibold))
          .foregroundStyle(stanza.accesa ? Stile.inchiostro : Stile.testo)
          .frame(width: lato, height: lato)
          .background(stanza.accesa ? Modulo.casa.colore : Stile.velo, in: Circle())
        VStack(alignment: .leading, spacing: 1) {
          Text(stanza.nome).font(.subheadline.weight(.medium)).foregroundStyle(Stile.testo).lineLimit(1)
          Text(stanza.testo)
            .font(.caption)
            .foregroundStyle(stanza.problema ? Stile.brandTesto : Stile.testoTenue)
            .lineLimit(1)
        }
        Spacer(minLength: 0)
      }
      .accessibilityElement(children: .combine)
    }
  }

  /// Un comando tondo, con il giro finché la casa non risponde.
  struct TondoCasa: View {
    let simbolo: String
    let nome: String
    var pieno = false
    var attesa = false
    let azione: () -> Void

    var body: some View {
      Button(action: azione) {
        ZStack {
          Circle().fill(pieno ? Modulo.casa.colore : Stile.velo)
          if attesa {
            ProgressView().tint(pieno ? Stile.inchiostro : Stile.testo)
          } else {
            Image(systemName: simbolo)
              .font(.body.weight(.semibold))
              .foregroundStyle(pieno ? Stile.inchiostro : Stile.testo)
          }
        }
        .frame(width: 44, height: 44)
      }
      .buttonStyle(StilePremuto())
      .disabled(attesa)
      .accessibilityLabel(nome)
    }
  }

  struct ComandiRobot: View {
    let robot: DispositivoCasa
    @ObservedObject var modello: ModelloHome
    var esteso = false
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      HStack(spacing: 10) {
        TondoCasa(
          simbolo: robot.on ? "pause.fill" : "play.fill", nome: robot.on ? "Metti in pausa" : "Pulisci",
          pieno: true, attesa: modello.inAttesa.contains(robot.id)
        ) {
          modello.comanda(.robot(robot.id, robot.on ? .pause : .start), sessione: sessione)
        }
        if robot.state != "docked", robot.state != "returning" {
          TondoCasa(simbolo: "house.fill", nome: "Torna alla base") {
            modello.comanda(.robot(robot.id, .dock), sessione: sessione)
          }
        }
        if esteso { NotaWidget(robot.on ? "In pausa" : "Pulisci tutto", righe: 1) }
      }
      .disabled(!robot.reachable)
    }
  }

  struct ComandiLettore: View {
    let lettore: LettoreCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      let l = lettore
      VStack(alignment: .leading, spacing: 10) {
        if let t = l.position { TempoLettore(tempo: t, scorre: l.playing) }
        HStack(spacing: 10) {
          if l.remote != nil {
            tondo("gobackward.10", "Indietro") { .lettore(l.id, .rewind) }
          } else if l.can.previous {
            tondo("backward.fill", "Precedente") { .lettore(l.id, .previous) }
          }
          if l.can.pause {
            TondoCasa(
              simbolo: l.playing ? "pause.fill" : "play.fill", nome: l.playing ? "Pausa" : "Riprendi",
              pieno: true, attesa: modello.inAttesa.contains(l.id)
            ) {
              modello.comanda(.lettore(l.id, l.playing ? .pause : .play), sessione: sessione)
            }
          }
          if l.remote != nil {
            tondo("goforward.10", "Avanti") { .lettore(l.id, .forward) }
          } else if l.can.next {
            tondo("forward.fill", "Successivo") { .lettore(l.id, .next) }
          }
          Spacer(minLength: 0)
          if l.remote != nil {
            tondo("speaker.wave.1.fill", "Abbassa il volume") { .lettore(l.id, .abbassa) }
            tondo("speaker.wave.3.fill", "Alza il volume") { .lettore(l.id, .alza) }
          } else if l.can.volume, let volume = l.volume {
            tondo("speaker.wave.1.fill", "Abbassa il volume") { .volume(l.id, volume - 5) }
            tondo("speaker.wave.3.fill", "Alza il volume") { .volume(l.id, volume + 5) }
          }
        }
      }
    }

    private func tondo(_ simbolo: String, _ nome: String, _ azione: @escaping () -> AzioneCasa) -> some View {
      TondoCasa(simbolo: simbolo, nome: nome) { modello.comanda(azione(), sessione: sessione) }
    }
  }

  struct OreMeteo: View {
    let ore: [MeteoCasa.Ora]

    var body: some View {
      HStack(spacing: 0) {
        ForEach(ore, id: \.at) { ora in
          VStack(spacing: 6) {
            Text(ora.data.map { "\(Calendar.current.component(.hour, from: $0))" } ?? "·")
              .foregroundStyle(Stile.testoTenue)
            Image(systemName: ora.simbolo).symbolRenderingMode(.multicolor).frame(height: 18)
            Text("\(ora.temperature)°").foregroundStyle(Stile.testo)
          }
          .font(.system(.caption, design: .monospaced))
          .frame(maxWidth: .infinity)
        }
      }
    }
  }

  struct BarreConsumi: View {
    let consumi: ConsumiCasa

    var body: some View {
      GeometryReader { spazio in
        HStack(alignment: .bottom, spacing: 3) {
          ForEach(Array(consumi.barre.enumerated()), id: \.offset) { indice, valore in
            Capsule()
              .fill(Modulo.casa.colore.opacity(indice == consumi.barre.count - 1 ? 1 : 0.4))
              .frame(maxWidth: .infinity)
              .frame(height: max(4, spazio.size.height * valore))
          }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
      }
      .accessibilityLabel("Energia delle ultime \(consumi.hours.count) ore")
    }
  }

  struct DatiConsole: View {
    let console: ConsoleCasa
    var conTrofei = false

    var body: some View {
      VStack(alignment: .leading, spacing: 6) {
        Text(console.game ?? console.descrizione)
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(Stile.testo)
          .lineLimit(conTrofei ? 1 : 2)
        if console.game != nil { NotaWidget(console.descrizione, righe: 1) }
        Spacer(minLength: 0)
        if let livello = console.level {
          NotaWidget("Livello \(livello)", righe: 1)
          if let progresso = console.progress {
            Barra(valore: Double(progresso) / 100, tinta: Modulo.casa.colore)
          }
        }
        if conTrofei, let t = console.trophies {
          HStack {
            ForEach(
              [("Platino", t.platinum), ("Oro", t.gold), ("Argento", t.silver), ("Bronzo", t.bronze)], id: \.0
            ) {
              nome, quanti in
              VStack(spacing: 0) {
                Text("\(quanti)").font(.system(.subheadline, design: .monospaced).weight(.semibold))
                  .foregroundStyle(Stile.testo)
                Text(nome).font(.caption2).foregroundStyle(Stile.testoTenue)
              }
              .frame(maxWidth: .infinity)
              .accessibilityElement(children: .combine)
            }
          }
        }
      }
    }
  }

  struct RigaAutomazione: View {
    let automazione: AutomazioneCasa
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione

    var body: some View {
      let a = automazione
      Toggle(
        isOn: Binding(
          get: { a.active },
          set: { modello.comanda(.automazione(a.id, attiva: $0), sessione: sessione) })
      ) {
        VStack(alignment: .leading, spacing: 1) {
          Text(a.name).font(.subheadline).foregroundStyle(Stile.testo).lineLimit(1)
          NotaWidget(sotto, righe: 1)
        }
      }
      .tint(Modulo.casa.colore)
      .disabled(!a.reachable || modello.inAttesa.contains(a.id))
      .sensoryFeedback(.selection, trigger: a.active)
      .frame(minHeight: 44)
    }

    private var sotto: String {
      if !automazione.reachable { return "Non disponibile" }
      if !automazione.active { return "Sospesa" }
      guard let ultima = automazione.ultima else { return "Attiva" }
      let quando = ultima.formatted(.relative(presentation: .named).locale(Locale(identifier: "it_IT")))
      return "Ultima volta \(quando)"
    }
  }
#endif
