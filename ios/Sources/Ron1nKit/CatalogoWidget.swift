import Foundation

/// Le misure di un widget (IOS-028): il quadrato piccolo, il rettangolo e il
/// quadrato grande, sulla griglia di 4 colonne del server (DASH-010).
public enum MisuraWidget: String, CaseIterable, Codable, Sendable {
  case piccolo, medio, grande

  public var colonne: Int { self == .piccolo ? 2 : 4 }
  public var righe: Int { self == .grande ? 4 : 2 }

  public var nome: String {
    switch self {
    case .piccolo: "Quadrato"
    case .medio: "Rettangolo"
    case .grande: "Quadrato grande"
    }
  }

  /// Il simbolo SF della misura, nei menu.
  public var simbolo: String {
    switch self {
    case .piccolo: "square"
    case .medio: "rectangle"
    case .grande: "square.inset.filled"
    }
  }

  init?(colonne: Int, righe: Int) {
    guard let misura = MisuraWidget.allCases.first(where: { $0.colonne == colonne && $0.righe == righe })
    else { return nil }
    self = misura
  }
}

/// Un'opzione di un widget: una scelta tra valori.
public struct OpzioneWidget: Equatable, Sendable {
  public struct Scelta: Equatable, Sendable {
    public let valore: String
    public let nome: String
  }

  public let chiave: String
  public let nome: String
  /// La prima è la predefinita.
  public let scelte: [Scelta]
}

/// Un widget che si può mettere nella Home. Gli id e le misure sono quelli di
/// `server/dashboard/catalog.ts`: un test del server legge questo file e li
/// confronta.
public struct TipoWidget: Equatable, Identifiable, Sendable {
  public enum Gruppo: String, CaseIterable, Sendable {
    case casa = "Casa"
    case nutrizione = "Nutrizione"
    case download = "Download e file"
    case server = "Server"
    case app = "App"
  }

  public let id: String
  public let nome: String
  public let descrizione: String
  public let modulo: Modulo
  public let simbolo: String
  public let gruppo: Gruppo
  /// La prima è quella con cui nasce.
  public let misure: [MisuraWidget]
  public let opzione: OpzioneWidget?
  /// Se ne mettono più copie, una per dispositivo.
  public let perDispositivo: Bool

  init(
    id: String, _ nome: String, _ descrizione: String, _ gruppo: Gruppo, _ modulo: Modulo, simbolo: String,
    misure: [MisuraWidget], opzione: OpzioneWidget? = nil, perDispositivo: Bool = false
  ) {
    self.id = id
    self.nome = nome
    self.descrizione = descrizione
    self.gruppo = gruppo
    self.modulo = modulo
    self.simbolo = simbolo
    self.misure = misure
    self.opzione = opzione
    self.perDispositivo = perDispositivo
  }

