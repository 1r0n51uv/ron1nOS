import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Una voce del file manager (DL-012): un file o una cartella dentro la
/// cartella dei download del server.
public struct VoceFile: Decodable, Equatable, Identifiable, Sendable {
  public enum Tipo: String, Decodable, Sendable { case file, folder }

  public let name: String
  /// Dalla radice, per esempio `/Film/a.mkv`.
  public let path: String
  public let kind: Tipo
  /// Byte; 0 per le cartelle.
  public let size: Double
  public let modifiedAt: String

  public var id: String { path }
  public var eCartella: Bool { kind == .folder }

  public init(name: String, path: String, kind: Tipo, size: Double = 0, modifiedAt: String = "") {
    self.name = name
    self.path = path
    self.kind = kind
    self.size = size
    self.modifiedAt = modifiedAt
  }

  public var modificato: Date? {
    let formato = ISO8601DateFormatter()
    formato.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formato.date(from: modifiedAt) ?? ISO8601DateFormatter().date(from: modifiedAt)
  }

  /// Il simbolo SF: cartella, o per estensione video, audio, immagine,
  /// archivio, testo; altrimenti un documento generico.
  public var simbolo: String {
    if eCartella { return "folder.fill" }
    switch (name as NSString).pathExtension.lowercased() {
    case "mkv", "mp4", "avi", "mov", "m4v", "webm": return "film"
    case "mp3", "flac", "m4a", "wav", "ogg", "opus": return "music.note"
    case "jpg", "jpeg", "png", "gif", "webp", "heic": return "photo"
    case "zip", "rar", "7z", "tar", "gz", "iso": return "archivebox"
    case "txt", "nfo", "srt", "md", "log", "json", "xml", "csv": return "doc.text"
    default: return "doc"
    }
  }

  /// Un testo si può aprire e modificare: lo dice l'estensione, poi il server
  /// rifiuta i binari e i file oltre 1 MB.
  public var modificabile: Bool {
    !eCartella && size <= Double(ElencoFile.massimoTesto)
      && ["txt", "nfo", "srt", "md", "log", "json", "xml", "csv", "ini", "conf", "yaml", "yml", "sub", "ass"]
        .contains((name as NSString).pathExtension.lowercased())
  }
}

extension VoceFile {
  /// Un archivio che il server sa estrarre (INFRA-014). Di quelli divisi conta
  /// solo la prima parte.
  public var estraibile: Bool {
    guard !eCartella else { return false }
    let nome = name.lowercased()
    if let parte = nome.range(of: #"\.part\d+\.rar$"#, options: .regularExpression) {
      return nome[parte].range(of: #"^\.part0*1\.rar$"#, options: .regularExpression) != nil
    }
    return nome.range(
      of: #".\.(rar|(7z|zip)(\.001)?|tar(\.(gz|bz2|xz|zst))?|tgz|tbz2?|txz|tzst)$"#,
      options: .regularExpression) != nil
  }
}

/// Le voci scelte nel file manager, per spostarle o eliminarle insieme.
public struct SelezioneFile: Equatable, Sendable {
  public private(set) var percorsi: Set<String> = []

  public init() {}

  public var vuota: Bool { percorsi.isEmpty }

  public func contiene(_ voce: VoceFile) -> Bool { percorsi.contains(voce.path) }

  public mutating func alterna(_ voce: VoceFile) {
    if percorsi.remove(voce.path) == nil { percorsi.insert(voce.path) }
  }

  /// Sceglie tutto, o niente se era già tutto scelto.
  public mutating func alterna(tutte voci: [VoceFile]) {
    let tutte = Set(voci.map(\.path))
    percorsi = percorsi == tutte ? [] : tutte
  }

  /// Dopo un aggiornamento restano solo le voci che ci sono ancora.
  public mutating func tieni(_ voci: [VoceFile]) { percorsi.formIntersection(voci.map(\.path)) }

  public mutating func svuota() { percorsi = [] }

  /// Le voci scelte, nell'ordine dell'elenco.
  public func scelte(in voci: [VoceFile]) -> [VoceFile] { voci.filter(contiene) }

  /// "3 scelti", "1 scelto", "Scegli".
  public var titolo: String {
    switch percorsi.count {
    case 0: "Scegli"
    case 1: "1 scelto"
    case let n: "\(n) scelti"
    }
  }
}

/// Il contenuto di una cartella, da `GET /downloads/files`.
public struct ElencoFile: Decodable, Equatable, Sendable {
  public static let massimoTesto = 1024 * 1024

  public let path: String
  public let entries: [VoceFile]
}

/// Un file di testo, da `GET /downloads/files/content`.
public struct TestoFile: Decodable, Equatable, Sendable {
  public let path: String
  public let content: String
  public let size: Double
  public let modifiedAt: String
}

/// Un link di download diretto, da `POST /downloads/files/link` (DL-013).
public struct LinkFile: Decodable, Equatable, Sendable {
  public let url: URL
  public let expiresAt: String

  public var scadenza: Date? {
    let formato = ISO8601DateFormatter()
    formato.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formato.date(from: expiresAt) ?? ISO8601DateFormatter().date(from: expiresAt)
  }
}

/// Quanto vale un link di download diretto.
public enum DurataLink: Int, CaseIterable, Sendable {
  case unOra = 3600
  case unGiorno = 86400
  case unaSettimana = 604_800
  case unMese = 2_592_000

