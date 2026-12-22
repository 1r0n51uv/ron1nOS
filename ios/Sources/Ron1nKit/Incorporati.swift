import Foundation

/// I segreti che la build mette dentro l'app, così non si incollano: il token
/// di ron1nOS (`r1n_…`, dalle Impostazioni della dashboard) e il service token
/// di Cloudflare Access. Il repo è pubblico e qui sono vuoti: il builder del
/// server (IOSB-006) sostituisce `Incorporati+Build.swift` con quello che ha
/// in `segreti/home.ron1n.ios`. Ha la stessa forma:
///
///     extension Incorporati {
///       public static let dallaBuild = Incorporati(
///         tokenApp: "r1n_…",
///         accesso: CredenzialiAccesso(clientId: "…", clientSecret: "…"))
///     }
public struct Incorporati: Equatable, Sendable {
  public let tokenApp: String?
  public let accesso: CredenzialiAccesso?

  public init(tokenApp: String? = nil, accesso: CredenzialiAccesso? = nil) {
    self.tokenApp = tokenApp
    self.accesso = accesso
  }
}
