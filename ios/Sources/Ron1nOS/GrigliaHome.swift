#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI
  import UIKit

  /// La griglia della Home (IOS-028): 4 colonne di celle quadrate. Mette ogni
  /// widget dove dice `DisposizioneHome`.
  struct GrigliaHome: Layout {
    static let spazio = Stile.traCard

    struct Cella: LayoutValueKey {
      static let defaultValue: PostoWidget? = nil
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
      let larghezza = proposal.replacingUnspecifiedDimensions(by: CGSize(width: 358, height: 0)).width
      let righe = subviews.compactMap { $0[Cella.self] }.map { $0.y + $0.widget.misura.righe }.max() ?? 0
      return CGSize(
        width: larghezza, height: GeometriaHome(larghezza: larghezza, spazio: Self.spazio).misura(righe))
    }

    func placeSubviews(
      in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
      let geometria = GeometriaHome(larghezza: bounds.width, spazio: Self.spazio)
      for vista in subviews {
        guard let posto = vista[Cella.self] else { continue }
        let c = geometria.cornice(posto)
        vista.place(
          at: CGPoint(x: bounds.minX + c.x, y: bounds.minY + c.y),
          proposal: ProposedViewSize(width: c.larga, height: c.alta))
      }
    }
  }

  /// Il widget sotto il dito: da dove è partito e quanto si è mosso, nelle
  /// misure della griglia.
  struct Trascinamento: Equatable {
    let id: String
    let partenza: GeometriaHome.Cornice
    var mosso: CGSize = .zero
    /// L'ultimo widget di cui ha preso il posto: finché non se ne esce non si
    /// rifà lo scambio, che andrebbe avanti e indietro.
    var ultimo: String?

    var x: Double { partenza.x + mosso.width }
    var y: Double { partenza.y + mosso.height }
  }

  /// Un widget nella griglia: fermo si usa, in modifica si trascina, cambia
  /// misura e si toglie. Il menu tenuto premuto c'è sempre.
  struct CasellaWidget<Contenuto: View>: View {
    let widget: WidgetHome
    let tipo: TipoWidget
    let modifica: Bool
    /// È quello sotto il dito: qui ne resta l'ombra, la copia segue il dito.
    let sollevato: Bool
    @ObservedObject var modello: ModelloHome
    let entra: () -> Void
    let trascina: (TrascinaWidget.Fase) -> Void
    @ViewBuilder let contenuto: () -> Contenuto

    var body: some View {
      Group {
        // Il menu solo da fermo: in modifica si prendeva il gesto di chi
        // trascina.
        if modifica {
          contenuto()
            .allowsHitTesting(false)
            .overlay { maniglie }
            .modifier(Dondolo(attivo: !sollevato))
        } else {
          contenuto().contextMenu { menu }
        }
      }
      .opacity(sollevato ? 0.3 : 1)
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
      return forma.strokeBorder(tipo.modulo.colore.opacity(0.7), lineWidth: 1.5)
        .background { TrascinaWidget(fase: trascina) }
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

  /// Il dondolio di chi si può spostare. Parte a misure ferme: vedi
  /// `SfondoConAlone`.
  private struct Dondolo: ViewModifier {
    let attivo: Bool
    @State private var fase = false
    @Environment(\.accessibilityReduceMotion) private var ridotto

    func body(content: Content) -> some View {
      content
        .rotationEffect(.degrees(attivo && fase ? 0.7 : 0))
        .animation(
          attivo && fase ? .easeInOut(duration: 0.15).repeatForever(autoreverses: true) : .default,
          value: fase
        )
        .task {
          guard !ridotto else { return }
          try? await Task.sleep(nanoseconds: UInt64.random(in: 300_000_000...500_000_000))
          if !Task.isCancelled { fase = true }
        }
    }
  }

  /// Il gesto che sposta un widget (IOS-028): un tocco tenuto un attimo, poi il
  /// dito lo porta con sé. È di UIKit perché convive con lo scorrimento: uno
  /// scatto veloce scorre la pagina, e vicino ai bordi la pagina scorre da sola.
  struct TrascinaWidget: UIViewRepresentable {
    enum Fase: Equatable {
      case inizia
      case muove(CGSize)
      case finisce
    }

    let fase: (Fase) -> Void

    func makeCoordinator() -> Regista { Regista() }

    func makeUIView(context: Context) -> UIView {
      let vista = UIView()
      vista.backgroundColor = .clear
      let gesto = UILongPressGestureRecognizer(
        target: context.coordinator, action: #selector(Regista.tocca(_:)))
      gesto.minimumPressDuration = 0.15
      vista.addGestureRecognizer(gesto)
      return vista
    }

    func updateUIView(_ vista: UIView, context: Context) { context.coordinator.fase = fase }

    static func dismantleUIView(_ vista: UIView, coordinator: Regista) { coordinator.ferma() }

    @MainActor
    final class Regista: NSObject {
      var fase: ((Fase) -> Void)?
      private weak var pagina: UIScrollView?
      private weak var gesto: UIGestureRecognizer?
      private var inizio = CGPoint.zero
      private var orologio: CADisplayLink?

      @objc func tocca(_ gesto: UILongPressGestureRecognizer) {
        switch gesto.state {
        case .began:
          self.gesto = gesto
          var vista = gesto.view?.superview
          while let ora = vista, !(ora is UIScrollView) { vista = ora.superview }
          pagina = vista as? UIScrollView
          inizio = punto(gesto)
          UIImpactFeedbackGenerator(style: .medium).impactOccurred()
          fase?(.inizia)
          let orologio = CADisplayLink(target: self, selector: #selector(scorri))
          orologio.add(to: .main, forMode: .common)
          self.orologio = orologio
        case .changed:
          muovi(gesto)
        case .ended, .cancelled, .failed:
          ferma()
          fase?(.finisce)
        default:
          break
        }
      }

      /// Nel contenuto della pagina, non sullo schermo: se la pagina scorre
      /// sotto il dito, il widget si sposta lo stesso.
      private func punto(_ gesto: UIGestureRecognizer) -> CGPoint { gesto.location(in: pagina) }

      private func muovi(_ gesto: UIGestureRecognizer) {
        let ora = punto(gesto)
        fase?(.muove(CGSize(width: ora.x - inizio.x, height: ora.y - inizio.y)))
      }

      @objc private func scorri() {
        guard let pagina, let gesto, let finestra = pagina.window else { return }
        let y = gesto.location(in: finestra).y
        let area = pagina.convert(pagina.bounds, to: finestra).inset(by: pagina.adjustedContentInset)
        let bordo: CGFloat = 70
        let spinta = y < area.minY + bordo ? y - area.minY - bordo : max(0, y - area.maxY + bordo)
        guard spinta != 0 else { return }
        let minimo = -pagina.adjustedContentInset.top
        let massimo = max(
          minimo, pagina.contentSize.height + pagina.adjustedContentInset.bottom - pagina.bounds.height)
        let nuovo = min(massimo, max(minimo, pagina.contentOffset.y + max(-10, min(10, spinta * 0.14))))
        guard nuovo != pagina.contentOffset.y else { return }
        pagina.contentOffset.y = nuovo
        muovi(gesto)
      }

      func ferma() {
        orologio?.invalidate()
        orologio = nil
      }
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
