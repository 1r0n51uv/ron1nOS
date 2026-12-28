import Foundation

/// Qualcosa che si muove adesso, nella card In corso della Home (IOS-027): un
/// torrent, un download da link, un'estrazione o un invio FTP.
public struct Attivita: Equatable, Identifiable, Sendable {
  public enum Genere: Equatable, Sendable { case torrent, link, estrazione, ftp }

  public let id: String
  public let genere: Genere
  public let nome: String
  /// Da 0 a 1.
  public let avanzamento: Double
  /// "42% · 2,4 MB/s · 10 min".
  public let dettaglio: String

  /// Il simbolo SF: giù per i download, su per gli invii.
  public var simbolo: String {
    switch genere {
    case .torrent: "arrow.down"
    case .link: "link"
    case .estrazione: "archivebox.fill"
    case .ftp: "arrow.up"
    }
  }

  /// Il modulo in cui si apre, che ne dà anche la tinta.
  public var modulo: Modulo { genere == .torrent ? .torrent : .file }

  /// "Torrent", "Link", "Estrazione" o il server a cui si invia.
  public let etichetta: String

  /// Quante mostrarne per intero nella Home.
  public static let visibili = 5

  /// Quello che si muove, dai torrent agli invii. Chi è solo in coda non c'è.
  public static func inCorso(torrent: Download?, scarica: StatoScarica?) -> [Attivita] {
    let torrent = (torrent?.attivi ?? []).map {
      Attivita(
        id: "torrent-\($0.hash)", genere: .torrent, nome: $0.name, avanzamento: $0.progress,
        dettaglio: $0.dettaglio, etichetta: "Torrent")
    }
    let voci = (scarica?.items ?? []).compactMap { voce -> Attivita? in
      if let lavoro = voce.archive?.job {
        guard lavoro.state == .active else { return nil }
        return Attivita(
          id: "estrazione-\(voce.id)", genere: .estrazione, nome: voce.name,
          avanzamento: Double(lavoro.percent) / 100, dettaglio: "\(lavoro.percent)%", etichetta: "Estrazione")
      }
      guard voce.group == .active else { return nil }
      return Attivita(
        id: "link-\(voce.id)", genere: .link, nome: voce.name, avanzamento: Double(voce.percent ?? 0) / 100,
        dettaglio: riga(voce.percent, voce.speed, voce.etaSeconds) ?? voce.status, etichetta: "Link")
    }
    let invii = (scarica?.transfers ?? []).filter { $0.state == .active }.map {
      Attivita(
        id: "ftp-\($0.id)", genere: .ftp, nome: $0.name, avanzamento: Double($0.percent) / 100,
        dettaglio: riga($0.percent, $0.speed, $0.etaSeconds) ?? "", etichetta: "FTP · \($0.server)")
    }
    return torrent + voci + invii
  }

  private static func riga(_ percento: Int?, _ velocita: Double?, _ restano: Int?) -> String? {
    guard let percento else { return nil }
    return [
      "\(percento)%", velocita.flatMap { $0 > 0 ? Formato.velocita($0) : nil },
      restano.map { Formato.rimanente($0) },
    ].compactMap { $0 }.joined(separator: " · ")
  }
}
