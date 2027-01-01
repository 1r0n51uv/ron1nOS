import Foundation

/// Una tinta proposta per le luci: tre bianchi e quattro colori.
public enum TintaLuce: String, CaseIterable, Codable, Sendable {
  case warm, neutral, cool, blue, violet, pink, green

  public var nome: String {
    switch self {
    case .warm: "Bianco caldo"
    case .neutral: "Bianco neutro"
    case .cool: "Bianco freddo"
    case .blue: "Azzurro"
    case .violet: "Viola"
    case .pink: "Rosa"
    case .green: "Verde"
    }
  }

  public var colore: ColoreRGB {
    switch self {
    case .warm: ColoreRGB(hex: 0xFFA957)
    case .neutral: ColoreRGB(hex: 0xFFD1A3)
    case .cool: ColoreRGB(hex: 0xFFF9FD)
    case .blue: ColoreRGB(hex: 0x3C8CFF)
    case .violet: ColoreRGB(hex: 0x8C50FF)
    case .pink: ColoreRGB(hex: 0xFF4696)
    case .green: ColoreRGB(hex: 0x28DC78)
    }
  }
}

/// Una luce, una presa, la TV o il robot.
public struct DispositivoCasa: Decodable, Equatable, Identifiable, Sendable {
  public enum Tipo: String, Decodable, Sendable { case light, plug, tv, robot }

  public struct Regola: Decodable, Equatable, Sendable {
    public let tints: [TintaLuce]
    public let tint: TintaLuce?
  }

  public let id: String
  public let name: String
  public let room: String?
  public let kind: Tipo
  public let state: String
  public let on: Bool
  public let reachable: Bool
  /// Una TV spenta da tanto: non è un guasto, e si accende solo con `wake`.
  public let asleep: Bool
  public let percent: Int?
  public let watts: Int?
  /// Prima di spegnerlo si chiede conferma.
  public let confirm: Bool
  /// Lo script che accende una TV che dorme, se c'è.
  public let wake: String?
  /// Solo per le luci che si regolano.
  public let light: Regola?

  /// Un tocco fa qualcosa.
  public var comandabile: Bool { reachable || wake != nil }

  public var problema: Bool { !reachable && !asleep }

  public var simbolo: String {
    switch kind {
    case .light: on ? "lightbulb.fill" : "lightbulb"
    case .plug: "powerplug.fill"
    case .tv: "tv.fill"
    case .robot: "fan.floor.fill"
    }
  }

  /// "Accesa · 40%", "Spenta", "Sta pulendo · 90%", "Non risponde".
  public var descrizione: String {
    if asleep { return "Spenta" }
    guard reachable else { return "Non risponde" }
    var parti: [String] = []
    if kind == .robot {
      parti.append(DispositivoCasa.statiRobot[state] ?? state)
    } else {
      parti.append(!on ? "Spenta" : state == "playing" ? "In onda" : "Accesa")
    }
    if let percent, on || kind == .robot { parti.append("\(percent)%") }
    if on, let watts { parti.append("\(watts) W") }
    return parti.joined(separator: " · ")
  }

  private static let statiRobot = [
    "cleaning": "Sta pulendo", "docked": "Alla base", "returning": "Torna alla base", "paused": "In pausa",
    "idle": "Fermo", "error": "Ha un problema",
  ]
}

public struct ScenaCasa: Decodable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let devices: [String]

  public var simbolo: String {
    switch name.lowercased() {
    case "esco": "figure.walk.departure"
    case "rientro": "figure.walk.arrival"
    case "notte": "moon.stars.fill"
    default: "sparkles"
    }
  }
}

/// Cosa suona o va in onda, con i comandi che capisce.
public struct LettoreCasa: Decodable, Equatable, Identifiable, Sendable {
  public struct Comandi: Decodable, Equatable, Sendable {
    public let pause: Bool
    public let next: Bool
    public let previous: Bool
    public let volume: Bool
  }

  public let id: String
  public let name: String
  public let title: String
  public let subtitle: String?
  public let playing: Bool
  public let volume: Int?
  public let can: Comandi
  /// Il telecomando della TV, per volume e salti.
  public let remote: String?
  public let position: TempoCasa?
}

