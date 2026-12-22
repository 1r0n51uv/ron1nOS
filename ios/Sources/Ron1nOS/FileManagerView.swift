#if canImport(SwiftUI)
  import Ron1nKit
  import SwiftUI

  /// Il file manager (IOS-048, DL-012): una cartella dei download del server
  /// con le sue cartelle e i suoi file. Un tocco su una cartella la apre; su un
  /// file apre le azioni: scarica, link diretto, modifica, rinomina, sposta,
  /// elimina. Le stesse azioni stanno nel menu tenuto premuto.
  struct FileManagerView: View {
    var cartella = PercorsoFile.radice
    @EnvironmentObject private var sessione: Sessione
    @StateObject private var scarico = ScaricoFile()
    @State private var stato = Carico<ElencoFile>.inCorso
    @State private var scelta: VoceFile?
    @State private var azioni = false
    @State private var nuovaCartella = false
    @State private var nome = ""
    @State private var daRinominare: VoceFile?
    @State private var daSpostare: VoceFile?
    @State private var daEliminare: VoceFile?
    @State private var daModificare: VoceFile?
    @State private var inCorso = false

    private var tinta: Color { Modulo.torrent.colore }

    var body: some View {
      ScrollView {
        VStack(alignment: .leading, spacing: Stile.traCard) {
          briciole
          switch stato {
          case .inCorso:
            Scheletro(righe: 6).glassPanel().transition(.blurReplace)
          case .spento:
            Text("Il modulo Download è spento.")
              .font(.subheadline)
              .foregroundStyle(Stile.testoTenue)
          case .fallito(let errore):
            if errore == .stato(503) {
              Text("Il file manager non è attivo sul server.")
                .font(.subheadline)
                .foregroundStyle(Stile.testoTenue)
            } else if errore == .stato(404) {
              Text("La cartella non c'è più.")
                .font(.subheadline)
                .foregroundStyle(Stile.testoTenue)
            } else {
              SezioneErrore(errore: errore).glassPanel()
            }
          case .pronto(let elenco):
            if elenco.entries.isEmpty {
              StatoVuoto(
                simbolo: "folder", titolo: "Cartella vuota",
                testo: "Qui non c'è ancora niente.", tinta: tinta)
            } else {
              VStack(alignment: .leading, spacing: 14) {
                ForEach(elenco.entries) { voce in
                  riga(voce)
                }
              }
              .glassPanel()
              .comparsa(1)
            }
          }
        }
        .padding(.horizontal, Stile.margine)
        .padding(.bottom, 24)
      }
      .paginaScheda()
      .navigationTitle(PercorsoFile.nome(cartella))
      .navigationBarTitleDisplayMode(.inline)
      .azioniInAlto {
        if stato.valore != nil {
          AzioneBarra(titolo: "Nuova cartella", simbolo: "folder.badge.plus", principale: true) {
            nome = ""
            nuovaCartella = true
          }
        }
      }
      .sensoryFeedback(.success, trigger: scarico.riuscite)
      .refreshable { await carica() }
      .task(id: sessione.versione) { await carica() }
      .aggiornaOgni(15) { await carica() }
      .confirmationDialog(scelta?.name ?? "", isPresented: $azioni, titleVisibility: .visible) {
        if let voce = scelta { menuAzioni(voce, nelFoglio: true) }
      }
      .alert("Nuova cartella", isPresented: $nuovaCartella) {
        TextField("Nome", text: $nome)
        Button("Crea") { crea() }
        Button("Annulla", role: .cancel) {}
      }
      .alert(
        "Rinomina", isPresented: Binding(get: { daRinominare != nil }, set: { if !$0 { daRinominare = nil } })
      ) {
        TextField("Nome", text: $nome)
        Button("Rinomina") { rinomina() }
        Button("Annulla", role: .cancel) {}
      }
      .confirmationDialog(
        "Eliminare \(daEliminare?.name ?? "")?",
        isPresented: Binding(get: { daEliminare != nil }, set: { if !$0 { daEliminare = nil } }),
        titleVisibility: .visible
      ) {
        Button(daEliminare?.eCartella == true ? "Elimina con il contenuto" : "Elimina", role: .destructive) {
          if let voce = daEliminare { elimina(voce) }
        }
        Button("Annulla", role: .cancel) {}
      }
      .sheet(item: $daSpostare) { voce in
        ScegliCartellaView(voce: voce) { destinazione in
          sposta(voce, in: destinazione)
        }
      }
      .sheet(item: $daModificare) { voce in
        TestoFileView(voce: voce)
      }
      .sheet(item: $scarico.condividi) { cosa in
        FoglioCondivisione(elementi: cosa.elementi)
          .presentationDetents([.medium, .large])
      }
    }

    // MARK: - Pezzi

    /// Il percorso a briciole: ogni cartella sopra si apre con un tocco.
    private var briciole: some View {
      let voci = PercorsoFile.briciole(cartella)
      return ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 6) {
          ForEach(Array(voci.enumerated()), id: \.offset) { indice, voce in
            if indice > 0 {
              Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Stile.testoTenue)
            }
            Text(voce.nome)
              .font(.footnote.weight(indice == voci.count - 1 ? .semibold : .regular))
              .foregroundStyle(indice == voci.count - 1 ? Stile.testo : Stile.testoTenue)
              .lineLimit(1)
          }
        }
      }
      .accessibilityLabel("Percorso \(cartella)")
    }

    @ViewBuilder
    private func riga(_ voce: VoceFile) -> some View {
      if voce.eCartella {
        NavigationLink {
          FileManagerView(cartella: voce.path)
        } label: {
          contenutoRiga(voce)
        }
        .buttonStyle(StilePremuto())
        .contextMenu { menuAzioni(voce) }
      } else {
        Button {
          scelta = voce
          azioni = true
        } label: {
          contenutoRiga(voce)
        }
        .buttonStyle(StilePremuto())
        .contextMenu { menuAzioni(voce) }
      }
    }

    private func contenutoRiga(_ voce: VoceFile) -> some View {
      HStack(spacing: 12) {
        Tessera(simbolo: voce.simbolo, tinta: voce.eCartella ? tinta : Stile.testoTenue, lato: 36)
        VStack(alignment: .leading, spacing: 3) {
          Text(voce.name)
            .font(.subheadline)
            .foregroundStyle(Stile.testo)
            .lineLimit(2)
            .truncationMode(.middle)
          if !voce.eCartella {
            Text(Formato.dimensione(voce.size))
              .font(.system(.footnote, design: .monospaced))
              .foregroundStyle(Stile.testoTenue)
          }
        }
        Spacer(minLength: 8)
        if scarico.inCorso == voce.path {
          ProgressView().controlSize(.small)
        } else if voce.eCartella {
          Image(systemName: "chevron.right")
            .font(.caption.weight(.semibold))
            .foregroundStyle(Stile.testoTenue)
        }
      }
      .frame(minHeight: 44)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
    }

    /// Le azioni di una voce, nel menu tenuto premuto e nel foglio del tocco.
    @ViewBuilder
    private func menuAzioni(_ voce: VoceFile, nelFoglio: Bool = false) -> some View {
      if !voce.eCartella {
        Button("Scarica", systemImage: "arrow.down.circle") { scarico.scarica(voce.path, sessione: sessione) }
        MenuLink(path: voce.path, scarico: scarico, piatto: nelFoglio)
        if voce.modificabile {
          Button("Modifica", systemImage: "pencil") { daModificare = voce }
        }
      }
      Button("Rinomina", systemImage: "character.cursor.ibeam") {
        nome = voce.name
        daRinominare = voce
      }
      Button("Sposta", systemImage: "folder") { daSpostare = voce }
      Button("Elimina", systemImage: "trash", role: .destructive) { daEliminare = voce }
    }

    // MARK: - Dati

    private func carica() async {
      let client = sessione.client
      let cartella = cartella
      let nuovo = await Carico.da { try await client.elenco(cartella: cartella) }
      // Un aggiornamento fallito dopo il primo non cancella i dati.
      if case .fallito(let errore) = nuovo, errore != .stato(404), stato.valore != nil { return }
      withAnimation(Stile.molla) { stato = nuovo }
    }

    private func esegui(_ avviso: String, _ lavoro: @escaping () async throws -> Void) {
      Task {
        inCorso = true
        defer { inCorso = false }
        do {
          try await lavoro()
          scarico.riuscite += 1
          sessione.mostra(Avviso(avviso))
          await carica()
        } catch let errore as APIError {
          sessione.mostra(
            Avviso(errore == .stato(409) ? "Esiste già un elemento con questo nome" : errore.titolo))
        } catch {
          sessione.mostra(Avviso("Non riuscito"))
        }
      }
    }

    private func crea() {
      guard PercorsoFile.nomeValido(nome) else { return sessione.mostra(Avviso("Nome non valido")) }
      let client = sessione.client
      let (cartella, nome) = (cartella, nome.trimmingCharacters(in: .whitespaces))
      esegui("Cartella creata") { _ = try await client.creaCartella(nome, in: cartella) }
    }

    private func rinomina() {
      guard let voce = daRinominare else { return }
      guard PercorsoFile.nomeValido(nome) else { return sessione.mostra(Avviso("Nome non valido")) }
      let client = sessione.client
      let nome = nome.trimmingCharacters(in: .whitespaces)
      esegui("Rinominato") { _ = try await client.sposta(voce.path, nome: nome) }
    }

    private func sposta(_ voce: VoceFile, in destinazione: String) {
      let client = sessione.client
      esegui("Spostato") { _ = try await client.sposta(voce.path, in: destinazione) }
    }

    private func elimina(_ voce: VoceFile) {
      let client = sessione.client
      esegui("Eliminato") { try await client.elimina(file: voce.path) }
    }
  }

  /// Il foglio per scegliere dove spostare una voce: si naviga tra le
  /// cartelle e `Sposta qui` conferma quella aperta.
  struct ScegliCartellaView: View {
    let voce: VoceFile
    let scelta: (String) -> Void
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    @State private var cartella = PercorsoFile.radice
    @State private var stato = Carico<ElencoFile>.inCorso

    var body: some View {
      NavigationStack {
        ScrollView {
          VStack(alignment: .leading, spacing: 8) {
            if let sopra = PercorsoFile.genitore(cartella) {
              Button {
                cartella = sopra
              } label: {
                Label("Su", systemImage: "arrow.up.left")
                  .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
              }
              .buttonStyle(StilePremuto())
            }
            switch stato {
            case .inCorso:
              Scheletro(righe: 4)
            case .pronto(let elenco):
              let cartelle = elenco.entries.filter { $0.eCartella && $0.path != voce.path }
              if cartelle.isEmpty {
                Text("Nessuna sottocartella.")
                  .font(.subheadline)
                  .foregroundStyle(Stile.testoTenue)
              }
              ForEach(cartelle) { sotto in
                Button {
                  cartella = sotto.path
                } label: {
                  HStack(spacing: 12) {
                    Tessera(simbolo: "folder.fill", tinta: Modulo.torrent.colore, lato: 32)
                    Text(sotto.name).foregroundStyle(Stile.testo).lineLimit(1)
                    Spacer()
                  }
                  .frame(minHeight: 44)
                  .contentShape(Rectangle())
                }
                .buttonStyle(StilePremuto())
              }
            case .spento, .fallito:
              Text("Non riesco a leggere la cartella.")
                .font(.subheadline)
                .foregroundStyle(Stile.testoTenue)
            }
          }
          .padding(Stile.margine)
        }
        .paginaScheda()
        .navigationTitle(PercorsoFile.nome(cartella))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Annulla") { chiudi() } }
        }
        .azioniInBasso {
          AzioneBarra(titolo: "Sposta qui", simbolo: "arrow.down.to.line", principale: true) {
            scelta(cartella)
            chiudi()
          }
          .disabled(PercorsoFile.genitore(voce.path) == cartella)
        }
        .task(id: cartella) {
          let client = sessione.client
          let cartella = cartella
          let nuovo = await Carico.da { try await client.elenco(cartella: cartella) }
          withAnimation(Stile.molla) { stato = nuovo }
        }
      }
    }
  }

  /// Un file di testo da leggere e modificare (nfo, sottotitoli, note).
  struct TestoFileView: View {
    let voce: VoceFile
    @EnvironmentObject private var sessione: Sessione
    @Environment(\.dismiss) private var chiudi
    @State private var testo = ""
    @State private var originale = ""
    @State private var caricato = false
    @State private var errore: String?
    @State private var salvando = false

    var body: some View {
      NavigationStack {
        Group {
          if let errore {
            Text(errore)
              .font(.subheadline)
              .foregroundStyle(Stile.testoTenue)
              .padding(Stile.margine)
              .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
          } else if caricato {
            TextEditor(text: $testo)
              .font(.system(.footnote, design: .monospaced))
              .foregroundStyle(Stile.testo)
              .scrollContentBackground(.hidden)
              .autocorrectionDisabled()
              .textInputAutocapitalization(.never)
              .padding(.horizontal, Stile.margine)
          } else {
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
          }
        }
        .paginaScheda()
        .navigationTitle(voce.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { chiudi() } }
        }
        .azioniInBasso {
          AzioneBarra(titolo: "Salva", simbolo: "checkmark", principale: true, inCorso: salvando) { salva() }
            .disabled(!caricato || testo == originale || salvando)
        }
        .task {
          do {
            let file = try await sessione.client.testo(file: voce.path)
            testo = file.content
            originale = file.content
            caricato = true
          } catch let e as APIError where e == .stato(415) {
            errore = "Il file non è un testo o supera 1 MB."
          } catch {
            errore = "Non riesco ad aprire il file."
          }
        }
      }
    }

    private func salva() {
      Task {
        salvando = true
        defer { salvando = false }
        do {
          try await sessione.client.salva(testo: testo, in: voce.path)
          originale = testo
          sessione.mostra(Avviso("Salvato"))
          chiudi()
        } catch let e as APIError {
          sessione.mostra(Avviso(e.titolo))
        } catch {
          sessione.mostra(Avviso("Non riuscito"))
        }
      }
    }
  }
#endif
