import Foundation

/// Un widget con la sua cella in alto a sinistra.
public struct PostoWidget: Equatable, Sendable {
  public let widget: WidgetHome
  public let x: Int
  public let y: Int
}

/// I widget della Home e il loro ordine (IOS-028). La posizione viene
/// dall'ordine: ognuno prende il primo spazio libero dall'alto, così due
/// quadrati stanno sempre affiancati e non restano buchi.
public struct DisposizioneHome: Equatable, Sendable {
  public static let colonne = 4
  public private(set) var widget: [WidgetHome]

  public init(_ widget: [WidgetHome]) {
    var visti: Set<String> = []
    self.widget = widget.filter { $0.tipo != nil && visti.insert($0.id).inserted }
    riordina()
  }

  /// Quella di partenza, come nel server.
  public static let predefinita = DisposizioneHome([
    WidgetHome(id: "nutrition.next-meal", misura: .medio),
    WidgetHome(id: "home.weather", misura: .piccolo),
    WidgetHome(id: "home.active", misura: .piccolo),
    WidgetHome(id: "home.scenes", misura: .medio),
    WidgetHome(id: "server.summary", misura: .piccolo),
    WidgetHome(id: "downloads.speed", misura: .piccolo),
    WidgetHome(id: "app.links", misura: .grande),
  ])

  public var posti: [PostoWidget] { DisposizioneHome.posti(widget) }

  /// Quante righe di celle occupa.
  public var righe: Int { posti.map { $0.y + $0.widget.misura.righe }.max() ?? 0 }

  static func posti(_ widget: [WidgetHome]) -> [PostoWidget] {
    var occupate: Set<Int> = []
    func cella(_ x: Int, _ y: Int) -> Int { y * colonne + x }
    return widget.map { voce in
      let (larghe, alte) = (voce.misura.colonne, voce.misura.righe)
      // Righe e colonne a passi di 2: tutte le misure sono multipli del quadrato.
      var y = 0
      while true {
        for x in stride(from: 0, through: colonne - larghe, by: 2) {
          let celle = (0..<alte).flatMap { r in (0..<larghe).map { cella(x + $0, y + r) } }
          if occupate.isDisjoint(with: celle) {
            occupate.formUnion(celle)
            return PostoWidget(widget: voce, x: x, y: y)
          }
        }
        y += 2
      }
    }
  }

  /// L'ordine torna quello che si vede: un quadrato che ha riempito un buco
  /// più in alto viene prima di chi gli sta sotto.
  private mutating func riordina() {
    widget = posti.sorted { ($0.y, $0.x) < ($1.y, $1.x) }.map(\.widget)
  }

  // MARK: - Modifiche

  public func contiene(_ id: String) -> Bool { widget.contains { $0.id == id } }

  /// Porta un widget al posto di un altro.
  public mutating func sposta(_ id: String, al posto: String) {
    guard id != posto, let da = widget.firstIndex(where: { $0.id == id }),
      let a = widget.firstIndex(where: { $0.id == posto })
    else { return }
    widget.insert(widget.remove(at: da), at: a)
    riordina()
  }

  /// Un passo avanti o indietro: per VoiceOver, al posto del trascinamento.
  public mutating func sposta(_ id: String, di passi: Int) {
    guard let da = widget.firstIndex(where: { $0.id == id }) else { return }
    let a = da + passi
    guard widget.indices.contains(a) else { return }
    widget.insert(widget.remove(at: da), at: a)
    riordina()
  }

  public mutating func aggiungi(_ nuovo: WidgetHome) {
    guard nuovo.tipo != nil, !contiene(nuovo.id) else { return }
    widget.append(nuovo)
    riordina()
  }

  public mutating func togli(_ id: String) {
    widget.removeAll { $0.id == id }
    riordina()
  }

  public mutating func cambia(_ id: String, misura: MisuraWidget) {
    guard let i = widget.firstIndex(where: { $0.id == id }), widget[i].tipo?.misure.contains(misura) == true
    else { return }
    widget[i].misura = misura
    riordina()
  }

  public mutating func cambia(_ id: String, scelta: String) {
    guard let i = widget.firstIndex(where: { $0.id == id }), let opzione = widget[i].tipo?.opzione,
      opzione.scelte.contains(where: { $0.valore == scelta })
    else { return }
    widget[i].opzioni[opzione.chiave] = scelta
  }
}

