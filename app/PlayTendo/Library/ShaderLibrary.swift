import Foundation

/// Shaders « slang » de RetroArch (fichiers .slangp), joués par librashader (`PTShaderChain`) dans l'écran de jeu
/// (`GameRenderer`), par-dessus l'image du moteur : toutes les consoles dont PlayTendo dessine l'image. Shaders livrés
/// avec l'app : dossier `Shaders` des ressources (`cores/assets/Shaders`, copié par la phase « Embed cores ») —
/// `PlayTendo/` (les nôtres) et `libretro/` (pack de la communauté, `scripts/fetch_shaders.py`, arborescence du dépôt
/// libretro/slang-shaders gardée). Choix gardé par console (menu pause › IMAGE › « Filtre : … ») : clé
/// `shader.<console>` = identifiant du shader (chemin du .slangp dans son dossier, sans extension) ; vide = aucun.
/// Shaders ajoutés par le joueur : `ShaderImports` (famille « Importés »).
enum ShaderLibrary {
    struct Entry: Identifiable, Hashable, Sendable {
        /// Chemin du .slangp dans le dossier des shaders, sans extension (« crt/CRT »).
        let id: String
        /// Nom affiché : celui du fichier, comme dans RetroArch (« zfast-crt »…).
        let name: String
        let url: URL

        var category: Category {
            for category in Category.allCases where !category.prefix.isEmpty && id.hasPrefix(category.prefix) {
                return category
            }
            return .other
        }
    }

    /// Rangement du menu : les nôtres en tête, puis un sous-menu par famille du dépôt libretro.
    enum Category: CaseIterable, Identifiable {
        case playTendo, crt, handheld, smoothing, ntsc, imported, other

        var id: Self { self }

        var prefix: String {
            switch self {
            case .playTendo: "PlayTendo/"
            case .crt: "libretro/crt/"
            case .handheld: "libretro/handheld/"
            case .smoothing: "libretro/edge-smoothing/"
            case .ntsc: "libretro/ntsc/"
            case .imported: ShaderImports.idPrefix
            case .other: ""
            }
        }

        var title: String {
            switch self {
            case .playTendo: "PlayTendo"
            case .crt: "CRT"
            case .handheld: tr("Portables")
            case .smoothing: tr("Lissage")
            case .ntsc: "NTSC"
            case .imported: tr("Importés")
            case .other: tr("Autres")
            }
        }
    }

    /// Shaders livrés puis importés, par famille (familles vides retirées), dans l'ordre de `Category`.
    @MainActor static var groups: [(category: Category, entries: [Entry])] {
        let all = bundled + ShaderImports.shared.entries
        return Category.allCases.compactMap { category in
            let entries = all.filter { $0.category == category }
            return entries.isEmpty ? nil : (category, entries)
        }
    }

    /// Shaders livrés avec l'app, par famille (Réglages › Shaders).
    static let bundledGroups: [(category: Category, entries: [Entry])] = Category.allCases.compactMap { category in
        let entries = bundled.filter { $0.category == category }
        return entries.isEmpty ? nil : (category, entries)
    }

    static func key(for system: GameSystem) -> String { "shader.\(system.rawValue)" }

    /// Shaders CRT et LCD de PlayTendo : remplacent les anciens filtres maison du même nom (FilterSettings.migrate).
    static let crtID = "PlayTendo/CRT"
    static let lcdID = "PlayTendo/LCD"

    /// Shaders livrés avec l'app, triés par nom (lus une fois).
    static let bundled: [Entry] = scan(Bundle.main.resourceURL?.appendingPathComponent("Shaders", isDirectory: true))

    /// Shader de cet identifiant, livré ou importé (nil : aucun, ou plus disponible : il a été supprimé).
    @MainActor static func entry(id: String) -> Entry? {
        guard !id.isEmpty else { return nil }
        if id.hasPrefix(ShaderImports.idPrefix) { return ShaderImports.shared.entries.first { $0.id == id } }
        return bundled.first { $0.id == id }
    }

    /// Tous les .slangp d'un dossier (sous-dossiers compris, liens et fichiers cachés sautés) ; identifiant =
    /// `idPrefix` + chemin sans extension.
    nonisolated static func scan(_ folder: URL?, idPrefix: String = "") -> [Entry] {
        guard let folder else { return [] }
        let base = folder.standardizedFileURL.path + "/"
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.isSymbolicLinkKey],
                                                          options: [.skipsHiddenFiles]) else { return [] }
        var entries: [Entry] = []
        for case let url as URL in walker where url.pathExtension.lowercased() == "slangp" {
            if (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true { continue }
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(base) else { continue }
            let id = idPrefix + String(path.dropFirst(base.count).dropLast(".slangp".count))
            entries.append(Entry(id: id, name: url.deletingPathExtension().lastPathComponent, url: url))
        }
        return entries.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
