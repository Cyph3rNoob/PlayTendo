import Foundation

/// Textures HD (packs de remplacement des textures) : 4 moteurs savent les lire, chacun dans son dossier et son format.
/// Leur option n'est activée que si un pack est présent pour la console : sans pack, rien ne change (ni image ni
/// performances). Dossiers (créés au lancement d'un jeu de la console) :
/// - NES (Mesen, `mesen_hdpacks`) : `BIOS/HdPacks/` — .zip ou .hdn tel quel (reconnu par le nom du jeu ou par
///   `<supportedRom>` = SHA-1 de la cartouche), ou dossier `<nom du jeu>/hires.txt`. Pack chargé en entier.
/// - N64 (GLideN64, `mupen64plus-txHiresEnable`) : `BIOS/Mupen64plus/cache/<NOM>_HIRESTEXTURES.hts` (format courant
///   des packs) ou `BIOS/Mupen64plus/hires_texture/<nom interne du jeu>/` (images). `EnableEnhancedHighResStorage` :
///   textures lues sur le disque au lieu d'être toutes chargées en mémoire (sans lui, un gros pack ferme l'app sur
///   iPhone) ; canal alpha complet (packs récents).
/// - PSP (PPSSPP, `ppsspp_texture_replacement`) : `Sauvegardes/PSP/TEXTURES/<identifiant du jeu>/` (dossier avec
///   textures.ini, ou textures.zip lu directement). Chargé au fur et à mesure.
/// - 3DS (Azahar, `citra_custom_textures`) : `Sauvegardes/3DS/Azahar/load/textures/<identifiant à 16 chiffres>/`
///   (images seulement). Chargé au fur et à mesure.
enum TexturePacks {
    static let systems: Set<GameSystem> = [.nes, .n64, .psp, .n3ds]

    /// Dossiers où le moteur de la console cherche ses packs (vide : console sans textures HD).
    static func folders(for system: GameSystem) -> [URL] {
        switch system {
        case .nes:
            [Paths.bios.appendingPathComponent("HdPacks", isDirectory: true)]
        case .n64:
            [Paths.bios.appendingPathComponent("Mupen64plus/cache", isDirectory: true),
             Paths.bios.appendingPathComponent("Mupen64plus/hires_texture", isDirectory: true)]
        case .psp:
            [Paths.saves.appendingPathComponent("PSP/TEXTURES", isDirectory: true)]
        case .n3ds:
            [Paths.saveDirectory(for: .n3ds).appendingPathComponent("Azahar/load/textures", isDirectory: true)]
        default:
            []
        }
    }

    /// Vrai si un pack est posé pour cette console (un élément non caché dans un de ses dossiers ; N64 : dans le dossier
    /// cache, seulement les fichiers de pack, le moteur pouvant y écrire d'autres caches).
    static func hasPacks(for system: GameSystem) -> Bool {
        let fileManager = FileManager.default
        for folder in folders(for: system) {
            let items = (try? fileManager.contentsOfDirectory(atPath: folder.path)) ?? []
            let packs = items.filter { name in
                guard !name.hasPrefix(".") else { return false }
                guard system == .n64, folder.lastPathComponent == "cache" else { return true }
                return name.contains("_HIRESTEXTURES.")
            }
            if !packs.isEmpty { return true }
        }
        return false
    }

    /// Options du moteur : textures HD activées seulement si un pack est là. Crée aussi les dossiers de la console,
    /// pour que le joueur les trouve dans Fichiers.
    static func coreOptions(for system: GameSystem) -> [String: String] {
        guard systems.contains(system) else { return [:] }
        for folder in folders(for: system) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        guard hasPacks(for: system) else { return [:] }
        PTLogLine("Textures HD : pack présent pour \(system.name)")
        return engineOptions(for: system, enabled: true)
    }

