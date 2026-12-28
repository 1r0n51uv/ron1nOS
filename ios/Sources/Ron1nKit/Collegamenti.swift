import Foundation

/// Un sito del server da aprire con un tocco dalla Home (IOS-026).
public struct Collegamento: Equatable, Identifiable, Sendable {
  public let nome: String
  /// Il simbolo SF della tessera.
  public let simbolo: String
  /// Il primo pezzo dell'indirizzo: `dojo` in `dojo.ron1n.space`.
  public let sottodominio: String
  public let modulo: Modulo

  public var id: String { sottodominio }

  /// I siti pubblicati da Caddy (`infra/proxy/Caddyfile` dell'hub ron1n), dai
  /// più usati. `vault` rimanda all'indirizzo su Tailscale.
  public static let tutti: [Collegamento] = [
    Collegamento(nome: "Dashboard", simbolo: "square.grid.2x2.fill", sottodominio: "home", modulo: .home),
    Collegamento(
      nome: "Agenti", simbolo: "bubble.left.and.bubble.right.fill", sottodominio: "dojo", modulo: .nutrizione),
    Collegamento(nome: "Vault", simbolo: "key.fill", sottodominio: "vault", modulo: .impostazioni),
    Collegamento(
      nome: "Torrent", simbolo: "arrow.down.circle.fill", sottodominio: "torrent", modulo: .torrent),
    Collegamento(nome: "Scarica", simbolo: "link.circle.fill", sottodominio: "scarica", modulo: .file),
    Collegamento(nome: "Casa", simbolo: "house.fill", sottodominio: "casa", modulo: .server),
    Collegamento(nome: "Stato", simbolo: "waveform.path.ecg", sottodominio: "status", modulo: .server),
    Collegamento(nome: "Risorse", simbolo: "cpu.fill", sottodominio: "glances", modulo: .server),
    Collegamento(
      nome: "Container", simbolo: "shippingbox.fill", sottodominio: "containers", modulo: .server),
    Collegamento(nome: "pyLoad", simbolo: "tray.and.arrow.down.fill", sottodominio: "pyload", modulo: .file),
    Collegamento(
      nome: "Hermes", simbolo: "slider.horizontal.3", sottodominio: "hermes", modulo: .nutrizione),
    Collegamento(nome: "Voicebox", simbolo: "waveform", sottodominio: "voicebox", modulo: .nutrizione),
    Collegamento(nome: "App iOS", simbolo: "iphone", sottodominio: "ios", modulo: .impostazioni),
  ]

  /// L'indirizzo, sullo stesso dominio dell'API: da `home.ron1n.space` a
  /// `dojo.ron1n.space`.
  public func url(da api: URL) -> URL? {
    guard let host = api.host(), let punto = host.firstIndex(of: "."),
      host[host.index(after: punto)...].contains(".")
    else { return nil }
    return URL(string: "https://\(sottodominio)\(host[punto...])")
  }
}
