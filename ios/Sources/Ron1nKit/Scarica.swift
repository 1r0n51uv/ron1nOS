import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// A che punto è un download da link, un'estrazione o un invio (DL-014). Un
/// valore nuovo del server vale come in attesa.
public enum FaseScarica: String, Decodable, Equatable, Sendable {
  case active, waiting, done, error

  public init(from decoder: Decoder) throws {
    let valore = try decoder.singleValueContainer().decode(String.self)
    self = FaseScarica(rawValue: valore) ?? .waiting
  }

  /// Si muove da solo: la pagina deve aggiornarsi spesso.
  public var inCorso: Bool { self == .active || self == .waiting }
}

/// L'estrazione di un archivio.
public struct Estrazione: Decodable, Equatable, Sendable {
  public let state: FaseScarica
  public let percent: Int
  public let error: String?
  public let needsPassword: Bool
}

/// L'archivio di un download, con la cartella in cui si estrae.
public struct ArchivioScarica: Decodable, Equatable, Sendable {
  public let folder: String
  public let extracted: Bool
  public let job: Estrazione?
}

/// Un download da link, o un archivio trovato nella cartella (`external`).
public struct VoceScarica: Decodable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let site: String
  public let group: FaseScarica
  /// In italiano, da mostrare così com'è.
  public let status: String
  /// Il messaggio originale di un errore.
  public let detail: String?
  public let size: Double
  public let percent: Int?
  public let downloaded: Double?
  public let speed: Double?
  public let etaSeconds: Int?
  public let external: Bool
  public let archive: ArchivioScarica?

  /// La fase da mostrare: quella dell'estrazione, se c'è, poi il download.
  public var fase: FaseScarica { archive?.job?.state ?? group }

  /// L'avanzamento da 0 a 1 di quello che è in corso; nil se non c'è.
  public var avanzamento: Double? {
    if let lavoro = archive?.job { return lavoro.state == .active ? Double(lavoro.percent) / 100 : nil }
    return percent.map { Double($0) / 100 }
  }

  /// "Scarica · 60%", "Estrae · 45%", "Estratto in film" o lo stato.
  public var titoloStato: String {
    if let lavoro = archive?.job {
      switch lavoro.state {
      case .active: return "Estrae · \(lavoro.percent)%"
      case .error: return lavoro.error ?? "Estrazione non riuscita"
      default: return "In coda per l'estrazione"
      }
    }
    if let percent { return "\(status) · \(percent)%" }
    if let archive, archive.extracted { return "Estratto in \(archive.folder)" }
    return status
  }

  /// "2,9 GB di 4,8 GB · 18,4 MB/s · 2 min", o il sito e la dimensione.
  public var dettagli: String {
    if archive?.job == nil, let downloaded {
      return Formato.trasferimento(fatti: downloaded, totale: size, velocita: speed ?? 0, restano: etaSeconds)
    }
    return [site, size > 0 ? Formato.dimensione(size) : ""].filter { !$0.isEmpty }.joined(separator: " · ")
  }

  /// Si può estrarre adesso, o riprovare dopo un errore.
  public var estraibile: Bool {
    guard group == .done, let archive, !archive.extracted else { return false }
    return archive.job.map { $0.state == .error } ?? true
  }

  /// Cosa si manda con Invia: la cartella estratta, se c'è, o il file.
  public var percorso: String {
    guard let archive, archive.extracted else { return "/\(name)" }
    return "/\(archive.folder)"
  }
}

/// Un invio a un server FTP.
public struct InvioScarica: Decodable, Equatable, Identifiable, Sendable {
  public let id: Int
  public let name: String
  public let server: String
  public let state: FaseScarica
  public let error: String?
  /// Sul server c'è già un file diverso con lo stesso nome.
  public let conflict: Bool
  public let file: String
  public let size: Double
  public let sent: Double
  public let percent: Int
  public let speed: Double
  public let etaSeconds: Int?

  public var titoloStato: String {
    switch state {
    case .active: "Invia a \(server) · \(percent)%"
    case .waiting: "In coda per \(server)"
    case .done: "Arrivato a \(server)"
    case .error: error ?? "Invio non riuscito"
    }
  }