public struct ConsoleCasa: Decodable, Equatable, Sendable {
  public struct Trofei: Decodable, Equatable, Sendable {
    public let platinum: Int
    public let gold: Int
    public let silver: Int
    public let bronze: Int
  }

  public struct Trofeo: Decodable, Equatable, Sendable {
    public let name: String
    public let grade: String
  }

  /// I giochi che si possono avviare; non è pronto con uno in corso.
  public struct Giochi: Decodable, Equatable, Sendable {
    public let id: String
    public let ready: Bool
    public let options: [VoceCasa]
  }

  public let name: String
  public let reachable: Bool
  public let on: Bool
  public let game: String?
  public let level: Int?
  public let progress: Int?
  public let trophies: Trofei?
  public let since: String?
  public let stats: MisureConsole?
  public let trophy: Trofeo?
  public let games: Giochi?
  public let light: SceltaCasa?
  public let wake: String?
  public let rest: String?
  public let off: String?

  /// C'è qualcosa da vedere o da comandare oltre alla card.
  public var haComandi: Bool {
    stats != nil || games != nil || light != nil || rest != nil || off != nil
  }

  /// "In gioco da 1,5 h"; senza l'ora solo "In gioco".
  public func descrizione(_ adesso: Date) -> String {
    guard game != nil, let da = since.flatMap(DataISO.leggi),
      let ore = Formato.ore(minuti: Int(adesso.timeIntervalSince(da) / 60))
    else { return descrizione }
    return "\(descrizione) da \(ore)"
  }

  /// Riposo e spenta non si distinguono.
  public var descrizione: String {
    if !reachable, game == nil { return "Stato non disponibile" }
    return game != nil ? "In gioco" : on ? "Accesa" : "Spenta o a riposo"
  }
}

public struct MeteoCasa: Decodable, Equatable, Sendable {
  public struct Ora: Decodable, Equatable, Sendable {
    public let at: String
    public let condition: String
    public let temperature: Int

    public var data: Date? { DataISO.leggi(at) }
    public var simbolo: String { MeteoCasa.simbolo(condition) }
  }

  public let condition: String
  public let temperature: Int?
  public let min: Int?
  public let max: Int?
  public let hours: [Ora]

  public var descrizione: String { MeteoCasa.condizioni[condition]?.nome ?? "" }
  public var simbolo: String { MeteoCasa.simbolo(condition) }

  /// "Min 2° · Max 9°".
  public var estremi: String? {
    guard let min, let max else { return nil }
    return "Min \(min)° · Max \(max)°"
  }

  static func simbolo(_ condizione: String) -> String { condizioni[condizione]?.simbolo ?? "cloud.fill" }

  static let condizioni: [String: (nome: String, simbolo: String)] = [
    "clear-night": ("Sereno", "moon.stars.fill"), "cloudy": ("Nuvoloso", "cloud.fill"),
    "exceptional": ("Allerta", "exclamationmark.triangle.fill"), "fog": ("Nebbia", "cloud.fog.fill"),
    "hail": ("Grandine", "cloud.hail.fill"), "lightning": ("Temporale", "cloud.bolt.fill"),
    "lightning-rainy": ("Temporale", "cloud.bolt.rain.fill"),
    "partlycloudy": ("Poco nuvoloso", "cloud.sun.fill"),
    "pouring": ("Pioggia forte", "cloud.heavyrain.fill"), "rainy": ("Pioggia", "cloud.rain.fill"),
    "snowy": ("Neve", "cloud.snow.fill"), "snowy-rainy": ("Nevischio", "cloud.sleet.fill"),
    "sunny": ("Sereno", "sun.max.fill"), "windy": ("Vento", "wind"), "windy-variant": ("Vento", "wind"),
  ]
}

public struct AutomazioneCasa: Decodable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let active: Bool
  public let reachable: Bool
  public let lastRun: String?

  public var ultima: Date? { lastRun.flatMap(DataISO.leggi) }
}

public struct ConsumiCasa: Decodable, Equatable, Sendable {
  public let todayKwh: Double
  /// I kWh delle ultime ore; l'ultima è in corso.
  public let hours: [Double]

  public var testo: String { "\(Formato.numero(todayKwh, decimali: 2)) kWh" }

