#if os(iOS)
import Foundation
import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Skins de manette : ceux importés par l'utilisateur (Réglages › Skins, ou « Ouvrir avec PlayTendo » depuis Safari
/// ou Fichiers), rangés dans `Application Support/Skins/<identifiant>/`, et ceux livrés avec l'app (dossier `Skins`
/// des ressources, à venir), et le skin choisi pour chaque console (clé `skinActif.<console>` ; absent = boutons
/// de PlayTendo).
@MainActor
final class SkinLibrary: ObservableObject {
    static let shared = SkinLibrary()

    struct Entry: Identifiable, Equatable {
        let info: SkinInfo
        /// Dossier où se trouvent `info.json` et les images.
        let folder: URL
        /// Livré avec l'app : ne se supprime pas.
        let bundled: Bool
        /// Skin intégré : nom affiché et auteur (`.credit-playtendo.json`, posé par `scripts/prepare_skins.py`).
        var credit: Credit? = nil
        var id: String { info.identifier }
        var name: String {
            if let name = credit?.name, !name.isEmpty { return name }
            return info.name
        }
        var author: String? { credit?.author.isEmpty == false ? credit?.author : nil }
        var preview: URL { folder.appendingPathComponent(SkinLibrary.previewName) }
    }

    struct Credit: Equatable, Decodable {
        let name: String
        let author: String
        enum CodingKeys: String, CodingKey { case name = "nom", author = "auteur" }
    }

    /// Résultat d'un import, affiché dans une alerte.
    struct ImportReport: Identifiable {
        let id = UUID()
        let lines: [String]
        let succeeded: Bool
    }

    @Published private(set) var skins: [Entry] = []
    /// Import lancé par « Ouvrir avec PlayTendo » : son résultat, montré par l'app.
    @Published var openedReport: ImportReport?

    nonisolated static let folder = Paths.support.appendingPathComponent("Skins", isDirectory: true)
    nonisolated fileprivate static let previewName = ".apercu-playtendo.png"
    private static let creditName = ".credit-playtendo.json"
    private static let activeKeyPrefix = "skinActif."
    nonisolated private static let extensions: Set<String> = ["deltaskin", "manicskin"]

    /// Types acceptés par le sélecteur de fichiers : les deux formats (déclarés dans l'Info.plist), le type que le
    /// système donne à ces extensions (celui d'une autre app d'émulation installée), et le zip.
    static var contentTypes: [UTType] {
        var types: [UTType] = [UTType(importedAs: "com.playtendo.deltaskin"), UTType(importedAs: "com.playtendo.manicskin")]
        types += extensions.compactMap { UTType(filenameExtension: $0) }
        types.append(.zip)
        return types
    }

    nonisolated static func isSkinFile(_ url: URL) -> Bool { extensions.contains(url.pathExtension.lowercased()) }

    private init() { reload() }

    // MARK: Liste et skin choisi

