#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Il catalogo dei widget (IOS-028), per gruppo: un tocco aggiunge, il foglio
  /// resta aperto per aggiungerne altri. Ogni dispositivo della casa è una voce.
  struct AggiungiWidgetView: View {
    @ObservedObject var modello: ModelloHome
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    @State private var aggiunti = 0

    private struct Voce: Identifiable {
      let widget: WidgetHome
      let tipo: TipoWidget
      let nome: String
      let sotto: String
      let simbolo: String
      var id: String { widget.id }
    }

    var body: some View {
      NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: Stile.traCard) {
            ForEach(TipoWidget.Gruppo.allCases, id: \.self) { gruppo in
              let voci = voci(gruppo)
              if !voci.isEmpty {
                Text(gruppo.rawValue).font(.headline).foregroundStyle(Stile.testo).padding(.top, 8)
                VStack(alignment: .leading, spacing: 14) { ForEach(voci) { riga($0) } }
                  .glassPanel()
              }
            }
            if vuoto {
              StatoVuoto(
                simbolo: "checkmark", titolo: "Ci sono già tutti",
                testo: "Togline uno dalla Home per rimetterlo.",
                tinta: Modulo.nutrizione.colore)
            }
          }
          .padding(.horizontal, Stile.margine)
          .padding(.bottom, 24)
        }
        .sfondoPagina()
        .navigationTitle("Aggiungi widget")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fine") { chiudi() } } }
        .sensoryFeedback(.success, trigger: aggiunti)
        .task { await modello.caricaCasa(sessione) }
      }
    }

    private var vuoto: Bool { TipoWidget.Gruppo.allCases.allSatisfy { voci($0).isEmpty } }

    private func voci(_ gruppo: TipoWidget.Gruppo) -> [Voce] {
      TipoWidget.tutti.filter { $0.gruppo == gruppo }.flatMap { tipo -> [Voce] in
        guard tipo.perDispositivo else {
          return [
            Voce(
              widget: WidgetHome(tipo), tipo: tipo, nome: tipo.nome, sotto: tipo.descrizione,
              simbolo: tipo.simbolo)
          ]
        }
        return (modello.casa.valore?.devices ?? []).filter { $0.kind != .robot }.map { d in
          Voce(
            widget: WidgetHome(tipo, dispositivo: d.id), tipo: tipo, nome: d.name,
            sotto: d.room ?? "Un tocco accende e spegne", simbolo: d.simbolo)
        }
      }
      .filter { !modello.disposizione.contiene($0.id) }
    }

    private func riga(_ voce: Voce) -> some View {
      Button {
        modello.modifica { $0.aggiungi(voce.widget) }
        aggiunti += 1
      } label: {
        HStack(spacing: 12) {
          Tessera(simbolo: voce.simbolo, tinta: voce.tipo.modulo.colore, lato: 38)
          VStack(alignment: .leading, spacing: 2) {
            Text(voce.nome).font(.subheadline.weight(.medium)).foregroundStyle(Stile.testo).lineLimit(1)
            Text(voce.sotto).font(.caption).foregroundStyle(Stile.testoTenue).lineLimit(2)
          }
          Spacer(minLength: 8)
          HStack(spacing: 4) {
            ForEach(voce.tipo.misure, id: \.self) { Image(systemName: $0.simbolo) }
          }
          .font(.caption)
          .foregroundStyle(Stile.testoTenue)
          .accessibilityHidden(true)
          Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(voce.tipo.modulo.colore)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
      }
      .buttonStyle(StilePremuto())
      .accessibilityHint("Aggiunge alla Home")
    }
  }
#endif