  public var dettagli: String {
    state == .active
      ? Formato.trasferimento(fatti: sent, totale: size, velocita: speed, restano: etaSeconds)
      : size > 0 ? Formato.dimensione(size) : ""
  }
}

/// Un server FTP salvato. La password resta sul server.
public struct ServerFTP: Decodable, Equatable, Identifiable, Sendable {
  public let id: String
  public let name: String
  public let host: String
  public let port: Int
  public let user: String
  public let folder: String
  public let tls: Bool

  /// "192.168.1.10:2121/data".
  public var indirizzo: String { "\(host):\(port)\(folder)" }
}

/// Il captcha che un sito chiede; senza immagine si risolve solo in pyLoad.
public struct CaptchaScarica: Decodable, Equatable, Sendable {
  public let id: Int
  public let image: String?

  /// I byte dell'immagine, da un URL `data:image/…;base64,`.
  public var dati: Data? {
    guard let image, image.hasPrefix("data:image/"), let inizio = image.range(of: ";base64,") else {
      return nil
    }
    return Data(base64Encoded: String(image[inizio.upperBound...]))
  }
}

/// Link, archivi e invii FTP, da `GET /downloads/direct` (DL-014).
public struct StatoScarica: Decodable, Equatable, Sendable {
  public let paused: Bool
  public let speed: Double
  public let freeBytes: Double
  public let captcha: CaptchaScarica?
  public let items: [VoceScarica]
  public let transfers: [InvioScarica]
  /// nil se l'invio FTP non risponde.
  public let servers: [ServerFTP]?

  /// Quante cose si muovono: download, estrazioni e invii.
  public var inCorso: Int {
    items.filter { $0.fase.inCorso }.count + transfers.filter { $0.state.inCorso }.count
  }

  /// "1 download · 2 estrazioni · 1 invio", vuoto se è tutto fermo.
  public var riepilogo: String {
    func conta(_ n: Int, _ uno: String, _ tanti: String) -> String? {
      n > 0 ? "\(n) \(n == 1 ? uno : tanti)" : nil
    }
    return [
      conta(items.filter { $0.group.inCorso }.count, "download", "download"),
      conta(items.filter { $0.archive?.job?.state.inCorso == true }.count, "estrazione", "estrazioni"),
      conta(transfers.filter { $0.state.inCorso }.count, "invio", "invii"),
    ].compactMap { $0 }.joined(separator: " · ")
  }

  /// Ci sono download finiti da togliere dall'elenco, e niente li usa.
  public var pulibile: Bool {
    items.contains { $0.group == .done && !$0.external }
      && !items.contains { $0.archive?.job?.state.inCorso == true }
  }

  /// L'estrazione in corso di un archivio della cartella principale.
  public func estrazione(di nome: String) -> Estrazione? {
    items.first { $0.name == nome }?.archive?.job
  }
}

/// I dati di un server FTP da usare o salvare.
public struct DatiServerFTP: Encodable, Equatable, Sendable {
  public var name = ""
  public var host = ""
  public var port = 21
  public var user = ""
  /// Vuota su un server salvato: resta quella di prima.
  public var password = ""
  public var folder = ""
  public var tls = false

  public init() {}

  public init(_ server: ServerFTP) {
    name = server.name
    host = server.host
    port = server.port
    user = server.user
    folder = server.folder
    tls = server.tls
  }

  public var valido: Bool {
    !host.trimmingCharacters(in: .whitespaces).isEmpty && (1...65_535).contains(port)
  }
}

/// Un'azione di `POST /downloads/direct/actions`.
public enum AzioneScarica: Equatable, Sendable {
  case aggiungi(testo: String)
  case riprova(id: String)
  case togli(id: String)
  case pulisci
  case pausa(Bool)
  case captcha(id: Int, testo: String)
  case estrai(nome: String, password: String? = nil)
  case fermaEstrazione(nome: String)
  case elimina(id: String, nome: String, conCartella: Bool)
  case invia(percorso: String, server: String)
  /// A un server nuovo; con `salva` resta tra quelli salvati.
  case inviaNuovo(percorso: String, dati: DatiServerFTP, salva: Bool)
  case fermaInvio(id: Int)
  case riprovaInvio(id: Int, sostituisci: Bool)
  case togliInvio(id: Int)
  case salvaServer(id: String?, dati: DatiServerFTP)
  case eliminaServer(id: String)
}

