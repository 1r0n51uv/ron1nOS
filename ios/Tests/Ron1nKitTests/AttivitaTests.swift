import Foundation
import Testing

@testable import Ron1nKit

@Suite struct AttivitaTests {
  func voce(_ id: String, _ gruppo: String, _ percento: String = "null", archivio: String = "null") -> String
  {
    #"""
    {"id":"\#(id)","name":"\#(id).zip","site":"s","group":"\#(gruppo)","status":"Cerca i file","detail":null,
     "size":100,"percent":\#(percento),"downloaded":1,"speed":18400000,"etaSeconds":120,"external":false,
     "archive":\#(archivio)}
    """#
  }

  func estrazione(_ stato: String) -> String {
    #"{"folder":"x","extracted":false,"job":{"state":"\#(stato)","percent":45,"error":null,"needsPassword":false}}"#
  }

  func invio(_ id: Int, _ stato: String) -> String {
    #"""
    {"id":\#(id),"name":"gioco","server":"data-pkgs","state":"\#(stato)","error":null,"conflict":false,
     "file":"x","size":100,"sent":63,"percent":63,"speed":31000000,"etaSeconds":null}
    """#
  }

  func scarica(_ voci: [String], _ invii: [String]) throws -> StatoScarica {
    let json = #"""
      {"paused":false,"speed":0,"freeBytes":1,"captcha":null,"servers":null,
       "items":[\#(voci.joined(separator: ","))],"transfers":[\#(invii.joined(separator: ","))]}
      """#
    return try JSONDecoder().decode(StatoScarica.self, from: Data(json.utf8))
  }

  @Test func mostraTuttoQuelloCheSiMuove() throws {
    let torrent = Download(
      downloadSpeed: 1,
      torrents: [
        Torrent(
          hash: "h", name: "linux.iso", progress: 0.42, state: .downloading, etaSeconds: 600,
          downloadSpeed: 2_400_000),
        Torrent(hash: "s", name: "in seed", progress: 1, state: .seeding),
      ])
    let stato = try scarica(
      [
        voce("a", "active", "60"), voce("b", "waiting"), voce("c", "error"),
        voce("d", "done", archivio: estrazione("active")), voce("e", "done", archivio: estrazione("waiting")),
        voce("f", "active"),
      ],
      [invio(1, "active"), invio(2, "waiting"), invio(3, "done")])
    let tutte = Attivita.inCorso(torrent: torrent, scarica: stato)
    #expect(tutte.map(\.id) == ["torrent-h", "link-a", "estrazione-d", "link-f", "ftp-1"])
    #expect(tutte.map(\.genere) == [.torrent, .link, .estrazione, .link, .ftp])
    #expect(tutte.map(\.avanzamento) == [0.42, 0.6, 0.45, 0, 0.63])
    #expect(
      tutte.map(\.dettaglio) == [
        "42% · 2,4 MB/s · 10 min", "60% · 18,4 MB/s · 2 min", "45%", "Cerca i file", "63% · 31,0 MB/s",
      ])
    #expect(tutte.map(\.modulo) == [.torrent, .file, .file, .file, .file])
    #expect(tutte.last?.etichetta == "FTP · data-pkgs")
  }

  @Test func senzaNienteDiAttivoEVuota() throws {
    #expect(Attivita.inCorso(torrent: nil, scarica: nil).isEmpty)
    #expect(Attivita.inCorso(torrent: nil, scarica: try scarica([voce("b", "waiting")], [])).isEmpty)
  }
}