    /// Option des textures HD du moteur de la console, activée ou coupée.
    static func engineOptions(for system: GameSystem, enabled: Bool) -> [String: String] {
        switch system {
        case .nes:
            return ["mesen_hdpacks": enabled ? "enabled" : "disabled"]
        case .n64:
            return enabled ? ["mupen64plus-txHiresEnable": "True",
                              "mupen64plus-txHiresFullAlphaChannel": "True",
                              "mupen64plus-EnableEnhancedHighResStorage": "True"]
                           : ["mupen64plus-txHiresEnable": "False"]
        case .psp:
            return ["ppsspp_texture_replacement": enabled ? "enabled" : "disabled"]
        case .n3ds:
            return ["citra_custom_textures": enabled ? "enabled" : "disabled"]
        default:
            return [:]
        }
    }

    // MARK: Réglage par jeu (menu pause › TEXTURES HD)

    /// Textures HD voulues pour ce jeu (vrai par défaut) ; clé `texturesHD.<clé du jeu>`.
    static func isEnabled(for game: Game) -> Bool {
        UserDefaults.standard.object(forKey: enabledKey(game)) as? Bool ?? true
    }

    static func setEnabled(_ enabled: Bool, for game: Game) {
        UserDefaults.standard.set(enabled, forKey: enabledKey(game))
        PTLogLine("Textures HD : \(enabled ? "activées" : "coupées") pour « \(game.baseName) »")
    }

    private static func enabledKey(_ game: Game) -> String { "texturesHD.\(game.key)" }

    /// Options du jeu : textures coupées par le joueur → option du moteur coupée (passe après `coreOptions`).
    static func gameOptions(for game: Game) -> [String: String] {
        guard systems.contains(game.system), hasPacks(for: game.system) else { return [:] }
        guard isEnabled(for: game) else {
            PTLogLine("Textures HD : coupées pour ce jeu (menu pause › TEXTURES HD)")
            return engineOptions(for: game.system, enabled: false)
        }
        PTLogLine("Textures HD : activées pour ce jeu")
        return [:]
    }

    /// Le moteur lit-il le réglage seulement au démarrage du jeu (PSP, 3DS : changement au prochain lancement) ?
    /// NES et N64 : moteur rechargé à la reprise, partie gardée.
    static func appliesAtNextLaunch(_ system: GameSystem) -> Bool { system == .psp || system == .n3ds }

    /// Vrai si un pack posé correspond à ce jeu. Lit l'en-tête du jeu : hors du fil principal.
    /// NES : pack au nom du fichier du jeu, ou pack qui donne l'empreinte de sa cartouche (Mesen vérifie lui-même).
    static func hasPack(for game: Game) -> Bool {
        guard systems.contains(game.system), game.patchBase == nil else { return false }
        let fileManager = FileManager.default
        if game.system == .nes {
            let folder = folders(for: .nes)[0]
            let items = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil,
                                                              options: [.skipsHiddenFiles])) ?? []
            return items.contains { item in
                let name = ["zip", "hdn"].contains(item.pathExtension.lowercased())
                    ? item.deletingPathExtension().lastPathComponent : item.lastPathComponent
                return name == game.baseName || TextureImports.knowsRom(item)
            }
        }
        guard let key = GameIdentifier.texturePackKey(for: game.url, system: game.system) else { return false }
        return packKeys(for: game.system).contains(key)
    }

    /// Clés des packs posés pour la console (PSP, 3DS, N64), en majuscules : nom du dossier, ou nom du fichier .hts
    /// sans « _HIRESTEXTURES… ».
    static func packKeys(for system: GameSystem) -> Set<String> {
        var keys = Set<String>()
        for folder in folders(for: system) {
            let items = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in items where !name.hasPrefix(".") {
                if system == .n64, folder.lastPathComponent == "cache" {
                    guard let range = name.range(of: "_HIRESTEXTURES.") else { continue }
                    keys.insert(String(name[..<range.lowerBound]).uppercased())
                } else {
                    keys.insert(name.uppercased())
                }
            }
        }
        return keys
    }
}
