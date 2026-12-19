#if os(iOS)
import SwiftUI

/// Réglages › Shaders : ajout de shaders RetroArch (.zip de .slangp et .slang, essayés à l'import), liste des packs
/// importés (suppression par glissement) et des shaders livrés avec l'app, par famille. Le shader de chaque console se
/// choisit en jeu : menu pause › IMAGE › « Filtre : … ».
struct ShadersView: View {
    @ObservedObject private var imports = ShaderImports.shared
    @State private var importing = false
    @State private var busy = false
    @State private var report: ShaderImports.ImportReport?

    var body: some View {
        List {
            Section {
                Button {
                    importing = true
                } label: {
                    HStack {
                        Label(tr("Ajouter des shaders"), systemImage: "plus.circle")
                        if busy {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(busy)
            } footer: {
                Text(tr("Fichier .zip de shaders RetroArch (.slangp et .slang). Chaque shader est essayé à l'ajout. Choisis-le ensuite en jeu : menu pause › IMAGE › Filtre. Un shader lourd peut faire baisser les images par seconde."))
            }

            Section(tr("Importés")) {
                if imports.packs.isEmpty {
                    Text(tr("Aucun shader importé pour l'instant."))
                        .foregroundStyle(.secondary)
                }
                ForEach(imports.packs) { pack in
                    DisclosureGroup {
                        ForEach(pack.entries) { entry in
                            Text(entry.name)
                                .font(.subheadline)
                        }
                    } label: {
                        HStack {
                            Text(pack.name)
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Spacer()
                            Text("\(pack.entries.count)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    let packs = imports.packs
                    for index in offsets where packs.indices.contains(index) { imports.delete(packs[index]) }
                }
            }

            Section {
                ForEach(ShaderLibrary.bundledGroups, id: \.category) { group in
                    DisclosureGroup {
                        ForEach(group.entries) { entry in
                            Text(entry.name)
                                .font(.subheadline)
                        }
                    } label: {
                        HStack {
                            Text(group.category.title)
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(group.entries.count)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text(tr("Intégrés"))
            } footer: {
                Text(tr("Shaders de la communauté RetroArch (libretro/slang-shaders), sous la licence de leurs auteurs, notée dans chaque fichier. Joués par librashader."))
            }
        }
        .navigationTitle(tr("Shaders"))
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.zip], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result, !urls.isEmpty else { return }
            busy = true
            Task {
                report = await imports.importFiles(urls)
                busy = false
            }
        }
        .alert(report?.succeeded == true ? tr("Shaders ajoutés") : tr("Import impossible"),
               isPresented: Binding(get: { report != nil }, set: { if !$0 { report = nil } })) {
            Button("OK") {}
        } message: {
            Text(report?.lines.joined(separator: "\n") ?? "")
        }
    }
}
#endif