  public var titolo: String {
    switch self {
    case .unOra: "1 ora"
    case .unGiorno: "24 ore"
    case .unaSettimana: "7 giorni"
    case .unMese: "30 giorni"
    }
  }
}

/// Percorsi del file manager: la radice è `/`.
public enum PercorsoFile {
  public static let radice = "/"

  /// La cartella che contiene; nil per la radice.
  public static func genitore(_ path: String) -> String? {
    let parti = componenti(path)
    guard !parti.isEmpty else { return nil }
    return "/" + parti.dropLast().joined(separator: "/")
  }

  /// I nomi dalla radice, senza vuoti: `/a/b` → `["a", "b"]`.
  public static func componenti(_ path: String) -> [String] {
    path.split(separator: "/").map(String.init)
  }

  /// Il percorso di un nome dentro una cartella.
  public static func unisci(_ cartella: String, _ nome: String) -> String {
    cartella == radice ? "/\(nome)" : "\(cartella)/\(nome)"
  }

  /// Il nome di una voce, o "Download" per la radice.
  public static func nome(_ path: String) -> String {
    componenti(path).last ?? "Download"
  }

  /// Le cartelle da cui si arriva a `path`, dalla radice, con il loro
  /// percorso: la briciola di pane.
  public static func briciole(_ path: String) -> [(nome: String, path: String)] {
    var corrente = radice
    var risultato = [(nome: "Download", path: radice)]
    for parte in componenti(path) {
      corrente = unisci(corrente, parte)
      risultato.append((nome: parte, path: corrente))
    }
    return risultato
  }

  /// Un nome valido per una voce: non vuoto, senza barre, né `.` né `..`.
  public static func nomeValido(_ nome: String) -> Bool {
    let pulito = nome.trimmingCharacters(in: .whitespacesAndNewlines)
    return !pulito.isEmpty && pulito.count <= 255 && !pulito.contains("/") && pulito != "." && pulito != ".."
  }
}

extension APIClient {
  /// `GET /downloads/files`.
  public func elenco(cartella: String = PercorsoFile.radice) async throws(APIError) -> ElencoFile {
    try await get("downloads/files", query: [URLQueryItem(name: "path", value: cartella)])
  }

  /// `GET /downloads/files/content`.
  public func testo(file path: String) async throws(APIError) -> TestoFile {
    try await get("downloads/files/content", query: [URLQueryItem(name: "path", value: path)])
  }

  /// `PUT /downloads/files/content`.
  public func salva(testo: String, in path: String) async throws(APIError) {
    _ = try await dati(
      "downloads/files/content", metodo: "PUT", corpo: json(["path": path, "content": testo]))
  }

  /// `POST /downloads/files`: un file nuovo e vuoto; 409 se c'è già.
  @discardableResult
  public func creaFile(_ nome: String, in cartella: String) async throws(APIError) -> VoceFile {
    try await invia("POST", "downloads/files", corpo: ["path": cartella, "name": nome])
  }

  /// `POST /downloads/files/folders`.
  @discardableResult
  public func creaCartella(_ nome: String, in cartella: String) async throws(APIError) -> VoceFile {
    try await invia("POST", "downloads/files/folders", corpo: ["path": cartella, "name": nome])
  }

  /// `POST /downloads/files/move`: rinomina (`nome`), sposta (`cartella`) o
  /// tutte e due.
  @discardableResult
  public func sposta(_ path: String, in cartella: String? = nil, nome: String? = nil)
    async throws(APIError) -> VoceFile
  {
    var corpo = ["path": path]
    if let cartella { corpo["to"] = cartella }
    if let nome { corpo["name"] = nome }
    return try await invia("POST", "downloads/files/move", corpo: corpo)
  }

  /// `DELETE /downloads/files`: un file, o una cartella con il suo contenuto.
  public func elimina(file path: String) async throws(APIError) {
    _ = try await dati("downloads/files", query: [URLQueryItem(name: "path", value: path)], metodo: "DELETE")
  }

  /// `POST /downloads/files/link`.
  public func link(file path: String, durata: DurataLink = .unGiorno) async throws(APIError) -> LinkFile {
    struct Corpo: Encodable, Sendable {
      let path: String
      let ttlSeconds: Int
    }
    return try await invia(
      "POST", "downloads/files/link", corpo: Corpo(path: path, ttlSeconds: durata.rawValue))
  }

  /// La richiesta di `GET /downloads/files/download`, con gli header di
  /// Access e della sessione: la esegue chi scarica in un file.
  public func richiestaScarico(file path: String) -> URLRequest {
    var url = baseURL
    for parte in ["downloads", "files", "download"] { url = url.appending(component: parte) }
    url.append(queryItems: [URLQueryItem(name: "path", value: path)])
    if var parti = URLComponents(url: url, resolvingAgainstBaseURL: false),
      let codificata = parti.percentEncodedQuery
    {
      parti.percentEncodedQuery = codificata.replacingOccurrences(of: "+", with: "%2B")
      url = parti.url ?? url
    }
    var request = URLRequest(url: url)
    for (nome, valore) in (credenziali?.header ?? [:]).merging(
      sessione?.header ?? [:], uniquingKeysWith: { $1 })
    {
      request.setValue(valore, forHTTPHeaderField: nome)
    }
    return request
  }

  private func json(_ corpo: [String: String]) throws(APIError) -> Data {
    do {
      return try JSONEncoder().encode(corpo)
    } catch {
      throw .rispostaInattesa(codice: nil)
    }
  }
}
