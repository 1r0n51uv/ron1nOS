import Foundation
import Testing

@testable import Ron1nKit

@Suite struct DisposizioneHomeTests {
  func w(_ id: String, _ misura: MisuraWidget) -> WidgetHome { WidgetHome(id: id, misura: misura) }

  func celle(_ d: DisposizioneHome) -> [String] { d.posti.map { "\($0.widget.id) \($0.x),\($0.y)" } }

  @Test func iQuadratiStannoAffiancatiESenzaBuchi() {
    let d = DisposizioneHome([
      w("downloads.speed", .piccolo), w("home.scenes", .medio), w("downloads.space", .piccolo),
      w("server.summary", .grande),
    ])
    // Lo spazio accanto al primo quadrato lo prende il quadrato dopo.
    #expect(
      celle(d) == ["downloads.speed 0,0", "downloads.space 2,0", "home.scenes 0,2", "server.summary 0,4"])
    #expect(d.righe == 8)
    // Riaperta, resta com'è.
    #expect(DisposizioneHome(d.widget) == d)
  }

  @Test func laPredefinitaEntraTutta() {
    let d = DisposizioneHome.predefinita
    #expect(d.widget.count == 7)
    for voce in d.widget { #expect(voce.tipo?.misure.contains(voce.misura) == true, "\(voce.id)") }
    #expect(celle(d).last == "app.links 0,8")
  }

  @Test func spostaAggiungeToglie() {
    var d = DisposizioneHome([w("home.scenes", .medio), w("home.rooms", .medio), w("app.clock", .piccolo)])
    d.sposta("app.clock", al: "home.scenes")
    #expect(d.widget.map(\.id) == ["app.clock", "home.scenes", "home.rooms"])
    d.sposta("app.clock", di: 1)
    #expect(d.widget.map(\.id) == ["home.scenes", "app.clock", "home.rooms"])
    d.sposta("app.clock", di: 9)
    d.sposta("assente", al: "home.rooms")
    d.aggiungi(w("app.clock", .piccolo))
    #expect(d.widget.count == 3)
    d.togli("home.scenes")
    #expect(celle(d) == ["app.clock 0,0", "home.rooms 0,2"])
  }

  @Test func ilDitoTrovaIlWidgetSotto() {
    let d = DisposizioneHome([
      w("app.clock", .piccolo), w("downloads.speed", .piccolo), w("home.scenes", .medio),
    ])
    let g = GeometriaHome(larghezza: 358, spazio: 12)
    #expect(g.misura(2) == 173)
    #expect(g.misura(4) == 358)
    #expect(g.cornice(d.posti[1]) == .init(x: 185, y: 0, larga: 173, alta: 173))
    #expect(g.cornice(d.posti[2]).y == 185)
    #expect(g.bersaglio(di: "app.clock", x: 300, y: 80, in: d.posti) == "downloads.speed")
    // Sopra di sé, o nello spazio tra due widget, non succede niente.
    #expect(g.bersaglio(di: "app.clock", x: 80, y: 80, in: d.posti) == nil)
    #expect(g.bersaglio(di: "app.clock", x: 179, y: 80, in: d.posti) == nil)
    // Oltre il fondo si va in coda.
    #expect(g.bersaglio(di: "app.clock", x: 80, y: 900, in: d.posti) == "home.scenes")
    #expect(g.bersaglio(di: "home.scenes", x: 80, y: 900, in: d.posti) == nil)
  }

  @Test func siCambianoMisuraEScelta() {
    var d = DisposizioneHome([w("server.metric", .piccolo)])
    #expect(d.widget[0].scelta == "cpu")
    d.cambia("server.metric", scelta: "net")
    d.cambia("server.metric", misura: .medio)
    #expect(d.widget[0].scelta == "net")
    #expect(d.widget[0].misura == .medio)
    d.cambia("server.metric", misura: .grande)
    d.cambia("server.metric", scelta: "altro")
    #expect(d.widget[0].misura == .medio)
    #expect(d.widget[0].scelta == "net")
  }

  @Test func piuDispositiviInsieme() {
    let tipo = TipoWidget.tutti.first { $0.perDispositivo }!
    let d = DisposizioneHome([
      WidgetHome(tipo, dispositivo: "light.sala"), WidgetHome(tipo, dispositivo: "switch.pc"),
      WidgetHome(tipo, dispositivo: "light.sala"), WidgetHome(id: "home.device", misura: .piccolo),
    ])
    #expect(d.widget.map(\.dispositivo) == ["light.sala", "switch.pc"])
    #expect(d.widget.allSatisfy { $0.tipo?.id == "home.device" })
    #expect(WidgetHome(id: "home.rooms:x", misura: .medio).tipo == nil)
  }

  @Test func leggeEScriveIlLayoutDelServer() async throws {
    let json = #"""
      {"device":"iphone","header":"full","updatedAt":null,"stored":true,"items":[
        {"id":"server.metric","x":2,"y":0,"w":2,"h":2,"options":{"metric":"ram"}},
        {"id":"workout.summary","x":0,"y":2,"w":4,"h":2},
        {"id":"home.device:light.sala","x":0,"y":0,"w":2,"h":2},
        {"id":"nutrition.next-meal","x":0,"y":4,"w":4,"h":2,"options":{"altro":["a"]}}]}
      """#
    let transport = TransportFinto(.risposta(200, json))
    let d = try await APIClient(transport: transport).disposizione()
    // Un widget che l'app non ha si salta.
    #expect(d.widget.map(\.id) == ["home.device:light.sala", "server.metric", "nutrition.next-meal"])
    #expect(d.widget[1].scelta == "ram")
    #expect(transport.richiesta?.url?.path == "/api/v1/dashboard/layouts/iphone")

    let salva = TransportFinto(.risposta(200, json))
    try await APIClient(transport: salva).salva(d)
    #expect(salva.richiesta?.httpMethod == "PUT")
    let atteso = #"""
      {"header":"full","items":[
        {"id":"home.device:light.sala","x":0,"y":0,"w":2,"h":2},
        {"id":"server.metric","x":2,"y":0,"w":2,"h":2,"options":{"metric":"ram"}},
        {"id":"nutrition.next-meal","x":0,"y":2,"w":4,"h":2}]}
      """#
    func dizionario(_ d: Data) throws -> NSDictionary? {
      try JSONSerialization.jsonObject(with: d) as? NSDictionary
    }
    #expect(
      try dizionario(salva.richiesta?.httpBody ?? Data()) == dizionario(Data(atteso.utf8)))
  }

  @Test func ilCatalogo() {
    #expect(Set(TipoWidget.tutti.map(\.id)).count == TipoWidget.tutti.count)
    #expect(TipoWidget.tutti.allSatisfy { !$0.misure.isEmpty && !$0.descrizione.isEmpty })
    // Ogni gruppo ha qualcosa da offrire, e ci sono tutte e tre le forme.
    #expect(Set(TipoWidget.tutti.map(\.gruppo)) == Set(TipoWidget.Gruppo.allCases))
    #expect(Set(TipoWidget.tutti.flatMap(\.misure)) == Set(MisuraWidget.allCases))
  }
}
