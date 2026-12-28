import Foundation
import Testing

@testable import Ron1nKit

@Suite struct CasaTests {
  func dispositivo(
    _ id: String, _ nome: String, _ tipo: String, _ stato: String, acceso: Bool, stanza: String? = "Sala",
    risponde: Bool = true, dorme: Bool = false, percento: Int? = nil, watt: Int? = nil
  ) -> String {
    func n(_ v: Int?) -> String { v.map(String.init) ?? "null" }
    return #"""
      {"id":"\#(id)","name":"\#(nome)","room":\#(stanza.map { "\"\($0)\"" } ?? "null"),"kind":"\#(tipo)",
       "state":"\#(stato)","on":\#(acceso),"reachable":\#(risponde),"asleep":\#(dorme),"percent":\#(n(percento)),
       "watts":\#(n(watt)),"confirm":false,
       "light":\#(tipo == "light" ? #"{"tints":["warm","blue"],"tint":"warm"}"# : "null")}
      """#
  }

  func casa(_ dispositivi: [String]) throws -> StatoCasa {
    let json = #"""
      {"scenes":[{"id":"scene.notte","name":"Notte","devices":["Luce"]}],
       "devices":[\#(dispositivi.joined(separator: ","))],
       "players":[{"id":"media_player.a","name":"Cassa","title":"Brano","subtitle":null,"playing":true,
         "volume":30,"can":{"pause":true,"next":true,"previous":false,"volume":true}}],
       "console":{"name":"Console","reachable":true,"on":false,"game":null,"level":12,"progress":50,
         "trophies":{"platinum":1,"gold":2,"silver":3,"bronze":4}},
       "weather":{"condition":"rainy","temperature":8,"min":2,"max":9,
         "hours":[{"at":"2026-12-28T11:00:00.000Z","condition":"sunny","temperature":9}]},
       "automations":[{"id":"automation.sera","name":"Sera","active":true,"reachable":true,
         "lastRun":"2026-12-27T17:00:00+00:00"}],
       "energy":{"todayKwh":1.5,"hours":[0,0.1,0.2]}}
      """#
    return try JSONDecoder().decode(StatoCasa.self, from: Data(json.utf8))
  }

  @Test func leggeLaCasa() throws {
    let c = try casa([dispositivo("light.a", "Luce", "light", "on", acceso: true, percento: 40)])
    #expect(c.scenes[0].simbolo == "moon.stars.fill")
    #expect(c.devices[0].light?.tint == .warm)
    #expect(c.console?.descrizione == "Spenta o a riposo")
    #expect(c.weather?.descrizione == "Pioggia")
    #expect(c.weather?.estremi == "Min 2° · Max 9°")
    #expect(c.weather?.hours[0].data != nil)
    #expect(c.automations[0].ultima != nil)
    #expect(c.energy?.testo == "1,50 kWh")
    #expect(c.energy?.barre == [0, 0.5, 1])
  }

  @Test func iTestiDeiDispositivi() throws {
    let c = try casa([
      dispositivo("light.a", "Luce", "light", "on", acceso: true, percento: 40),
      dispositivo("switch.b", "PC", "plug", "on", acceso: true, watt: 82),
      dispositivo("light.c", "Scala", "light", "off", acceso: false, percento: 40),
      dispositivo("media_player.d", "TV", "tv", "unavailable", acceso: false, risponde: false, dorme: true),
      dispositivo("light.e", "Balcone", "light", "unavailable", acceso: false, risponde: false),
      dispositivo("vacuum.f", "Robot", "robot", "docked", acceso: false, percento: 90),
    ])
    #expect(
      c.devices.map(\.descrizione) == [
        "Accesa · 40%", "Accesa · 82 W", "Spenta", "Spenta", "Non risponde", "Alla base · 90%",
      ])
    #expect(c.riassunto == "1 luce e 1 presa accese")
    #expect(c.adesso.map(\.name) == ["Luce", "PC", "Balcone"])
    #expect(c.robot?.name == "Robot")
    #expect(c.dispositivo("switch.b")?.name == "PC")
  }

  @Test func leStanze() throws {
    let c = try casa([
      dispositivo("light.a", "Luce", "light", "on", acceso: true),
      dispositivo("light.b", "Lampada", "light", "on", acceso: true),
      dispositivo("light.c", "Banco", "light", "off", acceso: false, stanza: "Cucina"),
      dispositivo("light.d", "Giardino", "light", "unavailable", acceso: false, stanza: nil, risponde: false),
    ])
    #expect(c.stanze.map(\.nome) == ["Sala", "Cucina", "Altro"])
    #expect(c.stanze.map(\.testo) == ["2 luci", "Tutto spento", "Giardino non risponde"])
    #expect(c.stanze.map(\.accesa) == [true, false, false])
    #expect(c.stanze[2].problema)
    #expect(try casa([]).riassunto == "Tutto spento")
  }

  @Test func iComandi() async throws {
    let attesi: [(AzioneCasa, String)] = [
      (.accendi("light.a", true), #"{"action":"switch","id":"light.a","on":true}"#),
      (.luminosita("light.a", 0), #"{"action":"light","id":"light.a","percent":1}"#),
      (.tinta("light.a", .violet), #"{"action":"light","id":"light.a","tint":"violet"}"#),
      (.robot("vacuum.r", .dock), #"{"action":"robot","id":"vacuum.r","command":"dock"}"#),
      (.lettore("media_player.a", .next), #"{"action":"player","id":"media_player.a","command":"next"}"#),
      (
        .volume("media_player.a", 130),
        #"{"action":"player","id":"media_player.a","command":"volume","volume":100}"#
      ),
      (.scena("scene.notte"), #"{"action":"scene","id":"scene.notte"}"#),
      (
        .automazione("automation.a", attiva: false),
        #"{"action":"automation","id":"automation.a","active":false}"#
      ),
    ]
    for (azione, json) in attesi {
      let transport = TransportFinto(.risposta(204, ""))
      try await APIClient(transport: transport).esegui(azione)
      #expect(transport.richiesta?.url?.path == "/api/v1/home/actions")
      let inviato = try JSONSerialization.jsonObject(with: transport.richiesta?.httpBody ?? Data())
      let atteso = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary
      #expect(inviato as? NSDictionary == atteso, "\(azione)")
    }
  }

  @Test func leTinteHannoUnNome() {
    #expect(TintaLuce.allCases.allSatisfy { !$0.nome.isEmpty })
  }
}
