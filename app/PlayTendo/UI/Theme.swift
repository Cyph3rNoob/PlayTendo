import CoreText
import SwiftUI

/// Thème de l'interface (Réglages › Apparence), appliqué tout de suite : Néon (cyberpunk, d'origine), Rétro 8-bit (gris
/// des consoles des années 80-90, rouge et bleu marine, coins carrés, police pixel), Minimal sombre (bleu nuit avec
/// des vagues de lumière immobiles, texte blanc, un accent bleu, coins arrondis) ou Pixel Art (coucher de soleil en
/// pixels immobile, accent jaune, coins en escalier, police pixel) ou Liquid Glass (verre d'Apple sur un fond coloré
/// immobile, clair ou sombre comme l'appareil, coins très arrondis, police du système ; vrai verre à partir d'iOS 26 et
/// macOS 26, flou du système avant). L'image des jeux, leurs boutons tactiles et l'animation de démarrage ne changent
/// pas. Rien n'est animé en continu, et aucun verre n'est posé sur un jeu en marche (seulement sur le menu pause, jeu
/// arrêté) : ni batterie ni images par seconde en moins.
enum AppTheme: String, CaseIterable, Identifiable, Sendable {
    case neon
    case retro
    case minimal
    case pixel
    case glass

    var id: String { rawValue }

    static let key = "theme"

    static var current: AppTheme {
        AppTheme(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .glass
    }

    /// Thème par défaut (choix du 2026-12-18, version 1.2) : Liquid Glass pour un nouveau joueur ; quelqu'un qui
    /// avait déjà l'app (présentation déjà vue) garde Néon s'il n'avait jamais choisi de thème, son app ne change pas
    /// d'apparence par surprise. Appelé au lancement, avant le premier écran.
    static func prepareDefault() {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: key) == nil else { return }
        let hadTheApp = defaults.integer(forKey: WelcomeView.seenKey) > 0
        defaults.set(hadTheApp ? AppTheme.neon.rawValue : AppTheme.glass.rawValue, forKey: key)
    }

    var label: String {
        switch self {
        case .neon: tr("Néon")
        case .retro: tr("Rétro 8-bit")
        case .minimal: tr("Minimal sombre")
        case .pixel: tr("Pixel Art")
        case .glass: tr("Liquid Glass")
        }
    }

    /// Clair (Rétro), sombre (Néon, Minimal, Pixel Art) ou celui de l'appareil (Liquid Glass : nil).
    var colorScheme: ColorScheme? {
        switch self {
        case .retro: .light
        case .glass: nil
        default: .dark
        }
    }

    /// Thèmes aux ombres nettes décalées et à la police pixel (Rétro, Pixel Art).
    var isPixelated: Bool { self == .retro || self == .pixel }

    /// Couleur d'une console dans ce thème : néon telle quelle, plus sombre et franche en Rétro, adoucie en Minimal,
    /// vive et un peu plus franche en Pixel Art ; Liquid Glass : vive en sombre, plus foncée en clair (lisible sur le
    /// verre clair).
    func consoleColor(_ neon: Color) -> Color {
        guard self != .neon else { return neon }
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
#if os(iOS)
        UIColor(neon).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
#else
        (NSColor(neon).usingColorSpace(.sRGB) ?? .white)
            .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
#endif
        switch self {
        case .retro: return Color(hue: hue, saturation: min(1, saturation * 1.1 + 0.15), brightness: brightness * 0.62)
        case .pixel: return Color(hue: hue, saturation: min(1, saturation * 1.1 + 0.1), brightness: max(0.9, brightness))
        case .glass:
            return Neon.adaptive(Color(hue: hue, saturation: min(1, saturation * 0.9 + 0.25), brightness: brightness * 0.68),
                                 Color(hue: hue, saturation: saturation * 0.8, brightness: max(0.88, brightness)))
        default: return Color(hue: hue, saturation: saturation * 0.5, brightness: min(0.82, brightness))
        }
    }
}

