import Foundation

/// Una voce da scegliere: `value` è come la vuole la casa, `name` si legge.
public struct VoceCasa: Decodable, Equatable, Identifiable, Sendable {
  public let value: String
  public let name: String

  public var id: String { value }
}

/// Un'impostazione con le sue voci; `value` è nil se ora non risponde.
public struct SceltaCasa: Decodable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let options: [VoceCasa]
  public let value: String?

  public var adesso: String { options.first { $0.value == value }?.name ?? "Scegli" }
}

/// I comandi di un robot oltre ad avvio, pausa e base (HOME-003).
public struct RobotCasa: Decodable, Equatable, Identifiable, Sendable {
  public struct Routine: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let room: String?
    /// "Aspira" o "Lava", se il nome lo dice.
    public let job: String?
    public let ready: Bool
  }

  public struct Lavoro: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let running: Bool
    public let ready: Bool
  }

  public struct Interruttore: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    /// Nil se non risponde.
    public let on: Bool?
  }

  public struct Volume: Decodable, Equatable, Sendable {
    public let value: Int
  }

  /// Le pulizie di una stanza; senza nome quelle che non dicono la stanza.
  public struct Pulizie: Equatable, Identifiable, Sendable {
    public let stanza: String?
    public let routine: [Routine]

    public var id: String { stanza ?? "" }
  }

  public let id: String
  public let routines: [Routine]
  public let settings: [SceltaCasa]
  public let base: [Lavoro]
  public let alerts: [String]
  public let locate: Bool
  public let switches: [Interruttore]
  public let volume: Volume?

  /// Una stanza per riga, nell'ordine in cui arrivano; il resto in fondo.
  public var pulizie: [Pulizie] {
    var stanze: [String] = []
    for r in routines { if let s = r.room, !stanze.contains(s) { stanze.append(s) } }
    let altre = routines.filter { $0.room == nil }
    return stanze.map { s in Pulizie(stanza: s, routine: routines.filter { $0.room == s }) }
      + (altre.isEmpty ? [] : [Pulizie(stanza: nil, routine: altre)])
  }

  /// Le pulizie passano dal cloud del robot, che a volte manca.
  public var senzaCloud: Bool { !routines.isEmpty && !routines.contains(where: \.ready) }
}

/// I giochi del PC, che si accende e si spegne da qui (HOME-004).
public struct PcCasa: Decodable, Equatable, Sendable {
  public enum Stato: String, Decodable, Sendable { case playing, on, off }

  public struct Gioco: Decodable, Equatable, Sendable {
    public let title: String
    public let minutes: Int
    public let last: String?
  }

  public let state: Stato
  public let minutes: Int
  public let games: [Gioco]
  public let wake: String?
  public let off: String?

  public var descrizione: String {
    switch state {
    case .playing: "In gioco"
    case .on: "Acceso"
    case .off: "Spento"
    }
  }
}

/// Le misure della PlayStation; quelle che mancano sono nil.
public struct MisureConsole: Decodable, Equatable, Sendable {
  public struct Riga: Equatable, Identifiable, Sendable {
    public let nome: String
    public let valore: String

    public var id: String { nome }
  }

  public let temperature: Int?
  public let watts: Int?
  public let fps: Int?
  public let fan: Int?
  public let freeGb: Int?

  public var righe: [Riga] {
    [
      temperature.map { Riga(nome: "Temperatura", valore: "\($0)°") },
      watts.map { Riga(nome: "Consumo", valore: "\($0) W") },
      fps.map { Riga(nome: "Fotogrammi", valore: "\($0) fps") },
      fan.map { Riga(nome: "Ventola", valore: "\($0)%") },
      freeGb.map { Riga(nome: "Spazio libero", valore: "\($0) GB") },
    ].compactMap { $0 }
  }
}

/// A che punto è un video, all'istante `at`.
public struct TempoCasa: Decodable, Equatable, Sendable {
  public let seconds: Int
  public let duration: Int
  public let at: String

  /// Dove è arrivato adesso. Tra una notizia e l'altra il tempo lo conta
  /// l'app, se il video scorre; dopo due minuti senza notizie non si conta.
  public func secondi(_ adesso: Date, scorre: Bool) -> Int {
    let passati = scorre ? DataISO.leggi(at).map { Int(adesso.timeIntervalSince($0)) } ?? 0 : 0
    return max(0, min(duration, seconds + max(0, min(120, passati))))
  }

  /// "1:02:07", "4:05".
  public static func orologio(_ secondi: Int) -> String {
    func due(_ n: Int) -> String { n < 10 ? "0\(n)" : "\(n)" }
    let (ore, minuti, resto) = (secondi / 3600, secondi / 60 % 60, secondi % 60)
    return ore > 0 ? "\(ore):\(due(minuti)):\(due(resto))" : "\(minuti):\(due(resto))"
  }
}

extension Formato {
  /// Il tempo di gioco, per difetto come sulla console: "45 min", "3,5 h",
  /// "120 h"; nil sotto il minuto.
  public static func ore(minuti: Int) -> String? {
    switch minuti {
    case ..<1: nil
    case ..<60: "\(minuti) min"
    case ..<600:
      minuti % 60 < 6 ? "\(minuti / 60) h" : "\(numero(Double(minuti / 6) / 10, decimali: 1)) h"
    default: "\(minuti / 60) h"
    }
  }
}
