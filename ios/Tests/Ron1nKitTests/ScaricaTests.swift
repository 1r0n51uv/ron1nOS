import Foundation
import Testing

@testable import Ron1nKit

@Suite struct ScaricaTests {
  let statoJSON = #"""
    {"paused":false,"speed":18400000,"freeBytes":283000000000,
     "captcha":{"id":7,"image":"data:image/png;base64,AQID"},
     "items":[
      {"id":"1","name":"a.mkv","site":"s.example","group":"active","status":"Scarica","detail":null,
       "size":4800000000,"percent":60,"downloaded":2900000000,"speed":18400000,"etaSeconds":120,
       "external":false,"archive":null},
      {"id":"2","name":"b.zip","site":"s.example","group":"done","status":"Completato","detail":null,
       "size":9000,"percent":null,"downloaded":null,"speed":null,"etaSeconds":null,"external":false,
       "archive":{"folder":"b","extracted":false,
        "job":{"state":"active","percent":45,"error":null,"needsPassword":false}}},
      {"id":"3","name":"c.7z","site":"","group":"done","status":"Completato","detail":null,
       "size":9000,"percent":null,"downloaded":null,"speed":null,"etaSeconds":null,"external":false,
       "archive":{"folder":"c","extracted":true,"job":null}},
      {"id":"archivio:d.rar","name":"d.rar","site":"","group":"done","status":"Nella cartella","detail":null,
       "size":5000,"percent":null,"downloaded":null,"speed":null,"etaSeconds":null,"external":true,
       "archive":{"folder":"d","extracted":false,
        "job":{"state":"error","percent":0,"error":"Serve la password","needsPassword":true}}},
      {"id":"5","name":"e","site":"","group":"nuovo","status":"Boh","detail":null,"size":0,"percent":null,
       "downloaded":null,"speed":null,"etaSeconds":null,"external":false,"archive":null}],
     "transfers":[
      {"id":4,"name":"b","server":"data-pkgs","state":"active","error":null,"conflict":false,"file":"x",
       "size":303000000,"sent":191000000,"percent":63,"speed":31000000,"etaSeconds":240},
      {"id":3,"name":"z","server":"data-pkgs","state":"error","error":"C'è già","conflict":true,"file":"",
       "size":10,"sent":0,"percent":0,"speed":0,"etaSeconds":null}],
     "servers":[{"id":"a1","name":"data-pkgs","host":"192.0.2.1","port":2121,"user":"",
      "folder":"/data/pkgs","tls":false}]}
    """#

  func stato() async throws -> (StatoScarica, TransportFinto) {
    let transport = TransportFinto(.risposta(200, statoJSON))
    return (try await APIClient(transport: transport).statoScarica(), transport)
  }

  @Test func legge() async throws {
    let (stato, transport) = try await stato()
    #expect(transport.richiesta?.url?.path == "/api/v1/downloads/direct")
    #expect(stato.captcha?.dati == Data([1, 2, 3]))
    #expect(stato.servers?.first?.indirizzo == "192.0.2.1:2121/data/pkgs")
    #expect(stato.items[4].group == .waiting)
  }

  @Test func iTestiDelleVoci() async throws {
    let voci = try await stato().0.items
    #expect(voci[0].titoloStato == "Scarica · 60%")
    #expect(voci[0].dettagli == "2,9 GB di 4,8 GB · 18,4 MB/s · 2 min")
    #expect(voci[0].avanzamento == 0.6)
    #expect(voci[1].titoloStato == "Estrae · 45%")
    #expect(voci[1].avanzamento == 0.45)
    #expect(voci[1].dettagli == "s.example · 9 KB")
    #expect(voci[2].titoloStato == "Estratto in c")
    #expect(voci[3].titoloStato == "Serve la password")
    #expect(voci[3].avanzamento == nil)
  }

  @Test func siEstraeSoloQuelloCheSiPuo() async throws {
    let voci = try await stato().0.items
    #expect(voci.map(\.estraibile) == [false, false, false, true, false])
    #expect(voci[1].percorso == "/b.zip")
    #expect(voci[2].percorso == "/c")
  }

  @Test func ilRiepilogo() async throws {
    let stato = try await stato().0
    #expect(stato.inCorso == 4)
    #expect(stato.riepilogo == "2 download · 1 estrazione · 1 invio")
    #expect(!stato.pulibile)
    #expect(stato.estrazione(di: "b.zip")?.percent == 45)
    #expect(stato.estrazione(di: "altro") == nil)
  }

  @Test func iTestiDegliInvii() async throws {
    let invii = try await stato().0.transfers
    #expect(invii[0].titoloStato == "Invia a data-pkgs · 63%")
    #expect(invii[0].dettagli == "191 MB di 303 MB · 31,0 MB/s · 4 min")
    #expect(invii[1].titoloStato == "C'è già")
  }

  // MARK: - azioni

  func corpo(_ azione: AzioneScarica) async throws -> [String: Any] {
    let transport = TransportFinto(.risposta(204, ""))
    try await APIClient(transport: transport).esegui(azione)
    #expect(transport.richiesta?.httpMethod == "POST")
    #expect(transport.richiesta?.url?.path == "/api/v1/downloads/direct/actions")
    let json = try JSONSerialization.jsonObject(with: transport.richiesta?.httpBody ?? Data())
    return json as? [String: Any] ?? [:]
  }

  @Test func leAzioniSemplici() async throws {
    let attese: [(AzioneScarica, String)] = [
      (.aggiungi(testo: "https://a"), #"{"action":"add","text":"https://a"}"#),
      (.riprova(id: "1"), #"{"action":"retry","id":"1"}"#),
      (.togli(id: "1"), #"{"action":"remove","id":"1"}"#),
      (.pulisci, #"{"action":"clean"}"#),
      (.pausa(true), #"{"action":"pause","paused":true}"#),
      (.captcha(id: 7, testo: "x"), #"{"action":"captcha","id":7,"text":"x"}"#),
      (.estrai(nome: "b.zip"), #"{"action":"extract","name":"b.zip"}"#),
      (.estrai(nome: "b.zip", password: "p"), #"{"action":"extract","name":"b.zip","password":"p"}"#),
      (.fermaEstrazione(nome: "b.zip"), #"{"action":"cancelExtract","name":"b.zip"}"#),
      (
        .elimina(id: "2", nome: "b.zip", conCartella: true),
        #"{"action":"delete","id":"2","name":"b.zip","withFolder":true}"#
      ),
      (.invia(percorso: "/b", server: "a1"), #"{"action":"send","path":"/b","serverId":"a1"}"#),
      (.fermaInvio(id: 4), #"{"action":"cancelTransfer","id":4}"#),
      (.riprovaInvio(id: 4, sostituisci: true), #"{"action":"retryTransfer","id":4,"replace":true}"#),
      (.togliInvio(id: 4), #"{"action":"removeTransfer","id":4}"#),
      (.eliminaServer(id: "a1"), #"{"action":"deleteServer","id":"a1"}"#),
    ]
    for (azione, json) in attese {
      let atteso = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? NSDictionary
      let inviato = try await corpo(azione) as NSDictionary
      #expect(inviato == atteso, "\(azione)")
    }
  }

  @Test func iServer() async throws {
    let salvato = try await stato().0.servers!.first!
    var dati = DatiServerFTP(salvato)
    dati.password = "p"
    let nuovo = try await corpo(.inviaNuovo(percorso: "/b", dati: dati, salva: true))
    #expect(nuovo["save"] as? Bool == true)
    let server = nuovo["server"] as? [String: Any]
    #expect(server?["host"] as? String == "192.0.2.1")
    #expect(server?["port"] as? Int == 2121)
    #expect(server?["password"] as? String == "p")
    let modificato = try await corpo(.salvaServer(id: "a1", dati: dati))
    #expect(modificato["id"] as? String == "a1")
    #expect(try await corpo(.salvaServer(id: nil, dati: dati))["id"] == nil)

    #expect(dati.valido)
    dati.port = 70_000
    #expect(!dati.valido)
    #expect(!DatiServerFTP().valido)
  }

  @Test func unRifiutoDicePerche() async throws {
    let transport = TransportFinto(
      .risposta(422, #"{"error":"direct_rejected","message":"Lo sto già inviando"}"#))
    await #expect(throws: APIError.rifiutata("Lo sto già inviando")) {
      try await APIClient(transport: transport).esegui(.pulisci)
    }
    #expect(APIError.rifiutata("Lo sto già inviando").titolo == "Lo sto già inviando")
    let spento = TransportFinto(.risposta(503, "{}"))
    await #expect(throws: APIError.stato(503)) {
      try await APIClient(transport: spento).esegui(.pulisci)
    }
  }
}