/// Couleurs et polices du thème choisi (les noms viennent du thème Néon d'origine : `cyan` est la couleur principale,
/// `magenta` la seconde). Pixel Art : couleurs de la palette PICO-8 (jaune #FFEC27, orange #FFA300, rose #FF77A8,
/// blanc #FFF1E8) sur le violet du ciel. Liquid Glass : couleurs qui suivent le mode clair ou sombre de l'appareil.
enum Neon {
    private static func pick(_ neon: Color, _ retro: Color, _ minimal: Color, _ pixel: Color, _ glass: Color) -> Color {
        switch AppTheme.current {
        case .neon: neon
        case .retro: retro
        case .minimal: minimal
        case .pixel: pixel
        case .glass: glass
        }
    }

    /// Couleur qui change avec le mode clair ou sombre de l'appareil (relue par le système à chaque changement).
    static func adaptive(_ light: Color, _ dark: Color) -> Color {
#if os(iOS)
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
#else
        Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(dark) : NSColor(light) })
#endif
    }

    /// Liquid Glass : clair, puis sombre.
    private static func glass(_ light: (Double, Double, Double), _ dark: (Double, Double, Double)) -> Color {
        adaptive(rgb(light.0, light.1, light.2), rgb(dark.0, dark.1, dark.2))
    }

    private static func rgb(_ red: Double, _ green: Double, _ blue: Double) -> Color {
        Color(red: red, green: green, blue: blue)
    }

    static var background: Color {
        pick(rgb(0.016, 0.016, 0.047), rgb(0.78, 0.78, 0.75), rgb(0.039, 0.051, 0.082), rgb(0.165, 0.078, 0.275),
             glass((0.93, 0.94, 0.98), (0.035, 0.04, 0.10)))
    }
    static var cyan: Color {
        pick(rgb(0.0, 0.94, 1.0), rgb(0.10, 0.18, 0.52), rgb(0.04, 0.52, 1.0), rgb(1.0, 0.925, 0.153),
             glass((0.0, 0.45, 0.98), (0.40, 0.80, 1.0)))
    }
    static var magenta: Color {
        pick(rgb(1.0, 0.17, 0.84), rgb(0.80, 0.08, 0.12), rgb(0.40, 0.70, 1.0), rgb(1.0, 0.64, 0.0),
             glass((0.84, 0.16, 0.55), (1.0, 0.50, 0.82)))
    }
    static var violet: Color {
        pick(rgb(0.54, 0.30, 1.0), rgb(0.40, 0.20, 0.55), rgb(0.55, 0.62, 1.0), rgb(1.0, 0.47, 0.66),
             glass((0.40, 0.30, 0.88), (0.68, 0.60, 1.0)))
    }
    static var text: Color {
        pick(rgb(0.90, 0.95, 1.0), rgb(0.08, 0.08, 0.10), rgb(0.96, 0.96, 0.97), rgb(1.0, 0.945, 0.91),
             glass((0.06, 0.07, 0.11), (0.97, 0.97, 0.99)))
    }
    static var dim: Color {
        pick(rgb(0.50, 0.56, 0.68), rgb(0.30, 0.30, 0.32), rgb(0.56, 0.56, 0.60), rgb(0.66, 0.60, 0.76),
             glass((0.36, 0.38, 0.45), (0.66, 0.68, 0.76)))
    }
    static var panel: Color {
        pick(rgb(0.05, 0.06, 0.13), rgb(0.90, 0.90, 0.87), rgb(0.10, 0.115, 0.16), rgb(0.11, 0.07, 0.20),
             glass((0.97, 0.97, 0.99), (0.11, 0.12, 0.20)))
    }
    /// Texte posé sur la couleur principale (bouton « Reprendre », pastille choisie).
    static var onAccent: Color { pick(.black, .white, .white, rgb(0.11, 0.17, 0.33), .white) }
    /// Texte posé sur la couleur d'une console (étiquettes « N64 »…).
    static var onConsole: Color { pick(.black, .white, .black, .black, adaptive(.white, .black)) }
    /// Fond sous les jaquettes.
    static var coverBase: Color {
        pick(.black, rgb(0.16, 0.16, 0.18), .black, rgb(0.08, 0.05, 0.13), glass((0.84, 0.86, 0.92), (0.02, 0.02, 0.06)))
    }
    /// Couleur des listes et boutons du système (Réglages, À propos).
    static var tint: Color {
        pick(rgb(1.0, 0.36, 0.40), rgb(0.80, 0.08, 0.12), rgb(0.04, 0.52, 1.0), rgb(1.0, 0.925, 0.153),
             glass((0.0, 0.45, 0.98), (0.40, 0.80, 1.0)))
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        let design: Font.Design = switch AppTheme.current {
        case .minimal: .rounded
        case .glass: .default
        default: .monospaced
        }
        return .system(size: size, weight: weight, design: design)
    }
}


