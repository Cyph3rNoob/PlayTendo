#if os(iOS)
import SwiftUI

/// Réglages › Textures HD : ajout de packs de textures (NES, N64, PSP, 3DS ; console reconnue d'après le contenu,
/// `TextureImports`), liste par console avec la taille, suppression par glissement. Un pack s'active au prochain
/// lancement du jeu (`TexturePacks.coreOptions`).
struct TexturesView: View {
    @ObservedObject private var imports = TextureImports.shared
    @EnvironmentObject private var library: GameLibrary
    @EnvironmentObject private var metadata: GameMetadata
    @State private var importing = false
    @State private var busy = false
    @State private var report: TextureImports.ImportReport?

    private let systems: [GameSystem] = [.nes, .n64, .psp, .n3ds]

    var body: some View {
        List {
            Section {
                Button {
                    importing = true
                } label: {
                    HStack {
                        Label(tr("Ajouter un pack"), systemImage: "plus.circle")
                        if busy {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(busy)
            } footer: {
                Text(tr("Packs de textures créés par des fans : HD Packs de Mesen (NES), packs .hts de GLideN64 (N64), packs PPSSPP (PSP), packs Azahar ou Citra (3DS). En .zip, .7z ou .rar ; la console est reconnue toute seule. Le pack s'active au prochain lancement du jeu."))
            }

            if imports.packs.isEmpty {
                Section {
                    Text(tr("Aucun pack pour l'instant."))
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(systems.filter { !imports.packs(for: $0).isEmpty }) { system in
                Section(system.name) {
                    ForEach(imports.packs(for: system)) { pack in
                        if let link = pack.nesLink, link != .fingerprint {
                            // Pack NES sans empreinte : un toucher choisit le jeu auquel il s'applique.
                            Menu {
                                let games = TextureImports.nesGameNames()
                                if games.isEmpty { Text(tr("Aucun jeu NES dans ta bibliothèque.")) }
                                ForEach(games, id: \.self) { game in
                                    Button(game) { imports.assign(pack, toGame: game) }
                                }
                            } label: {
                                packRow(pack)
                            }
                        } else {
                            packRow(pack)
                        }
                    }
                    .onDelete { offsets in
                        let packs = imports.packs(for: system)
                        for index in offsets where packs.indices.contains(index) { imports.delete(packs[index]) }
                    }
                }
            }
        }
        .navigationTitle(tr("Textures HD"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            busy = true
            ScreenAwake.hold(.importing)
            Task {
                report = await imports.importFiles(urls)
                ScreenAwake.release(.importing)
                busy = false
            }
        }
        .alert(report?.succeeded == true ? tr("Packs ajoutés") : tr("Import impossible"),
               isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            Button("OK") {}
        } message: {
            Text(report?.lines.joined(separator: "\n") ?? "")
        }
    }

    private func packRow(_ pack: TextureImports.Pack) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(pack.name)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                switch pack.nesLink {
                case .fingerprint:
                    Text(tr("Reconnu par l'empreinte du jeu")).font(.caption).foregroundStyle(.secondary)
                case .game:
                    Text(tr("Associé à ton jeu du même nom")).font(.caption).foregroundStyle(.secondary)
                case .unknown:
                    Text(tr("Choisis le jeu")).font(.caption.weight(.semibold)).foregroundStyle(.orange)
                case nil:
                    if pack.games.isEmpty {
                        Text(tr("Aucun de tes jeux ne correspond")).font(.caption.weight(.semibold)).foregroundStyle(.orange)
                    } else {
                        Text(tr("Pour ton jeu « \(gameTitles(pack.games)) »")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Spacer()
            Text(ByteCountFormatter.string(fromByteCount: pack.size, countStyle: .file))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    /// Noms des jeux (nom officiel de la bibliothèque, sinon nom du fichier), sans doublon.
    private func gameTitles(_ keys: [String]) -> String {
        var titles: [String] = []
        for key in keys {
            let title = library.games.first { $0.key == key }.map { metadata.display(for: $0).title }
                ?? URL(fileURLWithPath: key).deletingPathExtension().lastPathComponent
            if !titles.contains(title) { titles.append(title) }
        }
        return titles.joined(separator: ", ")
    }
}
#endif
