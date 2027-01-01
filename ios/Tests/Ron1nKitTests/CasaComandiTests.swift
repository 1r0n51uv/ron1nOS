import Foundation
import Testing

@testable import Ron1nKit

@Suite struct CasaComandiTests {
  func leggi<T: Decodable>(_ json: String) throws -> T {
    try JSONDecoder().decode(T.self, from: Data(json.utf8))
  }

  @Test func leggeIDispositiviNuovi() throws {
    let c: StatoCasa = try leggi(
      #"""
      {"scenes":[],"weather":null,"automations":[],"energy":null,
       "devices":[{"id":"media_player.tv","name":"TV","room":null,"kind":"tv","state":"unavailable","on":false,
         "reachable":false,"asleep":true,"percent":null,"watts":null,"confirm":false,
         "wake":"script.accendi_tv","light":null}],
       "players":[{"id":"media_player.tv","name":"TV","title":"Serie","subtitle":"S1 E2","playing":true,
         "volume":null,"can":{"pause":true,"next":false,"previous":false,"volume":false},
         "remote":"remote.tv","position":{"seconds":60,"duration":3000,"at":"2027-01-01T10:00:00.000Z"}}],
       "robots":[{"id":"vacuum.r","routines":[
           {"id":"button.a","name":"Studio asp","room":"Studio","job":"Aspira","ready":false},
           {"id":"button.b","name":"Tutto","room":null,"job":null,"ready":false},
           {"id":"button.c","name":"Studio lav","room":"Studio","job":"Lava","ready":false}],
         "settings":[{"id":"vacuum.r","name":"Aspirazione","options":[{"value":"max","name":"Massima"}],
           "value":"max"}],
         "base":[{"id":"switch.b","name":"Svuota","running":false,"ready":true}],
         "alerts":["Acqua finita"],"locate":true,
         "switches":[{"id":"switch.n","name":"Non disturbare","on":null}],
         "volume":{"id":"number.v","value":60}}],
       "console":{"name":"PS5","reachable":true,"on":true,"game":"Zeta","level":null,"progress":null,
         "trophies":null,"since":"2027-01-01T10:00:00+00:00",
         "stats":{"temperature":58,"watts":74,"fps":60,"fan":32,"freeGb":412},
         "trophy":{"name":"Primo passo","grade":"argento"},
         "games":{"id":"select.g","ready":false,"options":[{"value":"Zeta (X1)","name":"Zeta"}]},
         "light":{"id":"select.l","name":"Luce","options":[],"value":null},
         "wake":null,"rest":"button.r","off":"button.o"},
       "pc":{"state":"off","minutes":7300,"games":[{"title":"Gioco","minutes":7200,"last":null}],
         "wake":"script.accendi_pc","off":null}}
      """#)
    #expect(c.devices[0].comandabile)
    let robot = try #require(c.comandi("vacuum.r"))
    #expect(robot.pulizie.map(\.stanza) == ["Studio", nil])
    #expect(robot.pulizie[0].routine.map(\.job) == ["Aspira", "Lava"])
    #expect(robot.senzaCloud)
    #expect(robot.settings[0].adesso == "Massima")
    #expect(c.comandi("vacuum.altro") == nil)

    let console = try #require(c.console)
    #expect(console.haComandi)
    #expect(console.stats?.righe.map(\.valore) == ["58°", "74 W", "60 fps", "32%", "412 GB"])
    #expect(console.light?.adesso == "Scegli")
    let dieci = try #require(DataISO.leggi("2027-01-01T10:00:00Z"))
    #expect(console.descrizione(dieci.addingTimeInterval(5400)) == "In gioco da 1,5 h")
    #expect(console.descrizione(dieci.addingTimeInterval(30)) == "In gioco")
    #expect(c.pc?.descrizione == "Spento")

    let tempo = try #require(c.players[0].position)
    #expect(tempo.secondi(dieci.addingTimeInterval(30), scorre: true) == 90)
    #expect(tempo.secondi(dieci.addingTimeInterval(30), scorre: false) == 60)
    #expect(tempo.secondi(dieci.addingTimeInterval(9000), scorre: true) == 180)
  }

  @Test func unServerDiPrimaVaBeneLoStesso() throws {
    let c: StatoCasa = try leggi(
      #"""
      {"scenes":[],"devices":[],"players":[],"weather":null,"automations":[],"energy":null,
       "console":{"name":"PS5","reachable":true,"on":false,"game":null,"level":null,"progress":null,
         "trophies":null}}
      """#)
    #expect(c.comandi("vacuum.r") == nil)
    #expect(c.pc == nil)
    #expect(c.console?.haComandi == false)
  }

  @Test func iComandiNuovi() throws {
    let attesi: [(AzioneCasa, String)] = [
      (.robot("vacuum.r", .locate), #"{"action":"robot","id":"vacuum.r","command":"locate"}"#),
      (.voceRobot("vacuum.r", 110), #"{"action":"robot","id":"vacuum.r","command":"volume","volume":100}"#),
      (
        .lettore("media_player.a", .alza), #"{"action":"player","id":"media_player.a","command":"volume_up"}"#
      ),
      (.premi("button.a"), #"{"action":"press","id":"button.a"}"#),
      (.scegli("select.a", "max"), #"{"action":"select","id":"select.a","value":"max"}"#),
      (.gioco("select.g", "Zeta (X1)"), #"{"action":"game","id":"select.g","value":"Zeta (X1)"}"#),
    ]
    for (azione, json) in attesi {
      let inviato = try JSONSerialization.jsonObject(with: JSONEncoder().encode(azione)) as? NSDictionary
      let atteso = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary
      #expect(inviato == atteso, "\(azione)")
    }
  }

  @Test func iTastiNonSiAspettano() {
    #expect(!AzioneCasa.lettore("a", .forward).siVede)
    #expect(!AzioneCasa.robot("a", .locate).siVede)
    #expect(AzioneCasa.lettore("a", .pause).siVede)
    #expect(AzioneCasa.premi("a").siVede)
  }

  @Test func iTempi() {
    #expect(
      [0, 45, 60, 65, 90, 599, 7200].map { Formato.ore(minuti: $0) } == [
        nil, "45 min", "1 h", "1 h", "1,5 h", "9,9 h", "120 h",
      ])
    #expect([5, 245, 3727].map { TempoCasa.orologio($0) } == ["0:05", "4:05", "1:02:07"])
  }
}