extension GameSystem {
    /// Nom sur les pastilles et étiquettes : le Game Boy et la Game Boy Color partagent « GB/C » (`libraryGroup`).
    /// `shortName` reste précis (journal).
    var badgeName: String { libraryGroup == .gb ? "GB/C" : shortName }

    /// Titre de la section de la bibliothèque.
    var libraryTitle: String { self == .gb ? "GAME BOY / COLOR" : name.uppercased() }

    /// Couleur de la console dans le thème choisi (la Game Boy Color prend le vert du Game Boy : une seule
    /// catégorie GB/C).
    var neon: Color { AppTheme.current.consoleColor(neonOriginal) }

    /// Couleur néon d'origine.
    private var neonOriginal: Color {
        switch self {
        case .nes: Color(red: 1.0, green: 0.27, blue: 0.40)
        case .snes: Color(red: 0.70, green: 0.48, blue: 1.0)
        case .n64: Color(red: 0.20, green: 1.0, blue: 0.55)
        case .gb, .gbc: Color(red: 0.74, green: 1.0, blue: 0.26)
        case .gba: Color(red: 0.42, green: 0.55, blue: 1.0)
        case .nds: Color(red: 0.36, green: 0.90, blue: 1.0)
        case .n3ds: Color(red: 1.0, green: 0.30, blue: 0.30)
        case .psx: Color(red: 0.26, green: 0.60, blue: 1.0)
        case .psp: Color(red: 0.86, green: 0.92, blue: 1.0)
#if !PLAYTENDO_APPSTORE
        case .ps2: Color(red: 0.36, green: 0.44, blue: 1.0)
        case .gameCube: Color(red: 0.62, green: 0.40, blue: 1.0)
        case .wii: Color(red: 0.80, green: 0.86, blue: 0.92)
#endif
#if PLAYTENDO_VITA
        case .vita: Color(red: 0.50, green: 0.70, blue: 1.0)
#endif
        }
    }
}

extension Font {
    /// Orbitron (police libre, licence OFL) ; `weight` de 400 (normal) à 900 (noir). Toujours elle, quel que soit le
    /// thème (animation de démarrage) ; ailleurs, `display`.
    static func orbitron(_ size: CGFloat, weight: CGFloat = 700) -> Font {
        Font(orbitronFont(size, weight: weight))
    }

    /// Police des titres et boutons du thème : Orbitron (Néon), Press Start 2P (Rétro, police pixel libre OFL, plus
    /// petite car très large, Rétro et Pixel Art), police du système arrondie (Minimal) ou police du système (Liquid
    /// Glass, comme les apps d'Apple).
    static func display(_ size: CGFloat, weight: CGFloat = 700) -> Font {
        switch AppTheme.current {
        case .neon:
            orbitron(size, weight: weight)
        case .retro, .pixel:
            .custom("PressStart2P-Regular", fixedSize: (size * 0.72).rounded())
        case .minimal:
            .system(size: size * 0.95, weight: weight >= 850 ? .heavy : weight >= 750 ? .bold : weight >= 600 ? .semibold : .medium,
                    design: .rounded)
        case .glass:
            .system(size: size * 0.95, weight: weight >= 850 ? .heavy : weight >= 750 ? .bold : weight >= 600 ? .semibold : .medium)
        }
    }
}

/// Orbitron à la graisse voulue. Police « variable » : la graisse se règle par l'axe « wght ».
private func orbitronFont(_ size: CGFloat, weight: CGFloat) -> CTFont {
    let attributes: [CFString: Any] = [kCTFontFamilyNameAttribute: "Orbitron",
                                       kCTFontVariationAttribute: [0x7767_6874: weight]]
    return CTFontCreateWithFontDescriptor(CTFontDescriptorCreateWithAttributes(attributes as CFDictionary), size, nil)
}