  /// Le ore da 0 a 1, sulla più alta.
  public var barre: [Double] {
    let massimo = max(hours.max() ?? 0, 0.01)
    return hours.map { $0 / massimo }
  }
}

/// La casa, da `GET /home` (HOME-001): Home Assistant visto dal server.
public struct StatoCasa: Decodable, Equatable, Sendable {
  public let scenes: [ScenaCasa]
  public let devices: [DispositivoCasa]
  public let players: [LettoreCasa]
  /// Nil con un server di prima della versione 0.1.235.
  public let robots: [RobotCasa]?
  public let console: ConsoleCasa?
  public let pc: PcCasa?
  public let weather: MeteoCasa?
  public let automations: [AutomazioneCasa]
  public let energy: ConsumiCasa?

  /// Una stanza in una riga: "2 luci, 1 presa", "Tutto spento".
  public struct Stanza: Equatable, Identifiable, Sendable {
    public let nome: String
    public let dispositivi: [DispositivoCasa]
    public let testo: String
    public let accesa: Bool
    public let problema: Bool

    public var id: String { nome }

    public var simbolo: String {
      let n = nome.lowercased()
      if n.contains("cucina") { return "refrigerator.fill" }
      if n.contains("letto") { return "bed.double.fill" }
      if n.contains("bagno") { return "shower.fill" }
      if n.contains("sogg") || n.contains("sala") { return "sofa.fill" }
      return "door.left.hand.closed"
    }
  }

  /// Le stanze con i loro dispositivi; quelli senza stanza alla fine.
  public var stanze: [Stanza] {
    var nomi: [String] = []
    for d in devices where !nomi.contains(d.room ?? StatoCasa.senzaStanza) {
      nomi.append(d.room ?? StatoCasa.senzaStanza)
    }
    return nomi.map { nome in
      let qui = devices.filter { ($0.room ?? StatoCasa.senzaStanza) == nome }
      let problemi = qui.filter(\.problema)
      let accesi = qui.filter { $0.on && $0.kind != .robot }
      let testo =
        switch problemi.count {
        case 0: accesi.isEmpty ? "Tutto spento" : StatoCasa.conta(accesi).joined(separator: ", ")
        case 1: "\(problemi[0].name) non risponde"
        default: "\(problemi.count) non rispondono"
        }
      return Stanza(
        nome: nome, dispositivi: qui, testo: testo, accesa: !accesi.isEmpty, problema: !problemi.isEmpty)
    }
  }

  public static let senzaStanza = "Altro"

  /// Quello che è acceso, poi quello che non risponde.
  public var adesso: [DispositivoCasa] {
    devices.filter { $0.kind != .robot && $0.on } + devices.filter { $0.kind != .robot && $0.problema }
  }

  /// "2 luci e 1 presa accese", "Tutto spento".
  public var riassunto: String {
    let accesi = devices.filter { $0.on && $0.kind != .robot }
    let parti = StatoCasa.conta(accesi)
    guard let ultima = parti.last else { return "Tutto spento" }
    let elenco = parti.count > 1 ? "\(parti.dropLast().joined(separator: ", ")) e \(ultima)" : ultima
    return "\(elenco) \(accesi.count == 1 ? "accesa" : "accese")"
  }

  public var robot: DispositivoCasa? { devices.first { $0.kind == .robot } }

  /// I comandi in più di un robot, se ne ha.
  public func comandi(_ id: String) -> RobotCasa? { robots?.first { $0.id == id } }

  public func dispositivo(_ id: String?) -> DispositivoCasa? { devices.first { $0.id == id } }

  private static func conta(_ accesi: [DispositivoCasa]) -> [String] {
    func quanti(_ tipo: DispositivoCasa.Tipo, _ uno: String, _ tanti: String) -> String? {
      let n = accesi.filter { $0.kind == tipo }.count
      return n == 0 ? nil : "\(n) \(n == 1 ? uno : tanti)"
    }
    return [quanti(.light, "luce", "luci"), quanti(.plug, "presa", "prese"), quanti(.tv, "TV", "TV")]
      .compactMap { $0 }
  }
}