  public static let tutti: [TipoWidget] = [
    TipoWidget(
      id: "home.device", "Dispositivo", "Una luce, una presa o la TV: un tocco accende e spegne", .casa,
      .casa,
      simbolo: "lightbulb.fill", misure: [.piccolo], perDispositivo: true),
    TipoWidget(
      id: "home.active", "Acceso adesso", "Cosa è acceso e cosa non risponde", .casa, .casa,
      simbolo: "house.fill", misure: [.piccolo, .medio, .grande]),
    TipoWidget(
      id: "home.scenes", "Scene", "Un tocco e la casa si prepara", .casa, .casa, simbolo: "sparkles",
      misure: [.medio, .piccolo]),
    TipoWidget(
      id: "home.rooms", "Stanze", "Ogni stanza in una riga", .casa, .casa, simbolo: "square.split.2x2.fill",
      misure: [.medio, .grande]),
    TipoWidget(
      id: "home.robot", "Robot", "Avvia, ferma e rimanda alla base", .casa, .casa, simbolo: "fan.floor.fill",
      misure: [.piccolo, .medio]),
    TipoWidget(
      id: "home.weather", "Meteo", "Il tempo adesso e nelle prossime ore", .casa, .casa,
      simbolo: "cloud.sun.fill", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "home.energy", "Consumi", "I kWh di oggi e le ultime ore", .casa, .casa, simbolo: "bolt.fill",
      misure: [.piccolo, .medio]),
    TipoWidget(
      id: "home.player", "In riproduzione", "Cosa suona o va in onda, con i comandi", .casa, .casa,
      simbolo: "play.circle.fill", misure: [.medio]),
    TipoWidget(
      id: "home.console", "PlayStation", "Il gioco, il livello e i trofei", .casa, .casa,
      simbolo: "gamecontroller.fill", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "home.automations", "Automazioni", "Quali sono attive; un tocco le sospende", .casa, .casa,
      simbolo: "clock.arrow.2.circlepath", misure: [.medio, .grande]),
    TipoWidget(
      id: "nutrition.next-meal", "Pasto di adesso", "Il piatto in programma, con la spunta", .nutrizione,
      .nutrizione, simbolo: "fork.knife", misure: [.medio, .piccolo]),
    TipoWidget(
      id: "nutrition.calories", "Calorie", "Quante ne hai mangiate e quante ne mancano", .nutrizione,
      .nutrizione, simbolo: "flame.fill", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "nutrition.supplements", "Integratori", "Quelli presi e quelli che mancano", .nutrizione,
      .nutrizione,
      simbolo: "pills.fill", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "downloads.speed", "Velocità", "Quanto scarica il server adesso", .download, .torrent,
      simbolo: "speedometer", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "downloads.summary", "Torrent", "I torrent con il loro avanzamento", .download, .torrent,
      simbolo: "arrow.down.circle.fill", misure: [.medio, .grande]),
    TipoWidget(
      id: "downloads.link", "Incolla e scarica", "Il link copiato va al server con un tocco", .download,
      .file,
      simbolo: "link", misure: [.piccolo, .medio]),
    TipoWidget(
      id: "downloads.space", "Spazio libero", "Quanto resta sul disco dei download", .download, .file,
      simbolo: "internaldrive.fill", misure: [.piccolo]),
    TipoWidget(
      id: "server.summary", "Server", "CPU, RAM e disco insieme", .server, .server, simbolo: "cpu.fill",
      misure: [.piccolo, .medio, .grande]),
    TipoWidget(
      id: "server.metric", "Una risorsa", "CPU, RAM, disco o rete, in grande", .server, .server,
      simbolo: "gauge.with.needle.fill", misure: [.piccolo, .medio],
      opzione: OpzioneWidget(
        chiave: "metric", nome: "Risorsa",
        scelte: [
          .init(valore: "cpu", nome: "CPU"), .init(valore: "ram", nome: "RAM"),
          .init(valore: "disk", nome: "Disco"), .init(valore: "net", nome: "Rete"),
        ])),
    TipoWidget(
      id: "app.links", "Accessi rapidi", "I siti del server", .app, .home, simbolo: "link",
      misure: [.grande, .medio]),
    TipoWidget(
      id: "app.clock", "Ora", "L'ora e la data in grande", .app, .home, simbolo: "clock.fill",
      misure: [.piccolo, .medio]),
  ]
}

/// Un widget messo nella Home.
public struct WidgetHome: Equatable, Identifiable, Sendable {
  /// `server.metric`, o `home.device:light.sala` per la copia di un dispositivo.
  public let id: String
  public var misura: MisuraWidget
  public var opzioni: [String: String]

  public init(id: String, misura: MisuraWidget, opzioni: [String: String] = [:]) {
    self.id = id
    self.misura = misura
    self.opzioni = opzioni
  }

  public init(_ tipo: TipoWidget, dispositivo: String? = nil) {
    self.init(id: dispositivo.map { "\(tipo.id):\($0)" } ?? tipo.id, misura: tipo.misure[0])
  }

  /// nil per un widget che questa versione dell'app non conosce.
  public var tipo: TipoWidget? {
    let base = id.split(separator: ":", maxSplits: 1).first.map(String.init) ?? id
    return TipoWidget.tutti.first { $0.id == base && $0.perDispositivo == (dispositivo != nil) }
  }

  /// L'entità di Home Assistant, per i widget di un dispositivo.
  public var dispositivo: String? {
    let parti = id.split(separator: ":", maxSplits: 1)
    return parti.count == 2 ? String(parti[1]) : nil
  }

  /// Il valore scelto per l'opzione del widget, o il predefinito.
  public var scelta: String? {
    guard let opzione = tipo?.opzione else { return nil }
    let salvata = opzioni[opzione.chiave]
    return opzione.scelte.first { $0.valore == salvata }?.valore ?? opzione.scelte.first?.valore
  }
}