extension View {
    /// Halo lumineux autour d'un élément (Néon) ; ombre portée nette (Rétro, Pixel Art) ; rien sur le fond du Minimal
    /// ni en Liquid Glass (le verre a sa propre ombre).
    func neonGlow(_ color: Color, radius: CGFloat = 8) -> some View {
        let theme = AppTheme.current
        return shadow(color: theme == .neon ? color.opacity(0.75) : Self.plainShadow(theme, visible: color != .clear),
                      radius: theme == .neon ? radius / 3 : theme.isPixelated ? 0 : radius * 0.6,
                      x: theme.isPixelated ? 2 : 0, y: theme == .neon ? 0 : 2)
            .shadow(color: theme == .neon ? color.opacity(0.35) : .clear, radius: radius)
    }

    /// Ombre colorée (Néon), remplacée par l'ombre du thème ailleurs.
    func themedShadow(_ color: Color, radius: CGFloat) -> some View {
        let theme = AppTheme.current
        return shadow(color: theme == .neon ? color : Self.plainShadow(theme, visible: color != .clear),
                      radius: theme == .neon ? radius : theme.isPixelated ? 0 : radius * 0.6,
                      x: theme.isPixelated ? 2 : 0, y: theme == .neon ? 0 : 2)
    }

    private static func plainShadow(_ theme: AppTheme, visible: Bool) -> Color {
        guard visible else { return .clear }
        return theme == .retro ? .black.opacity(0.28) : theme == .pixel ? .black.opacity(0.55) : .clear
    }
}

/// Forme des cadres et boutons : coins coupés en biais, haut gauche et bas droit (Néon), carrés (Rétro), arrondis
/// (Minimal, rayon `cut`), en escalier de deux marches (Pixel Art) ou très arrondis (Liquid Glass : pastilles et
/// boutons en gélule ou en rond, grands cadres au rayon des fenêtres d'iOS 26, 28 points au plus).
struct Chamfer: InsettableShape {
    var cut: CGFloat = 14
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let c = max(0, min(cut - inset, r.width / 3, r.height / 3))
        switch AppTheme.current {
        case .glass:
            let radius = max(0, min(cut * 2.1 - inset, 28 - inset, min(r.width, r.height) / 2))
            return Path(roundedRect: r, cornerRadius: radius, style: .continuous)
        case .retro: return Path(r)
        case .minimal: return Path(roundedRect: r, cornerRadius: c, style: .continuous)
        case .pixel: return c < 3 ? Path(r) : Self.staircase(r, step: (c / 3).rounded(.down))
        case .neon: break
        }
        var path = Path()
        path.move(to: CGPoint(x: r.minX + c, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        path.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        path.closeSubpath()
        return path
    }

    /// Rectangle aux quatre coins taillés en deux marches de `step` points.
    private static func staircase(_ r: CGRect, step s: CGFloat) -> Path {
        let corner: [(CGFloat, CGFloat)] = [(2, 0), (2, 1), (1, 1), (1, 2), (0, 2)]
        var points: [CGPoint] = []
        // Coin haut droit, bas droit, bas gauche, haut gauche : mêmes marches, tournées d'un quart de tour.
        for (x, y) in corner { points.append(CGPoint(x: r.maxX - x * s, y: r.minY + y * s)) }
        for (x, y) in corner.reversed() { points.append(CGPoint(x: r.maxX - x * s, y: r.maxY - y * s)) }
        for (x, y) in corner { points.append(CGPoint(x: r.minX + x * s, y: r.maxY - y * s)) }
        for (x, y) in corner.reversed() { points.append(CGPoint(x: r.minX + x * s, y: r.minY + y * s)) }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> Chamfer {
        var shape = self
        shape.inset += amount
        return shape
    }
}

/// Fond de l'app selon le thème. Néon : nuit violette, halos cyan et magenta, grille en perspective et lignes de
/// balayage. Rétro : gris clair à motif de pixels. Minimal : bleu nuit, vagues de lumière en bas. Pixel Art : coucher
/// de soleil en pixels. Liquid Glass : grandes taches de couleur fondues, immobiles, que le verre réfracte.
struct CyberBackground: View {
    @AppStorage(AppTheme.key) private var theme = AppTheme.glass

    var body: some View {
        ZStack {
            switch theme {
            case .neon:
                LinearGradient(colors: [Color(red: 0.05, green: 0.02, blue: 0.13), Neon.background,
                                        Color(red: 0.03, green: 0.01, blue: 0.09)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Neon.cyan.opacity(0.16), .clear], center: .topLeading, startRadius: 0, endRadius: 420)
                RadialGradient(colors: [Neon.magenta.opacity(0.14), .clear], center: UnitPoint(x: 1.05, y: 0.5),
                               startRadius: 0, endRadius: 440)
                PerspectiveGrid()
                Scanlines()
            case .retro:
                Neon.background
                PixelPattern()
            case .minimal:
                LinearGradient(colors: [Neon.background, Color(red: 0.063, green: 0.086, blue: 0.16)],
                               startPoint: .top, endPoint: .bottom)
                LightWaves()
            case .pixel:
                PixelSunset()
            case .glass:
                GlassBackdrop()
            }
        }
        .ignoresSafeArea()
    }
}

/// Petits carrés réguliers, comme les points d'un vieil écran (thème Rétro).
private struct PixelPattern: View {
    var body: some View {
        Canvas { context, size in
            var dots = Path()
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = (Int(y / 8) % 2 == 0) ? 0 : 4
                while x < size.width {
                    dots.addRect(CGRect(x: x, y: y, width: 2, height: 2))
                    x += 8
                }
                y += 8
            }
            context.fill(dots, with: .color(.black.opacity(0.06)))
        }
        .allowsHitTesting(false)
    }
}

/// Vagues de lumière du thème Minimal : quatre couches ondulées bleues et violettes en bas de l'écran, liseré clair
/// sur chaque crête. Immobiles : dessinées une fois (redessinées seulement si la taille change), sans dépense de
/// batterie.
private struct LightWaves: View {
    /// Haut de la couche (part de la hauteur), amplitude (part de la hauteur), ondes sur la largeur, décalage, couleur.
    private static let layers: [(top: CGFloat, amplitude: CGFloat, waves: CGFloat, phase: CGFloat, color: Color)] = [
        (0.56, 0.037, 1.0, 0, Color(red: 0.04, green: 0.52, blue: 1.0).opacity(0.10)),
        (0.66, 0.044, 0.9, 2, Color(red: 0.51, green: 0.43, blue: 1.0).opacity(0.12)),
        (0.76, 0.033, 1.2, 4, Color(red: 0.04, green: 0.52, blue: 1.0).opacity(0.16)),
        (0.86, 0.030, 1.1, 1, Color(red: 0.16, green: 0.24, blue: 0.51).opacity(0.45)),
    ]