/// Dalle celle ai punti dello schermo, e ritorno: serve a disegnare la griglia e
/// a capire sopra quale widget sta il dito.
public struct GeometriaHome: Equatable, Sendable {
  public struct Cornice: Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let larga: Double
    public let alta: Double

    public func contiene(_ px: Double, _ py: Double) -> Bool {
      px >= x && px <= x + larga && py >= y && py <= y + alta
    }
  }

  public let larghezza: Double
  public let spazio: Double

  public init(larghezza: Double, spazio: Double) {
    self.larghezza = larghezza
    self.spazio = spazio
  }

  public var lato: Double {
    let n = Double(DisposizioneHome.colonne)
    return max(0, (larghezza - spazio * (n - 1)) / n)
  }

  public func misura(_ celle: Int) -> Double { lato * Double(celle) + spazio * Double(max(0, celle - 1)) }

  public func cornice(_ posto: PostoWidget) -> Cornice {
    Cornice(
      x: (lato + spazio) * Double(posto.x), y: (lato + spazio) * Double(posto.y),
      larga: misura(posto.widget.misura.colonne), alta: misura(posto.widget.misura.righe))
  }

  /// Il widget di cui prendere il posto con il centro del trascinato in
  /// `x`, `y`: quello sotto, o l'ultimo se si è oltre il fondo. nil sopra di
  /// sé o in uno spazio vuoto.
  public func bersaglio(di id: String, x: Double, y: Double, in posti: [PostoWidget]) -> String? {
    if let sotto = posti.first(where: { cornice($0).contiene(x, y) }) {
      return sotto.widget.id == id ? nil : sotto.widget.id
    }
    let fondo = posti.map { cornice($0).y + cornice($0).alta }.max() ?? 0
    guard y > fondo, let ultimo = posti.last?.widget.id, ultimo != id else { return nil }
    return ultimo
  }
}

extension DisposizioneHome: Codable {
  private struct Voce: Codable {
    let id: String
    let x: Int
    let y: Int
    let w: Int
    let h: Int
    var options: [String: Valore]?
  }

  /// Le opzioni che non sono un testo sono di widget che l'app non ha.
  private enum Valore: Codable {
    case testo(String)
    case altro

    init(from decoder: Decoder) throws {
      self = (try? decoder.singleValueContainer().decode(String.self)).map { .testo($0) } ?? .altro
    }

    func encode(to encoder: Encoder) throws {
      var c = encoder.singleValueContainer()
      if case .testo(let testo) = self { try c.encode(testo) } else { try c.encodeNil() }
    }
  }

  private enum Chiave: String, CodingKey { case header, items }

  public init(from decoder: Decoder) throws {
    let voci = try decoder.container(keyedBy: Chiave.self).decode([Voce].self, forKey: .items)
    self.init(
      voci.sorted { ($0.y, $0.x) < ($1.y, $1.x) }.compactMap { voce in
        guard let misura = MisuraWidget(colonne: voce.w, righe: voce.h) else { return nil }
        let opzioni = (voce.options ?? [:]).compactMapValues { valore -> String? in
          if case .testo(let testo) = valore { return testo }
          return nil
        }
        return WidgetHome(id: voce.id, misura: misura, opzioni: opzioni)
      })
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: Chiave.self)
    try c.encode("full", forKey: .header)
    try c.encode(
      posti.map { posto in
        let opzioni = posto.widget.opzioni.mapValues { Valore.testo($0) }
        return Voce(
          id: posto.widget.id, x: posto.x, y: posto.y, w: posto.widget.misura.colonne,
          h: posto.widget.misura.righe, options: opzioni.isEmpty ? nil : opzioni)
      }, forKey: .items)
  }
}

extension APIClient {
  /// `GET /dashboard/layouts/iphone`.
  public func disposizione() async throws(APIError) -> DisposizioneHome {
    try await get("dashboard/layouts/iphone")
  }

  /// `PUT /dashboard/layouts/iphone`.
  @discardableResult
  public func salva(_ disposizione: DisposizioneHome) async throws(APIError) -> DisposizioneHome {
    try await invia("PUT", "dashboard/layouts/iphone", corpo: disposizione)
  }

  /// `DELETE /dashboard/layouts/iphone`: torna quella di partenza.
  public func ripristinaDisposizione() async throws(APIError) -> DisposizioneHome {
    try await invia("DELETE", "dashboard/layouts/iphone")
  }
}
