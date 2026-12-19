import Foundation

/// Filtre de l'image, un seul choix par console (menu pause › IMAGE › « Filtre : … ») : pixels nets ou image lissée
/// (consoles 2D : NES, Super Nintendo, Game Boy, Game Boy Color, Game Boy Advance ; Shaders.metal, gameFragment), ou un
/// shader slang (`ShaderLibrary`, toutes les consoles dessinées par PlayTendo). Rangé dans deux clés : `filtre.<console>`
/// (0 net, 1 lissé) et `shader.<console>` (identifiant du shader ; vide = pas de shader, c'est alors le filtre qui compte).
/// Depuis la 1.2, les anciens filtres CRT et LCD maison sont remplacés par les shaders du même nom (`migrate`).
enum FilterSettings {
    enum Filter: Int, CaseIterable, Identifiable {
        /// Pixels nets (« sharp bilinear »).
        case sharp = 0
        /// Image lissée (agrandissement bilinéaire).
        case smooth

        var id: Int { rawValue }
    }

    static let systems: Set<GameSystem> = [.nes, .snes, .gb, .gbc, .gba]

    static func key(for system: GameSystem) -> String { "filtre.\(system.rawValue)" }

    /// Choix de la liste « Filtre » : `sharpTag` (Net, ou Aucun pour une console 3D), `smoothTag` (Lissé), sinon
    /// l'identifiant d'un shader.
    static let sharpTag = "#net"
    static let smoothTag = "#lisse"

    /// Ancien filtre « écran » (valeur 2, jusqu'à la 1.1 : lignes CRT pour les consoles de salon, grille LCD pour les
    /// portables) : remplacé une fois par le shader CRT ou LCD de PlayTendo, sans écraser un shader déjà choisi.
    static func migrate(_ system: GameSystem, defaults: UserDefaults = .standard) {
        let filterKey = key(for: system)
        guard defaults.integer(forKey: filterKey) == 2 else { return }
        defaults.set(Filter.sharp.rawValue, forKey: filterKey)
        let shaderKey = ShaderLibrary.key(for: system)
        guard (defaults.string(forKey: shaderKey) ?? "").isEmpty else { return }
        let handheld: Set<GameSystem> = [.gb, .gbc, .gba]
        defaults.set(handheld.contains(system) ? ShaderLibrary.lcdID : ShaderLibrary.crtID, forKey: shaderKey)
    }
}