    var body: some View {
        Canvas { context, size in
            for layer in Self.layers {
                var crest = Path()
                var x: CGFloat = 0
                while x <= size.width + 4 {
                    let angle = x / max(size.width, 1) * layer.waves * 2 * .pi + layer.phase
                    let point = CGPoint(x: x, y: size.height * (layer.top + layer.amplitude * sin(angle)))
                    if x == 0 { crest.move(to: point) } else { crest.addLine(to: point) }
                    x += 4
                }
                var fill = crest
                fill.addLine(to: CGPoint(x: size.width + 4, y: size.height))
                fill.addLine(to: CGPoint(x: 0, y: size.height))
                fill.closeSubpath()
                context.fill(fill, with: .color(layer.color))
                context.stroke(crest, with: .color(Color(red: 0.55, green: 0.70, blue: 1.0).opacity(0.25)), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Coucher de soleil en pixel art (thème Pixel Art) : ciel en bandes violettes à orangées, soleil rayé posé sur des
/// collines, mer et reflet. Dessiné sur une grille d'environ 70 gros pixels dans la plus petite dimension de l'écran,
/// avec une trame d'un pixel sur deux entre les bandes. Immobile (redessiné seulement si la taille change).
private struct PixelSunset: View {
    private static func hex(_ value: Int) -> Color {
        Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    private static let sky = [0x2A1446, 0x4A1C5C, 0x7A2A63, 0xB5436B, 0xE0685F, 0xF39A5B].map(hex)
    private static let sea = [0x2B1A4A, 0x24163F, 0x1C1234, 0x150E29].map(hex)
    private static let sun = hex(0xFFD56B)
    private static let hills = hex(0x3A1A4F)
    private static let cloud = hex(0xC45A78)
    private static let glints = [hex(0xFFCF7A), hex(0xF39A5B)]

    var body: some View {
        Canvas { context, size in
            let unit = max(3, (min(size.width, size.height) / 70).rounded(.down))
            let columns = Int((size.width / unit).rounded(.up)), rows = Int((size.height / unit).rounded(.up))
            func cell(_ x: Int, _ y: Int, _ width: Int = 1, _ height: Int = 1, _ color: Color) {
                context.fill(Path(CGRect(x: CGFloat(x) * unit, y: CGFloat(y) * unit,
                                         width: CGFloat(width) * unit, height: CGFloat(height) * unit)), with: .color(color))
            }
            /// Bandes horizontales de `top` à `bottom`, avec la trame entre deux bandes.
            func bands(_ colors: [Color], _ top: Int, _ bottom: Int) {
                let height = Double(bottom - top) / Double(colors.count)
                for (index, color) in colors.enumerated() {
                    let start = top + Int((Double(index) * height).rounded())
                    cell(0, start, columns, Int(height.rounded(.up)) + 1, color)
                }
                for index in 1..<colors.count {
                    let y = top + Int((Double(index) * height).rounded())
                    for x in stride(from: 0, to: columns, by: 2) {
                        cell(x, y, 1, 1, colors[index - 1])
                        cell(x + 1, y - 1, 1, 1, colors[index])
                    }
                }
            }

            let horizon = rows * 61 / 100
            bands(Self.sky, 0, horizon)

            // Nuages fins, un peu plus clairs que le ciel (position en part de la largeur et du ciel).
            for (x, y, length) in [(0.08, 0.30, 0.22), (0.55, 0.20, 0.30), (0.30, 0.50, 0.18), (0.70, 0.60, 0.20)] {
                let cx = Int(Double(columns) * x), cy = Int(Double(horizon) * y), l = max(4, Int(Double(columns) * length))
                cell(cx, cy, l, 1, Self.cloud)
                cell(cx + 2, cy - 1, max(1, l - 5), 1, Self.cloud)
            }

            // Soleil : disque coupé par l'horizon, rayé dans sa moitié basse.
            let radius = max(6, min(columns, rows * 52 / 100) / 5)
            let sunX = columns / 2, sunY = horizon - radius * 3 / 10
            for dy in -radius...radius {
                let y = sunY + dy
                guard y < horizon, !(dy > -radius / 3 && y % 3 == 0) else { continue }
                // « + radius » : bord plus rond, sans pixel isolé en haut.
                let half = Int((Double(radius * radius + radius - dy * dy)).squareRoot())
                cell(sunX - half, y, half * 2 + 1, 1, Self.sun)
            }

            // Collines sur l'horizon.
            for x in 0..<columns {
                var top = horizon
                for (peak, height) in [(0.06, 4), (0.26, 2), (0.62, 3), (0.88, 6)] {
                    let y = horizon - height + Int((abs(Double(x) - Double(columns) * peak) * 0.8).rounded())
                    top = min(top, y)
                }
                cell(x, top, 1, horizon - top + 2, Self.hills)
            }

            // Mer et reflet du soleil.
            bands(Self.sea, horizon + 2, rows)
            for line in 0..<12 {
                let y = horizon + 4 + line * 4
                guard y < rows else { break }
                let length = max(2, radius * 2 - line * radius / 6)
                cell(sunX - length / 2 + (line % 2 == 0 ? -1 : 2), y, length, 1, Self.glints[line % 2])
            }
        }
        .allowsHitTesting(false)
    }
}

/// Grille néon qui file vers l'horizon, en bas de l'écran.
private struct PerspectiveGrid: View {
    var body: some View {
        Canvas { context, size in
            let horizon = size.height * 0.64
            let vanishing = CGPoint(x: size.width / 2, y: horizon)
            let fade = Gradient(colors: [Neon.magenta.opacity(0), Neon.magenta.opacity(0.22)])
            let shading = GraphicsContext.Shading.linearGradient(fade, startPoint: CGPoint(x: 0, y: horizon),
                                                                 endPoint: CGPoint(x: 0, y: size.height))
            var lines = Path()
            for i in -12...12 {
                let x = size.width / 2 + CGFloat(i) * size.width / 7
                lines.move(to: vanishing)
                lines.addLine(to: CGPoint(x: x, y: size.height))
            }
            var y = horizon + 4
            var step: CGFloat = 5
            while y < size.height {
                lines.move(to: CGPoint(x: 0, y: y))
                lines.addLine(to: CGPoint(x: size.width, y: y))
                step *= 1.32
                y += step
            }
            context.stroke(lines, with: shading, lineWidth: 1)
            // Ligne d'horizon lumineuse.
            var horizonLine = Path()
            horizonLine.move(to: CGPoint(x: 0, y: horizon))
            horizonLine.addLine(to: CGPoint(x: size.width, y: horizon))
            context.stroke(horizonLine, with: .color(Neon.magenta.opacity(0.18)), lineWidth: 1.5)
        }
        .allowsHitTesting(false)
    }
}

/// Fines lignes horizontales, comme un vieil écran.
private struct Scanlines: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            var y: CGFloat = 0
            while y < size.height {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                y += 3
            }
            context.fill(lines, with: .color(.black.opacity(0.18)))
        }
        .allowsHitTesting(false)
    }
}

/// Fond du thème Liquid Glass : neuf taches de couleur fondues (dégradé maillé), en sombre bleu nuit, violet, sarcelle
/// et braise, en clair des pastels. Immobile : dessiné une fois (redessiné seulement si la taille ou le mode change).
/// macOS 14 : quatre halos à la place (le dégradé maillé demande macOS 15).
private struct GlassBackdrop: View {
    @Environment(\.colorScheme) private var scheme

    private static func hex(_ value: Int) -> Color {
        Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    private static let dark = [0x1B2366, 0x3A1C78, 0x0B5F8F,
                               0x5E1F6E, 0x111538, 0x16708A,
                               0x0A0E2C, 0x7A2860, 0xB4583A].map(hex)
    private static let light = [0xC4D4FF, 0xE4D2FF, 0xB8E8F6,
                                0xFFD3E6, 0xF3F5FF, 0xC4F0E2,
                                0xD6E0FF, 0xFFDFC8, 0xF8CDE0].map(hex)

    var body: some View {
        Self.backdrop(scheme == .dark ? Self.dark : Self.light)
    }

    /// Choix du dessin hors du constructeur de vues (son test de version n'est pas sûr sur un système plus ancien).
    private static func backdrop(_ colors: [Color]) -> AnyView {
        if #available(iOS 18.0, macOS 15.0, *) {
            return AnyView(MeshGradient(width: 3, height: 3,
                                        points: [[0, 0], [0.5, 0], [1, 0],
                                                 [0, 0.45], [0.42, 0.55], [1, 0.4],
                                                 [0, 1], [0.6, 1], [1, 1]],
                                        colors: colors))
        }
        return AnyView(ZStack {
            colors[4]
            RadialGradient(colors: [colors[0], .clear], center: .topLeading, startRadius: 0, endRadius: 520)
            RadialGradient(colors: [colors[2], .clear], center: .topTrailing, startRadius: 0, endRadius: 480)
            RadialGradient(colors: [colors[3], .clear], center: .leading, startRadius: 0, endRadius: 420)
            RadialGradient(colors: [colors[8], .clear], center: .bottomTrailing, startRadius: 0, endRadius: 520)
        })
    }
}

extension View {
    /// Verre Liquid Glass d'Apple dans `shape` (iOS 26, macOS 26) : teinté de `tint`, qui réagit au toucher si
    /// `interactive`. Avant : flou du système, voile de la teinte, liseré clair et ombre douce. Jamais sur un jeu en marche.
    @ViewBuilder
    func liquidGlass(_ shape: some Shape, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint.opacity(0.55)) }
                }
            }
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.06)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8))
            .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
        }
    }

    /// Cadre du thème : couleur `fill` et liseré `stroke` dans la forme du thème, ou en Liquid Glass le rôle `glass`.
    func themedFrame(_ cut: CGFloat, fill: some ShapeStyle, stroke: some ShapeStyle, lineWidth: CGFloat = 1,
                     glass: GlassRole) -> some View {
        modifier(ThemedFrame(cut: cut, fill: AnyShapeStyle(fill), stroke: AnyShapeStyle(stroke), lineWidth: lineWidth,
                             role: glass))
    }
}