/// Un comando per la casa, `POST /home/actions` (HOME-002).
public enum AzioneCasa: Equatable, Sendable {
  public enum ComandoRobot: String, Sendable { case start, pause, dock, locate }
  public enum ComandoLettore: String, Sendable {
    case play, pause, next, previous, rewind, forward
    case alza = "volume_up"
    case abbassa = "volume_down"
  }

  case accendi(String, Bool)
  case luminosita(String, Int)
  case tinta(String, TintaLuce)
  case robot(String, ComandoRobot)
  case voceRobot(String, Int)
  case lettore(String, ComandoLettore)
  case volume(String, Int)
  case scena(String)
  case automazione(String, attiva: Bool)
  /// Una pulizia del robot, accendere e spegnere PlayStation e PC.
  case premi(String)
  /// Una regolazione del robot o la luce della PlayStation.
  case scegli(String, String)
  case gioco(String, String)

  public var id: String {
    switch self {
    case .accendi(let id, _), .luminosita(let id, _), .tinta(let id, _), .robot(let id, _),
      .lettore(let id, _), .volume(let id, _), .scena(let id), .automazione(let id, _),
      .voceRobot(let id, _), .premi(let id), .scegli(let id, _), .gioco(let id, _):
      id
    }
  }

  /// Dallo stato della casa si vede che è riuscito. Un tasto del telecomando
  /// o il robot che suona no: lì non c'è niente da aspettare.
  public var siVede: Bool {
    switch self {
    case .robot(_, .locate), .lettore(_, .rewind), .lettore(_, .forward), .lettore(_, .alza),
      .lettore(_, .abbassa):
      false
    default: true
    }
  }
}

extension AzioneCasa: Encodable {
  private enum Chiave: String, CodingKey {
    case action, id, on, percent, tint, command, volume, active, value
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: Chiave.self)
    try c.encode(id, forKey: .id)
    switch self {
    case .accendi(_, let acceso):
      try c.encode("switch", forKey: .action)
      try c.encode(acceso, forKey: .on)
    case .luminosita(_, let percento):
      try c.encode("light", forKey: .action)
      try c.encode(max(1, min(100, percento)), forKey: .percent)
    case .tinta(_, let tinta):
      try c.encode("light", forKey: .action)
      try c.encode(tinta, forKey: .tint)
    case .robot(_, let comando):
      try c.encode("robot", forKey: .action)
      try c.encode(comando.rawValue, forKey: .command)
    case .voceRobot(_, let volume):
      try c.encode("robot", forKey: .action)
      try c.encode("volume", forKey: .command)
      try c.encode(max(0, min(100, volume)), forKey: .volume)
    case .premi:
      try c.encode("press", forKey: .action)
    case .scegli(_, let voce):
      try c.encode("select", forKey: .action)
      try c.encode(voce, forKey: .value)
    case .gioco(_, let voce):
      try c.encode("game", forKey: .action)
      try c.encode(voce, forKey: .value)
    case .lettore(_, let comando):
      try c.encode("player", forKey: .action)
      try c.encode(comando.rawValue, forKey: .command)
    case .volume(_, let volume):
      try c.encode("player", forKey: .action)
      try c.encode("volume", forKey: .command)
      try c.encode(max(0, min(100, volume)), forKey: .volume)
    case .scena:
      try c.encode("scene", forKey: .action)
    case .automazione(_, let attiva):
      try c.encode("automation", forKey: .action)
      try c.encode(attiva, forKey: .active)
    }
  }
}

/// Le date dell'API, con o senza i millesimi.
enum DataISO {
  static func leggi(_ testo: String) -> Date? {
    let formato = ISO8601DateFormatter()
    formato.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formato.date(from: testo) ?? ISO8601DateFormatter().date(from: testo)
  }
}

extension APIClient {
  /// `GET /home`.
  public func casa() async throws(APIError) -> StatoCasa {
    try await get("home")
  }

  /// `POST /home/actions`.
  public func esegui(_ azione: AzioneCasa) async throws(APIError) {
    let corpo: Data
    do {
      corpo = try JSONEncoder().encode(azione)
    } catch {
      throw .rispostaInattesa(codice: nil)
    }
    _ = try await dati("home/actions", metodo: "POST", corpo: corpo)
  }
}
