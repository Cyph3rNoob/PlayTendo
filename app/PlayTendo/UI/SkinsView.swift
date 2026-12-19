#if os(iOS)
import SwiftUI
import UIKit

/// Réglages › Skins : ajout de skins (format Delta « .deltaskin » ou Manic EMU « .manicskin », depuis l'app Fichiers),
/// liste par console avec un aperçu, choix du skin de chaque console (« Par défaut » = boutons de PlayTendo),
/// suppression par glissement. Les skins s'ajoutent seulement ici (pas avec le « + » des jeux, choix du 2026-12-16),
/// ou par « Ouvrir avec PlayTendo ».
struct SkinsView: View {
    @ObservedObject private var library = SkinLibrary.shared
    @State private var importing = false
    @State private var busy = false
    @State private var report: SkinLibrary.ImportReport?
    /// Consoles dont la liste de skins est déroulée.
    @State private var expanded: Set<GameSystem> = []

    var body: some View {
        List {
            Section {
                Button {
                    importing = true
                } label: {
                    HStack {
                        Label(tr("Ajouter un skin"), systemImage: "plus.circle")
                        if busy {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(busy)
            } footer: {
                Text(tr("Fichiers .deltaskin (Delta) ou .manicskin (Manic EMU). Choisis ensuite le skin de chaque console ; « Par défaut » garde les boutons de PlayTendo."))
            }

            // Site de la communauté Delta (skins gratuits au format .deltaskin), ouvert dans Safari.
            Section {
                Link(destination: URL(string: "https://deltastyles.com")!) {
                    Label(tr("Trouver des skins sur DeltaStyles"), systemImage: "safari")
                }
            } footer: {
                Text(tr("Télécharge un skin .deltaskin sur le site, puis touche « Ajouter un skin »."))
            }

            if library.skins.isEmpty {
                Section {
                    Text(tr("Aucun skin pour l'instant."))
                        .foregroundStyle(.secondary)
                }
            }

            // Une ligne par console, fermée : son skin choisi à droite ; un toucher déroule ses skins.
            if !library.systems.isEmpty {
                Section(tr("Consoles")) {
                    ForEach(library.systems) { system in
                        DisclosureGroup(isExpanded: Binding(get: { expanded.contains(system) },
                                                            set: { open in
                                                                if open { expanded.insert(system) } else { expanded.remove(system) }
                                                            })) {
                            defaultRow(system)
                            ForEach(library.skins(for: system)) { entry in
                                skinRow(entry, system: system)
                                    .deleteDisabled(entry.bundled)
                            }
                            .onDelete { offsets in
                                let entries = library.skins(for: system)
                                for index in offsets where entries.indices.contains(index) { library.delete(entries[index]) }
                            }
                        } label: {
                            HStack {
                                Text(system == .gbc ? "Game Boy / Color" : system.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(library.activeSkin(for: system)?.name ?? tr("Par défaut"))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(tr("Skins"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: SkinLibrary.contentTypes,
                      allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            busy = true
            Task {
                report = await library.importFiles(urls)
                busy = false
            }
        }
        .alert(report?.succeeded == true ? tr("Skins ajoutés") : tr("Import impossible"),
               isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            Button("OK") {}
        } message: {
            Text(report?.lines.joined(separator: "\n") ?? "")
        }
    }

    private func defaultRow(_ system: GameSystem) -> some View {
        Button {
            library.setActive(nil, for: system)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "gamecontroller")
                    .font(.system(size: 20))
                    .foregroundStyle(Neon.tint)
                    .frame(width: 44, height: 60)
                Text(tr("Par défaut"))
                    .foregroundStyle(.primary)
                Spacer()
                if library.activeSkin(for: system) == nil {
                    Image(systemName: "checkmark").foregroundStyle(Neon.tint)
                }
            }
        }
    }

    private func skinRow(_ entry: SkinLibrary.Entry, system: GameSystem) -> some View {
        Button {
            library.setActive(entry, for: system)
        } label: {
            HStack(spacing: 12) {
                SkinPreview(url: entry.preview)
                    .frame(width: 44, height: 60)
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.name)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    Text(details(entry))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if library.activeSkin(for: system)?.id == entry.id {
                    Image(systemName: "checkmark").foregroundStyle(Neon.tint)
                }
            }
        }
    }

    /// « par <auteur> · Portrait · Paysage », et « Intégré » pour un skin livré avec l'app.
    private func details(_ entry: SkinLibrary.Entry) -> String {
        var parts: [String] = []
        if let author = entry.author { parts.append(tr("par \(author)")) }
        if entry.info.orientations.contains(.portrait) { parts.append(tr("Portrait")) }
        if entry.info.orientations.contains(.landscape) { parts.append(tr("Paysage")) }
        if entry.bundled { parts.append(tr("Intégré")) }
        return parts.joined(separator: " · ")
    }
}

/// Aperçu d'un skin (image réduite à l'import), lu une fois.
private struct SkinPreview: View {
    let url: URL
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.35))
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .task(id: url) { image = UIImage(contentsOfFile: url.path) }
    }
}
#endif