/// Rôle d'un cadre dans le thème Liquid Glass. Le verre ne se pose pas sur du verre : dans un panneau de verre (menu
/// pause), les boutons prennent un voile léger (`inner`) ou la couleur pleine (`accent`).
enum GlassRole {
    /// Grand cadre de verre, immobile (menu pause, messages, fenêtre des nouveautés).
    case panel
    /// Bouton ou champ posé sur le fond : verre qui réagit au toucher.
    case control
    /// Bouton principal ou choix allumé : verre teinté qui réagit au toucher.
    case tinted(Color)
    /// Bouton dans un panneau de verre : voile léger.
    case inner
    /// Bouton principal dans un panneau de verre : couleur pleine.
    case accent(Color)
    /// Pas de verre : le cadre des autres thèmes (messages pendant une partie).
    case solid
}

private struct ThemedFrame: ViewModifier {
    let cut: CGFloat
    let fill: AnyShapeStyle
    let stroke: AnyShapeStyle
    let lineWidth: CGFloat
    let role: GlassRole

    func body(content: Content) -> some View {
        let shape = Chamfer(cut: cut)
        if AppTheme.current == .glass {
            switch role {
            case .panel: content.liquidGlass(shape)
            case .control: content.liquidGlass(shape, interactive: true)
            case .tinted(let color): content.liquidGlass(shape, tint: color, interactive: true)
            case .inner: content.background(shape.fill(Neon.text.opacity(0.08)))
            case .accent(let color): content.background(shape.fill(color))
            case .solid: content.background(shape.fill(fill)).overlay(shape.stroke(stroke, lineWidth: lineWidth))
            }
        } else {
            content.background(shape.fill(fill)).overlay(shape.stroke(stroke, lineWidth: lineWidth))
        }
    }
}

