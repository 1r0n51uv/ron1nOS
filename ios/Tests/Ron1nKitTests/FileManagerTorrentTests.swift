import Foundation
import Testing

@testable import Ron1nKit

@Suite struct FileManagerTorrentTests {
  let elencoJSON = #"""
    {"path":"/Film","entries":[
      {"name":"Serie","path":"/Film/Serie","kind":"folder","size":0,"modifiedAt":"2026-11-30T10:00:00.000Z"},
      {"name":"a b+c.mkv","path":"/Film/a b+c.mkv","kind":"file","size":1500,"modifiedAt":"2026-11-30T10:00:00.000Z"}]}
    """#

  func client(_ transport: TransportFinto) -> APIClient { APIClient(transport: transport) }

  // MARK: - percorsi

  @Test func genitoreEComponenti() {
    #expect(PercorsoFile.genitore("/Film/Serie") == "/Film")
    #expect(PercorsoFile.genitore("/Film") == "/")
    #expect(PercorsoFile.genitore("/") == nil)
    #expect(PercorsoFile.componenti("/a/b/") == ["a", "b"])
    #expect(PercorsoFile.unisci("/", "a") == "/a")
    #expect(PercorsoFile.unisci("/a", "b") == "/a/b")
    #expect(PercorsoFile.nome("/") == "Download")
    #expect(PercorsoFile.nome("/a/b.txt") == "b.txt")
  }

  @Test func briciole() {
    let voci = PercorsoFile.briciole("/Film/Serie")
    #expect(voci.map(\.nome) == ["Download", "Film", "Serie"])
    #expect(voci.map(\.path) == ["/", "/Film", "/Film/Serie"])
    #expect(PercorsoFile.briciole("/").count == 1)
  }

  @Test(arguments: [
    ("ok.txt", true), ("", false), ("   ", false), ("a/b", false), (".", false), ("..", false),
  ])
  func nomiValidi(nome: String, valido: Bool) {
    #expect(PercorsoFile.nomeValido(nome) == valido)
  }

  // MARK: - voci

  @Test func vociESimboli() async throws {
    let transport = TransportFinto(.risposta(200, elencoJSON))
    let elenco = try await client(transport).elenco(cartella: "/Film")
    #expect(elenco.entries.map(\.simbolo) == ["folder.fill", "film"])
    #expect(elenco.entries[0].eCartella)
    #expect(elenco.entries[1].modificato != nil)
  }

  @Test func soloITestiPiccoliSiModificano() {
    func voce(_ nome: String, _ size: Double) -> VoceFile {
      VoceFile(name: nome, path: "/\(nome)", kind: .file, size: size)
    }
    #expect(voce("a.NFO", 10).modificabile)
    #expect(!voce("a.mkv", 10).modificabile)
    #expect(!voce("a.txt", 2_000_000).modificabile)
    #expect(!VoceFile(name: "x.txt", path: "/x.txt", kind: .folder).modificabile)
  }

  @Test(arguments: [
    ("a.zip", true), ("a.7z", true), ("a.7z.001", true), ("a.7z.002", false), ("a.RAR", true),
    ("a.part1.rar", true), ("a.part01.rar", true), ("a.part2.rar", false), ("a.part10.rar", false),
    ("a.tar.gz", true), ("a.tgz", true), ("a.mkv", false), (".zip", false),
  ])
  func gliArchiviCheSiEstraggono(nome: String, atteso: Bool) {
    #expect(VoceFile(name: nome, path: "/\(nome)", kind: .file).estraibile == atteso)
    #expect(!VoceFile(name: nome, path: "/\(nome)", kind: .folder).estraibile)
  }

  @Test func laSelezione() {
    let voci = ["a", "b", "c"].map { VoceFile(name: $0, path: "/\($0)", kind: .file) }
    var selezione = SelezioneFile()
    #expect(selezione.titolo == "Scegli")
    selezione.alterna(voci[2])
    selezione.alterna(voci[0])
    #expect(selezione.scelte(in: voci).map(\.name) == ["a", "c"])
    #expect(selezione.titolo == "2 scelti")
    selezione.tieni([voci[0], voci[1]])
    #expect(selezione.percorsi == ["/a"])
    selezione.alterna(tutte: voci)
    #expect(selezione.percorsi.count == 3)
    selezione.alterna(tutte: voci)
    #expect(selezione.vuota)
  }

  // MARK: - richieste

  @Test func creaUnFile() async throws {
    let transport = TransportFinto(
      .risposta(201, #"{"name":"n.txt","path":"/x/n.txt","kind":"file","size":0,"modifiedAt":""}"#))
    #expect(try await client(transport).creaFile("n.txt", in: "/x").path == "/x/n.txt")
    #expect(transport.richiesta?.httpMethod == "POST")
    #expect(transport.richiesta?.url?.path == "/api/v1/downloads/files")
    let corpo = try JSONDecoder().decode([String: String].self, from: transport.richiesta?.httpBody ?? Data())
    #expect(corpo == ["path": "/x", "name": "n.txt"])
  }

  @Test func elencoChiedeLaCartella() async throws {
    let transport = TransportFinto(.risposta(200, elencoJSON))
    let elenco = try await client(transport).elenco(cartella: "/Film")
    #expect(elenco.entries.count == 2)
    #expect(
      transport.richiesta?.url?.absoluteString == "https://home.ron1n.space/api/v1/downloads/files?path=/Film"
    )
  }

  @Test func ilPiuDiUnNomeNonDiventaUnoSpazio() async throws {
    let transport = TransportFinto(.risposta(200, #"{"path":"/a+b","content":"x","size":1,"modifiedAt":""}"#))
    _ = try await client(transport).testo(file: "/a+b")
    #expect(transport.richiesta?.url?.query?.contains("%2B") == true)
    #expect(transport.richiesta?.url?.query?.contains("+") == false)
  }

  @Test func salvaMandaUnPut() async throws {
    let transport = TransportFinto(.risposta(204, ""))
    try await client(transport).salva(testo: "ciao", in: "/a.txt")
    #expect(transport.richiesta?.httpMethod == "PUT")
    #expect(transport.richiesta?.url?.path == "/api/v1/downloads/files/content")
    let corpo = try JSONDecoder().decode([String: String].self, from: transport.richiesta?.httpBody ?? Data())
    #expect(corpo == ["path": "/a.txt", "content": "ciao"])
  }

  @Test func rinominaESpostaMandaSoloQuelloCheServe() async throws {
    let json = #"{"name":"z","path":"/x/z","kind":"file","size":1,"modifiedAt":""}"#
    let transport = TransportFinto(.risposta(200, json))
    let voce = try await client(transport).sposta("/a", nome: "z")
    #expect(voce.path == "/x/z")
    let corpo = try JSONDecoder().decode([String: String].self, from: transport.richiesta?.httpBody ?? Data())
    #expect(corpo == ["path": "/a", "name": "z"])
  }

  @Test func creaCartellaEElimina() async throws {
    let json = #"{"name":"n","path":"/n","kind":"folder","size":0,"modifiedAt":""}"#
    let crea = TransportFinto(.risposta(201, json))
    let voce = try await client(crea).creaCartella("n", in: "/")
    #expect(voce.eCartella)
    let elimina = TransportFinto(.risposta(204, ""))
    try await client(elimina).elimina(file: "/n")
    #expect(elimina.richiesta?.httpMethod == "DELETE")
  }

  @Test func unNomeDoppioEUn409() async {
    let transport = TransportFinto(.risposta(409, #"{"error":"already_exists"}"#))
    await #expect(throws: APIError.stato(409)) {
      try await client(transport).creaCartella("n", in: "/")
    }
  }

  @Test func ilLinkHaUrlEScadenza() async throws {
    let json =
      #"{"url":"https://home.ron1n.space/api/v1/downloads/files/shared/x.y","expiresAt":"2026-12-01T10:00:00.000Z"}"#
    let transport = TransportFinto(.risposta(200, json))
    let link = try await client(transport).link(file: "/a.mkv", durata: .unaSettimana)
    #expect(link.url.host == "home.ron1n.space")
    #expect(link.scadenza != nil)
    let corpo =
      try JSONSerialization.jsonObject(with: transport.richiesta?.httpBody ?? Data()) as? [String: Any]
    #expect(corpo?["ttlSeconds"] as? Int == 604_800)
    #expect(corpo?["path"] as? String == "/a.mkv")
  }

  @Test func laRichiestaDiScaricoPortaGliHeader() {
    let api = APIClient(
      credenziali: CredenzialiAccesso(clientId: "id", clientSecret: "s"), sessione: CookieSessione("tok"))
    let richiesta = api.richiestaScarico(file: "/a b.mkv")
    #expect(richiesta.url?.path == "/api/v1/downloads/files/download")
    #expect(richiesta.value(forHTTPHeaderField: "Cookie") == "ron1nos_session=tok")
    #expect(richiesta.value(forHTTPHeaderField: "CF-Access-Client-Id") == "id")
  }

  @Test func ilFileDiUnTorrentHaIlPercorso() throws {
    let json = Data(
      #"""
      {"hash":"a","name":"n","progress":1,"state":"seeding","etaSeconds":null,"downloadSpeed":0,
       "size":1,"downloaded":1,"uploadSpeed":0,"ratio":0,"savePath":"/downloads","addedAt":"",
       "files":[{"index":0,"name":"n/a.mkv","size":1,"progress":1,"selected":true,"path":"/n/a.mkv"},
                {"index":1,"name":"b","size":1,"progress":1,"selected":true,"path":null}]}
      """#.utf8)
    let dettaglio = try JSONDecoder().decode(DettaglioTorrent.self, from: json)
    #expect(dettaglio.files.map(\.path) == ["/n/a.mkv", nil])
  }
}