extension AzioneScarica: Encodable {
  private enum Chiave: String, CodingKey {
    case action, id, text, paused, name, password, withFolder, path, serverId, server, save, replace
  }

  public func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: Chiave.self)
    func azione(_ nome: String) throws { try c.encode(nome, forKey: .action) }
    switch self {
    case .aggiungi(let testo):
      try azione("add")
      try c.encode(testo, forKey: .text)
    case .riprova(let id):
      try azione("retry")
      try c.encode(id, forKey: .id)
    case .togli(let id):
      try azione("remove")
      try c.encode(id, forKey: .id)
    case .pulisci:
      try azione("clean")
    case .pausa(let ferma):
      try azione("pause")
      try c.encode(ferma, forKey: .paused)
    case .captcha(let id, let testo):
      try azione("captcha")
      try c.encode(id, forKey: .id)
      try c.encode(testo, forKey: .text)
    case .estrai(let nome, let password):
      try azione("extract")
      try c.encode(nome, forKey: .name)
      try c.encodeIfPresent(password, forKey: .password)
    case .fermaEstrazione(let nome):
      try azione("cancelExtract")
      try c.encode(nome, forKey: .name)
    case .elimina(let id, let nome, let conCartella):
      try azione("delete")
      try c.encode(id, forKey: .id)
      try c.encode(nome, forKey: .name)
      try c.encode(conCartella, forKey: .withFolder)
    case .invia(let percorso, let server):
      try azione("send")
      try c.encode(percorso, forKey: .path)
      try c.encode(server, forKey: .serverId)
    case .inviaNuovo(let percorso, let dati, let salva):
      try azione("send")
      try c.encode(percorso, forKey: .path)
      try c.encode(dati, forKey: .server)
      try c.encode(salva, forKey: .save)
    case .fermaInvio(let id):
      try azione("cancelTransfer")
      try c.encode(id, forKey: .id)
    case .riprovaInvio(let id, let sostituisci):
      try azione("retryTransfer")
      try c.encode(id, forKey: .id)
      try c.encode(sostituisci, forKey: .replace)
    case .togliInvio(let id):
      try azione("removeTransfer")
      try c.encode(id, forKey: .id)
    case .salvaServer(let id, let dati):
      try azione("saveServer")
      try c.encodeIfPresent(id, forKey: .id)
      try c.encode(dati, forKey: .server)
    case .eliminaServer(let id):
      try azione("deleteServer")
      try c.encode(id, forKey: .id)
    }
  }
}

extension Formato {
  /// "191 MB di 303 MB · 31,0 MB/s · 4 min".
  static func trasferimento(fatti: Double, totale: Double, velocita: Double, restano: Int?) -> String {
    [
      totale > 0 ? "\(dimensione(fatti)) di \(dimensione(totale))" : dimensione(fatti),
      velocita > 0 ? Formato.velocita(velocita) : "",
      restano.map { rimanente($0) } ?? "",
    ].filter { !$0.isEmpty }.joined(separator: " · ")
  }
}

extension APIClient {
  /// `GET /downloads/direct`.
  public func statoScarica() async throws(APIError) -> StatoScarica {
    try await get("downloads/direct")
  }

  /// `POST /downloads/direct/actions`. Un rifiuto (422) porta il motivo
  /// scritto dal server.
  public func esegui(_ azione: AzioneScarica) async throws(APIError) {
    let corpo: Data
    do {
      corpo = try JSONEncoder().encode(azione)
    } catch {
      throw .rispostaInattesa(codice: nil)
    }
    let (data, http) = try await risposta("downloads/direct/actions", metodo: "POST", corpo: corpo)
    if (200..<300).contains(http.statusCode) { return }
    struct Rifiuto: Decodable { let message: String }
    if http.statusCode == 422, let rifiuto = try? JSONDecoder().decode(Rifiuto.self, from: data) {
      throw .rifiutata(rifiuto.message)
    }
    throw .stato(http.statusCode)
  }
}