/// Groupe de verres voisins (pastilles des consoles, boutons du haut) : en Liquid Glass sur iOS 26, ils partagent le
/// même rendu (moins de travail pour la carte graphique) et se fondent l'un dans l'autre quand ils se touchent
/// presque ; sinon le contenu tel quel.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat?
    @ViewBuilder let content: Content

    var body: some View {
        if AppTheme.current == .glass {
            if #available(iOS 26.0, macOS 26.0, *) {
                GlassEffectContainer(spacing: spacing) { content }
            } else {
                content
            }
        } else {
            content
        }
    }
}

/// Étiquette de console (« N64 ») aux couleurs néon.
struct SystemBadge: View {
    let system: GameSystem
    var size: CGFloat = 10

    var body: some View {
        Text(system.badgeName)
            .font(.display(size, weight: 900))
            .tracking(1)
            .foregroundStyle(Neon.onConsole)
            .padding(.horizontal, size * 0.7)
            .padding(.vertical, size * 0.35)
            .background(Chamfer(cut: size * 0.5).fill(system.neon))
            .neonGlow(system.neon, radius: 6)
    }
}

/// Bouton rond cerclé de néon (barre du haut).
struct NeonIconButton: View {
    let systemName: String
    var color: Color = Neon.cyan
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(color)
                .frame(width: 42, height: 42)
                .themedFrame(10, fill: color.opacity(0.08), stroke: color.opacity(0.7), glass: .control)
                .neonGlow(color, radius: 6)
        }
        .buttonStyle(.plain)
    }
}

/// Titre de rubrique : barre lumineuse, nom en Orbitron, trait qui s'estompe, compteur.
struct NeonSectionTitle: View {
    let text: String
    let color: Color
    var count: Int?

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(color).frame(width: 4, height: 18).neonGlow(color, radius: 6)
            Text(text)
                .font(.display(14, weight: 800))
                .tracking(2)
                .foregroundStyle(Neon.text)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .layoutPriority(1)
            LinearGradient(colors: [color.opacity(0.6), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
            if let count {
                Text(String(format: "%02d", count))
                    .font(Neon.mono(12, weight: .bold))
                    .foregroundStyle(color)
            }
        }
    }
}

/// Message temporaire en bas de l'écran (pendant une partie : `inGame`, jamais en verre).
struct ToastView: View {
    let text: String
    var inGame = false

    var body: some View {
        Text(text)
            .font(Neon.mono(13, weight: .semibold))
            .foregroundStyle(Neon.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .themedFrame(8, fill: Neon.panel.opacity(0.95), stroke: Neon.cyan.opacity(0.7), glass: inGame ? .solid : .panel)
            .neonGlow(Neon.cyan, radius: 6)
            .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
