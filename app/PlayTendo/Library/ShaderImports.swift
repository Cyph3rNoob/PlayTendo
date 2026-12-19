import Foundation
import Metal

/// Shaders slang ajoutés par le joueur (Réglages › Shaders) : un .zip de shaders RetroArch (.slangp et leurs .slang),
/// rangé dans `Application Support/Shaders/<nom du zip>/` (même nom = mise à jour). Chaque preset est essayé à l'import
/// (`PTShaderChain`) : ceux que librashader refuse sont retirés, avec la raison. Identifiant d'un shader importé :
/// « Importes/<dossier>/<chemin sans extension> » (famille « Importés » du menu Filtre).
@MainActor
final class ShaderImports: ObservableObject {
    static let shared = ShaderImports()

    /// Un .zip importé et ses shaders.
    struct Pack: Identifiable, Equatable {
        let name: String
        let folder: URL
        let entries: [ShaderLibrary.Entry]
        var id: String { name }
    }

    struct ImportReport: Identifiable {
        let id = UUID()
        let lines: [String]
        let succeeded: Bool
    }

    struct ImportError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @Published private(set) var packs: [Pack] = []
    var entries: [ShaderLibrary.Entry] { packs.flatMap(\.entries) }

    nonisolated static let folder = Paths.support.appendingPathComponent("Shaders", isDirectory: true)
    nonisolated static let idPrefix = "Importes/"

    private init() { reload() }

