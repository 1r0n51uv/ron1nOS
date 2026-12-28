#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UniformTypeIdentifiers

  /// La griglia della Home (IOS-028): 4 colonne di celle quadrate. Mette ogni
  /// widget dove dice `DisposizioneHome`.
  struct GrigliaHome: Layout {
    static let spazio = Stile.traCard

    struct Cella: LayoutValueKey {
      static let defaultValue: PostoWidget? = nil
    }

    private func lato(_ larghezza: CGFloat) -> CGFloat {
      let n = CGFloat(DisposizioneHome.colonne)
      return max(0, (larghezza - Self.spazio * (n - 1)) / n)
    }

    private func misura(_ celle: Int, _ lato: CGFloat) -> CGFloat {
      lato * CGFloat(celle) + Self.spazio * CGFloat(max(0, celle - 1))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      let larghezza = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 358, height: 0)).width
      let righe = subviews.compactMap { $0[Cella.self] }.map { $0.y + $0.widget.misura.righe }.max() ?? 0
      return CGSize(width: larghezza, height: misura(righe, lato(larghezza)))
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      let lato = lato(bounds.width)
      let passo = lato + Self.spazio
      for vista in subviews {
        guard let posto = vista[Cella.self] else { continue }
        vista.place(
          at: CGPoint(x: bounds.minX + passo * CGFloat(posto.x), y: bounds.minY + passo * CGFloat(posto.y)),
          proposal: ProposedViewSize(
            width: misura(posto.widget.misura.colonne, lato), height: misura(posto.widget.misura.righe, lato))
        )
      }
    }
  }

  /// Un widget nella griglia: fermo si usa, in modifica si trascina, cambia
  /// misura e si toglie. Il menu tenuto premuto c'è sempre.
  struct CasellaWidget<Contenuto: View>: View {
    let widget: WidgetHome
    let tipo: TipoWidget
    let modifica: Bool
    @Binding var trascinato: String?
    @ObservedObject var modello: ModelloHome
    let entra: () -> Void
    @ViewBuilder let contenuto: () -> Contenuto
    @Environment(\.accessibilityReduceMotion) private var ridotto
    @State private var dondola = false

    var body: some View {
      contenuto()
        .allowsHitTesting(!modifica)
        .overlay { if modifica { maniglie } }
        .rotationEffect(.degrees(modifica && !ridotto ? (dondola ? 0.6 : -0.6) : 0))
        // Vale solo per la rotazione: vedi `SfondoConAlone`.
        .animation(
          modifica && !ridotto
            ? .easeInOut(duration: 0.16).repeatForever(autoreverses: true) : .default, value: dondola
        )
        .opacity(trascinato == widget.id ? 0.35 : 1)
        .onChange(of: modifica, initial: true) { _, attiva in dondola = attiva }
        .contextMenu { if !modifica { menu } }
        .onDrop(
          of: [.text],
          delegate: LascioWidget(id: widget.id, trascinato: $trascinato, attivo: modifica, modello: modello)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tipo.nome)
        .accessibilityActions {
          if modifica {
            Button("Sposta prima") { modello.modifica { $0.sposta(widget.id, di: -1) } }
            Button("Sposta dopo") { modello.modifica { $0.sposta(widget.id, di: 1) } }
            Button("Togli") { togli() }
          }
        }
    }

    private var maniglie: some View {
      let forma = RoundedRectangle(cornerRadius: Stile.raggio, style: .continuous)
      return ZStack {
        forma.fill(Color.black.opacity(0.001))
        forma.strokeBorder(tipo.modulo.colore.opacity(0.7), lineWidth: 1.5)
      }
      .contentShape(forma)
      .onDrag {
        trascinato = widget.id
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        return NSItemProvider(object: widget.id as NSString)
      }
      .overlay(alignment: .topLeading) {
        Button {
          togli()
        } label: {
          tondo("minus", fondo: Stile.brand, colore: .white)
        }
        .accessibilityLabel("Togli \(tipo.nome)")
      }
      .overlay(alignment: .bottomTrailing) {
        if tipo.misure.count > 1 || tipo.opzione != nil {
          Menu {
            scelte
          } label: {
            tondo("slider.horizontal.3", fondo: tipo.modulo.colore, colore: Stile.inchiostro)
          }
          .accessibilityLabel("Modifica \(tipo.nome)")
        }
      }
      .buttonStyle(StilePremuto())
    }

    private func tondo(_ simbolo: String, fondo: Color, colore: Color) -> some View {
      Image(systemName: simbolo)
        .font(.footnote.weight(.bold))
        .foregroundStyle(colore)
        .frame(width: 30, height: 30)
        .background(fondo, in: Circle())
        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
        // Il bersaglio resta da 44 punti.
        .frame(width: 44, height: 44)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var menu: some View {
      scelte
      Button("Modifica Home", systemImage: "square.grid.2x2", action: entra)
      Button("Togli", systemImage: "minus.circle", role: .destructive) { togli() }
    }

    /// Le misure e l'opzione del widget.
    @ViewBuilder
    private var scelte: some View {
      if tipo.misure.count > 1 {
        Picker(
          "Misura",
          selection: Binding(
            get: { widget.misura }, set: { nuova in modello.modifica { $0.cambia(widget.id, misura: nuova) } }
          )
        ) {
          ForEach(tipo.misure, id: \.self) { Label($0.nome, systemImage: $0.simbolo).tag($0) }
        }
      }
      if let opzione = tipo.opzione {
        Picker(
          opzione.nome,
          selection: Binding(
            get: { widget.scelta ?? "" },
            set: { nuova in modello.modifica { $0.cambia(widget.id, scelta: nuova) } })
        ) {
          ForEach(opzione.scelte, id: \.valore) { Text($0.nome).tag($0.valore) }
        }
      }
    }

    private func togli() { modello.modifica { $0.togli(widget.id) } }
  }

  /// Passando sopra un altro widget se ne prende il posto; gli altri scorrono.
  private struct LascioWidget: DropDelegate {
    let id: String
    @Binding var trascinato: String?
    let attivo: Bool
    let modello: ModelloHome

    func validateDrop(info: DropInfo) -> Bool { attivo && trascinato != nil }

    func dropEntered(info: DropInfo) {
      guard attivo, let da = trascinato, da != id else { return }
      UISelectionFeedbackGenerator().selectionChanged()
      modello.modifica { $0.sposta(da, al: id) }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
      trascinato = nil
      return true
    }
  }

  /// Lasciato fuori dai widget: resta dov'è arrivato.
  struct LascioFuori: DropDelegate {
    @Binding var trascinato: String?

    func validateDrop(info: DropInfo) -> Bool { trascinato != nil }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool {
      trascinato = nil
      return true
    }
  }

  /// Il guscio di un widget: riempie la sua casella, con l'intestazione. Con
  /// `azione` si tocca tutto; i pulsanti dentro hanno la precedenza.
  struct GuscioWidget<Contenuto: View>: View {
    let titolo: String
    let simbolo: String
    let modulo: Modulo
    var acceso = false
    var azione: (() -> Void)?
    @ViewBuilder let contenuto: () -> Contenuto

    var body: some View {
      if let azione {
        Button(action: azione) { corpo }.buttonStyle(StilePremuto())
      } else {
        corpo
      }
    }

    private var corpo: some View {
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          Tessera(simbolo: simbolo, tinta: modulo.colore, lato: 24)
          Text(titolo)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Stile.testo)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        contenuto()
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .glassPanel(tinta: acceso ? modulo.colore : nil, spazio: 14)
      .contentShape(RoundedRectangle(cornerRadius: Stile.raggio, style: .continuous))
      .clipShape(RoundedRectangle(cornerRadius: Stile.raggio, style: .continuous))
    }
  }

  /// Il contenuto di un widget quando i dati ci sono; se no lo scheletro, o
  /// perché mancano.
  struct ContenutoCarico<Valore: Equatable & Sendable, Contenuto: View>: View {
    let carico: Carico<Valore>
    var spento = "Modulo spento"
    @ViewBuilder let contenuto: (Valore) -> Contenuto

    var body: some View {
      switch carico {
      case .inCorso: Scheletro(righe: 3)
      case .spento: nota(spento)
      case .fallito(.stato(503)): nota("Non ancora collegato")
      case .fallito(let errore): nota(errore.titolo).foregroundStyle(Stile.brandTesto)
      case .pronto(let valore): contenuto(valore)
      }
    }

    private func nota(_ testo: String) -> some View {
      Text(testo).font(.footnote).foregroundStyle(Stile.testoTenue).lineLimit(3)
    }
  }

  /// I numeri grandi dei widget.
  struct NumeroGrande: View {
    let testo: String
    var misura: CGFloat = 30

    var body: some View {
      Text(testo)
        .font(.system(size: misura, weight: .semibold, design: .monospaced))
        .foregroundStyle(Stile.testo)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .contentTransition(.numericText())
    }
  }

  struct NotaWidget: View {
    let testo: String
    var righe = 2

    init(_ testo: String, righe: Int = 2) {
      self.testo = testo
      self.righe = righe
    }

    var body: some View {
      Text(testo).font(.caption).foregroundStyle(Stile.testoTenue).lineLimit(righe)
    }
  }
#endif
