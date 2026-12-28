import Foundation
import Testing

@testable import Ron1nKit

@Suite struct CollegamentiTests {
  @Test func stannoSulDominioDellAPI() {
    let url = Collegamento.tutti.map { $0.url(da: APIClient.indirizzoPredefinito)?.absoluteString }
    #expect(url.contains("https://dojo.ron1n.space"))
    #expect(url.contains("https://vault.ron1n.space"))
    #expect(!url.contains(nil))
  }

  @Test func ciSonoTuttiISitiDiCaddy() {
    // I nomi in `infra/proxy/Caddyfile` dell'hub ron1n: un sito nuovo va anche qui.
    let caddy: Set = [
      "home", "status", "torrent", "scarica", "pyload", "glances", "casa", "containers", "ios", "hermes",
      "dojo", "voicebox", "vault",
    ]
    #expect(Set(Collegamento.tutti.map(\.sottodominio)) == caddy)
  }

  @Test func unSitoCompareUnaVoltaSola() {
    #expect(Set(Collegamento.tutti.map(\.id)).count == Collegamento.tutti.count)
    #expect(Set(Collegamento.tutti.map(\.nome)).count == Collegamento.tutti.count)
  }

  @Test(arguments: ["http://localhost:8080/api/v1", "https://esempio.it/api/v1"])
  func senzaSottodominioNonSiInventa(indirizzo: String) {
    #expect(Collegamento.tutti[0].url(da: URL(string: indirizzo)!) == nil)
  }
}