    func reload() {
        let folders = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                                    options: [.skipsHiddenFiles])) ?? []
        packs = folders.compactMap { folder in
            guard (try? folder.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else { return nil }
            let name = folder.lastPathComponent
            let entries = ShaderLibrary.scan(folder, idPrefix: Self.idPrefix + name + "/")
            return entries.isEmpty ? nil : Pack(name: name, folder: folder, entries: entries)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func delete(_ pack: Pack) {
        try? FileManager.default.removeItem(at: pack.folder)
        PTLogLine("Shaders : « \(pack.name) » supprimé")
        reload()
    }

    // MARK: Import

    func importFiles(_ urls: [URL]) async -> ImportReport {
        var lines: [String] = []
        var anySuccess = false
        for url in urls {
            let fileName = url.lastPathComponent
            do {
                let result = try await Task.detached(priority: .userInitiated) { try Self.install(url) }.value
                anySuccess = true
                let count = result.kept.count
                lines.append(result.replaced ? tr("« \(result.name) » mis à jour : \(count) shader(s).")
                                             : tr("« \(result.name) » ajouté : \(count) shader(s)."))
                for refused in result.refused { lines.append(tr("Refusé : \(refused.name) (\(refused.reason))")) }
                PTLogLine("Shaders : « \(result.name) » \(result.replaced ? "mis à jour" : "ajouté"), \(count) gardé(s), \(result.refused.count) refusé(s)")
                for refused in result.refused { PTLogLine("Shaders : refusé \(refused.name) (\(refused.detail))") }
            } catch {
                lines.append("\(fileName) : \(error.localizedDescription)")
                PTLogLine("Shaders : import de \(fileName) refusé (\(error.localizedDescription))")
            }
        }
        reload()
        return ImportReport(lines: lines, succeeded: anySuccess)
    }

    nonisolated private static let maximumArchiveSize: Int64 = 100 * 1024 * 1024
    nonisolated private static let maximumFileSize: Int64 = 16 * 1024 * 1024
    nonisolated private static let maximumTotalSize: Int64 = 150 * 1024 * 1024
    nonisolated private static let maximumFiles = 2000
    nonisolated private static let maximumPresets = 100
    nonisolated private static let allowedExtensions: Set<String> = ["slangp", "slang", "inc", "h", "glsl", "png", "jpg", "jpeg"]

    /// Décompresse, essaie chaque preset et range le pack. Hors du fil principal.
    /// Shader refusé à l'essai : raison courte pour le joueur, message complet de librashader pour le journal.
    struct Refusal: Sendable {
        let name: String
        let reason: String
        let detail: String
    }

    nonisolated private static func install(_ url: URL) throws -> (name: String, kept: [String], refused: [Refusal], replaced: Bool) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard url.pathExtension.lowercased() == "zip" else {
            throw ImportError(message: tr("Choisis un fichier .zip de shaders RetroArch."))
        }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        guard size <= maximumArchiveSize else { throw ImportError(message: tr("Fichier trop gros pour des shaders.")) }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let temporary = folder.appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: temporary) }

        // Décompression : seulement les fichiers de shader et les images, chemins nettoyés, tailles plafonnées.
        let reader = try PTArchiveReader(url: url)
        reader.maximumEntrySize = maximumFileSize
        var count = 0
        var total: Int64 = 0
        while try reader.nextEntry() {
            let components = reader.entryPath.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
            guard let last = components.last, !components.contains(".."), !components.contains("__MACOSX"),
                  !last.hasPrefix("."), allowedExtensions.contains((last as NSString).pathExtension.lowercased()) else { continue }
            count += 1
            guard count <= maximumFiles else { throw ImportError(message: tr("Ce fichier contient trop de fichiers.")) }
            let destination = components.reduce(temporary) { $0.appendingPathComponent($1) }
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            var written: Int64 = 0
            try reader.extractEntry(to: destination) { bytes in
                written = bytes
                return total + bytes <= maximumTotalSize
            }
            total += written
        }

        let presets = ShaderLibrary.scan(temporary, idPrefix: "")
        guard !presets.isEmpty else { throw ImportError(message: tr("Ce fichier ne contient aucun shader (.slangp).")) }
        guard presets.count <= maximumPresets else {
            throw ImportError(message: tr("Trop de shaders dans ce fichier (\(maximumPresets) au maximum)."))
        }

        // Essai de chaque preset avec librashader (comme en jeu) : les refusés sont retirés.
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw ImportError(message: tr("Metal indisponible : impossible d'essayer les shaders."))
        }
        var kept: [String] = []
        var refused: [Refusal] = []
        for preset in presets {
            do {
                _ = try autoreleasepool { try PTShaderChain(preset: preset.url.path, queue: queue) }
                kept.append(preset.name)
            } catch {
                let detail = error.localizedDescription.replacingOccurrences(of: "\n", with: " ")
                refused.append(Refusal(name: preset.name, reason: shortReason(detail), detail: detail))
                try? fileManager.removeItem(at: preset.url)
            }
        }
        guard !kept.isEmpty else {
            for refusal in refused { PTLogLine("Shaders : refusé \(refusal.name) (\(refusal.detail))") }
            throw ImportError(message: tr("Aucun shader n'a pu être chargé.") + "\n"
                              + refused.map { "\($0.name) (\($0.reason))" }.joined(separator: "\n"))
        }

        // Rangement : un dossier par nom de fichier (même nom = mise à jour).
        let base = url.deletingPathExtension().lastPathComponent
        var name = String(base.map { $0.isLetter || $0.isNumber || " ._-()".contains($0) ? $0 : "_" }.prefix(80))
            .trimmingCharacters(in: .whitespaces)
        if name.isEmpty || name.hasPrefix(".") { name = "Shaders" }
        let destination = folder.appendingPathComponent(name, isDirectory: true)
        let replaced = fileManager.fileExists(atPath: destination.path)
        if replaced { try fileManager.removeItem(at: destination) }
        try fileManager.moveItem(at: temporary, to: destination)
        return (name, kept, refused, replaced)
    }

    /// Raison courte d'un refus, d'après le message de librashader (étape « lecture du shader » = le preset, « préparation
    /// pour Metal » = compilation des shaders ; voir PTShaderChain.m).
    nonisolated private static func shortReason(_ detail: String) -> String {
        if detail.contains("NotFound") || detail.contains("No such file") { return tr("fichier manquant") }
        if detail.hasPrefix("lecture du shader") { return tr("preset illisible") }
        return tr("shader incompatible avec PlayTendo")
    }
}