    func reload() {
        var found: [Entry] = []
        var seen = Set<String>()
        for (root, bundled) in [(Self.folder, false), (Bundle.main.resourceURL?.appendingPathComponent("Skins"), true)] {
            guard let root, let folders = try? FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for folder in folders {
                guard let data = try? Data(contentsOf: folder.appendingPathComponent("info.json")),
                      let info = try? SkinInfo.parse(data), !seen.contains(info.identifier) else { continue }
                seen.insert(info.identifier)
                let credit = bundled ? (try? Data(contentsOf: folder.appendingPathComponent(Self.creditName)))
                    .flatMap { try? JSONDecoder().decode(Credit.self, from: $0) } : nil
                found.append(Entry(info: info, folder: folder, bundled: bundled, credit: credit))
            }
        }
        skins = found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Auteurs des skins intégrés et leurs skins (À propos › Crédits), dans l'ordre des consoles.
    var bundledCredits: [(author: String, skins: [String])] {
        var result: [(author: String, skins: [String])] = []
        for system in systems {
            for entry in skins(for: system) where entry.bundled {
                guard let author = entry.author else { continue }
                if let index = result.firstIndex(where: { $0.author == author }) {
                    result[index].skins.append(entry.name)
                } else {
                    result.append((author, [entry.name]))
                }
            }
        }
        return result
    }

    /// Consoles qui ont au moins un skin, dans l'ordre de la bibliothèque.
    var systems: [GameSystem] {
        let present = Set(skins.map(\.info.system))
        var ordered: [GameSystem] = []
        for system in GameSystem.displayOrder.map(SkinInfo.skinSystem) where present.contains(system) && !ordered.contains(system) {
            ordered.append(system)
        }
        return ordered
    }

    func skins(for system: GameSystem) -> [Entry] {
        skins.filter { $0.info.system == SkinInfo.skinSystem(for: system) }
    }

    func activeSkin(for system: GameSystem) -> Entry? {
        let target = SkinInfo.skinSystem(for: system)
        guard let id = UserDefaults.standard.string(forKey: Self.activeKeyPrefix + target.rawValue) else { return nil }
        return skins.first { $0.id == id && $0.info.system == target }
    }

    func setActive(_ entry: Entry?, for system: GameSystem) {
        let key = Self.activeKeyPrefix + SkinInfo.skinSystem(for: system).rawValue
        if let entry { UserDefaults.standard.set(entry.id, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        objectWillChange.send()
    }

    func delete(_ entry: Entry) {
        guard !entry.bundled else { return }
        if activeSkin(for: entry.info.system)?.id == entry.id { setActive(nil, for: entry.info.system) }
        try? FileManager.default.removeItem(at: entry.folder)
        PTLogLine("Skins : « \(entry.name) » supprimé")
        reload()
    }

    // MARK: Import

    /// Importe des fichiers skin, un par un ; le compte rendu liste ce qui a marché et ce qui a échoué (avec la raison).
    func importFiles(_ urls: [URL]) async -> ImportReport {
        var lines: [String] = []
        var anySuccess = false
        for url in urls {
            let fileName = url.lastPathComponent
            do {
                let result = try await Task.detached(priority: .userInitiated) { try Self.install(url) }.value
                anySuccess = true
                let console = result.info.system == .gbc ? "Game Boy / Color" : result.info.system.name
                let name = result.info.name
                lines.append(result.replaced ? tr("« \(name) » mis à jour (\(console)).") : tr("« \(name) » ajouté (\(console))."))
                PTLogLine("Skins : « \(result.info.name) » \(result.replaced ? "mis à jour" : "ajouté") (\(result.info.identifier), \(result.info.representations.count) disposition(s))")
            } catch {
                lines.append("\(fileName) : \(error.localizedDescription)")
                PTLogLine("Skins : import de \(fileName) refusé (\(error.localizedDescription))")
            }
            // Copie déposée par iOS (« Ouvrir avec ») : plus utile une fois importée.
            if url.path.contains("/Documents/Inbox/") { try? FileManager.default.removeItem(at: url) }
        }
        reload()
        return ImportReport(lines: lines, succeeded: anySuccess)
    }

    /// « Ouvrir avec PlayTendo » : import, puis compte rendu montré par l'app.
    func importOpened(_ url: URL) {
        Task { openedReport = await importFiles([url]) }
    }

    struct ImportError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    nonisolated private static let maximumArchiveSize: Int64 = 200 * 1024 * 1024
    nonisolated private static let maximumFileSize: Int64 = 64 * 1024 * 1024
    nonisolated private static let maximumTotalSize: Int64 = 300 * 1024 * 1024
    nonisolated private static let maximumFiles = 300
    nonisolated private static let allowedExtensions: Set<String> = ["json", "pdf", "png", "jpg", "jpeg"]

    /// Décompresse et vérifie un skin, puis le range (remplace un skin de même identifiant). Hors du fil principal.
    nonisolated private static func install(_ url: URL) throws -> (info: SkinInfo, replaced: Bool) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard isSkinFile(url) || url.pathExtension.lowercased() == "zip" else {
            throw ImportError(message: tr("Ce n'est pas un skin (.deltaskin ou .manicskin)."))
        }
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        guard size <= maximumArchiveSize else { throw ImportError(message: tr("Fichier trop gros pour un skin.")) }

        let fileManager = FileManager.default
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        let temporary = folder.appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: temporary) }

        // Décompression : seulement les images et la description, chemins nettoyés, tailles plafonnées.
        let reader = try PTArchiveReader(url: url)
        reader.maximumEntrySize = maximumFileSize
        var count = 0
        var total: Int64 = 0
        while try reader.nextEntry() {
            let components = reader.entryPath.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
            guard let last = components.last, !components.contains(".."), !components.contains("__MACOSX"),
                  !last.hasPrefix("."), allowedExtensions.contains((last as NSString).pathExtension.lowercased()) else { continue }
            count += 1
            guard count <= maximumFiles else { throw ImportError(message: tr("Ce skin contient trop de fichiers.")) }
            let destination = components.reduce(temporary) { $0.appendingPathComponent($1) }
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            var written: Int64 = 0
            try reader.extractEntry(to: destination) { bytes in
                written = bytes
                return total + bytes <= maximumTotalSize
            }
            total += written
        }

        // La description : à la racine, ou dans l'unique dossier de l'archive (skin compressé avec son dossier).
        guard let infoURL = findInfo(in: temporary) else {
            throw ImportError(message: tr("Ce fichier ne contient pas de skin (info.json manquant)."))
        }
        let root = infoURL.deletingLastPathComponent()
        let data = try Data(contentsOf: infoURL)
        guard data.count <= 2 * 1024 * 1024 else { throw ImportError(message: tr("Description du skin trop grosse.")) }
        let info: SkinInfo
        do { info = try SkinInfo.parse(data) } catch SkinInfo.ParseError.invalid(let message) { throw ImportError(message: message) }
        for name in info.referencedFiles {
            let parts = name.split(separator: "/").map(String.init)
            guard !name.hasPrefix("/"), !parts.contains(".."),
                  fileManager.fileExists(atPath: parts.reduce(root) { $0.appendingPathComponent($1) }.path) else {
                throw ImportError(message: tr("Image manquante dans le skin : \(name)."))
            }
        }

        // Rangement : un dossier par identifiant (même identifiant = mise à jour du skin).
        let safeName = String(info.identifier.map { $0.isLetter || $0.isNumber || "._-".contains($0) ? $0 : "_" }.prefix(100))
        let destination = folder.appendingPathComponent(safeName, isDirectory: true)
        let replaced = fileManager.fileExists(atPath: destination.path)
        if replaced { try fileManager.removeItem(at: destination) }
        try fileManager.moveItem(at: root, to: destination)
        writePreview(info, folder: destination)
        return (info, replaced)
    }

    nonisolated private static func findInfo(in folder: URL) -> URL? {
        let direct = folder.appendingPathComponent("info.json")
        if FileManager.default.fileExists(atPath: direct.path) { return direct }
        let subfolders = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey]))?
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true } ?? []
        guard subfolders.count == 1 else { return nil }
        let nested = subfolders[0].appendingPathComponent("info.json")
        return FileManager.default.fileExists(atPath: nested.path) ? nested : nil
    }

    /// Aperçu de la liste : la disposition portrait pour iPhone bord à bord de préférence, réduite.
    nonisolated private static func writePreview(_ info: SkinInfo, folder: URL) {
        let ranked = info.representations.sorted { rank($0) < rank($1) }
        guard let representation = ranked.first,
              let image = SkinImage.render(folder.appendingPathComponent(representation.image), maxPixels: 480),
              let destination = CGImageDestinationCreateWithURL(folder.appendingPathComponent(previewName) as CFURL,
                                                                UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
    }

    nonisolated private static func rank(_ representation: SkinInfo.Representation) -> Int {
        var value = representation.orientation == .portrait ? 0 : 10
        if representation.device == .ipad { value += 4 }
        if representation.display != .edgeToEdge { value += 1 }
        return value
    }
}
#endif
