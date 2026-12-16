#if os(iOS)
import SwiftUI
import UIKit

/// Skin importé posé sur l'écran de jeu. L'image du skin se dessine PAR-DESSUS les écrans du jeu : elle laisse des
/// « fenêtres » transparentes là où le jeu doit se voir (une grille LCD peut ainsi passer devant l'image). Ses zones
/// (boutons, croix, sticks) sont touchées par `TouchControlsView`.
struct SkinPlacement: Equatable {
    /// Image du skin (PDF ou PNG) et son cadre, en points de l'écran de jeu.
    let image: URL
    let frame: CGRect
    /// Le skin permet de régler sa transparence.
    let translucent: Bool
    /// Écrans du jeu (et bouton menu de PlayTendo si le skin n'en a pas).
    let layout: ControlLayout
    /// Zones à toucher du skin, en points de l'écran de jeu.
    let zones: [SkinZone]
}

/// Ce qu'un bouton de skin demande à l'app plutôt qu'à la console.
enum SkinCommand: Hashable {
    case menu, quickSave, quickLoad, toggleFastForward, reverseScreens
    /// Avance rapide tant que le bouton est tenu.
    case fastForward
}

/// Une zone à toucher du skin.
struct SkinZone: Equatable {
    enum Kind: Equatable {
        /// Boutons appuyés ensemble (« a », [« l », « r »]…), ou une commande de l'app (menu, sauvegarde rapide…).
        case press(Set<TouchInput>, command: SkinCommand?)
        /// Croix ou boutons C : la direction dépend de la place du doigt dans la zone (diagonales comprises).
        case directional(up: TouchInput, down: TouchInput, left: TouchInput, right: TouchInput)
        /// Stick analogique (0 = gauche, 1 = droit) et l'image de sa tête, si le skin en donne une.
        case stick(Int, thumb: URL?, thumbSize: CGSize)
        /// Image seule (bouton que PlayTendo n'utilise pas) : montrée, jamais touchée.
        case decoration
    }
    /// Image posée sur l'écran (fichier du skin et cadre en points).
    struct Picture: Equatable {
        let url: URL
        let frame: CGRect
    }
    let kind: Kind
    /// Cadre dessiné par le skin.
    let frame: CGRect
    /// Cadre élargi par les marges du skin (`extendedEdges`) : un doigt un peu à côté appuie quand même.
    let hitFrame: CGRect
    /// Manic EMU : image du bouton (sur `frame`, elle s'enfonce quand on l'appuie) et socle du stick.
    var picture: Picture? = nil
    var background: Picture? = nil
    /// Croix dessinée en stick (Manic EMU : zone haut/bas/gauche/droite avec une tête de stick) : image de la tête,
    /// qui suit le doigt ; le jeu reçoit les directions de la croix.
    struct Thumb: Equatable {
        let url: URL
        let size: CGSize
    }
    var thumb: Thumb? = nil
}

enum SkinLayout {
    /// Place le skin choisi pour l'écran `bounds` (tout l'écran, marges comprises). Nil si le skin ne prévoit pas cette
    /// orientation : les boutons de PlayTendo servent alors. `swapped` : DS et 3DS, les deux écrans échangés.
    static func make(_ entry: SkinLibrary.Entry, bounds: CGRect, safe: UIEdgeInsets, aspect: CGFloat,
                     swapped: Bool = false) -> SkinPlacement? {
        guard bounds.width > 0, bounds.height > 0,
              let representation = representation(of: entry.info, for: bounds.size) else { return nil }
        let mapping = representation.mappingSize
        // Le skin garde ses proportions : aussi grand que l'écran le permet, centré en largeur ; un skin moins haut
        // que l'écran (manette seule, en portrait) se pose en bas, le jeu prend la place au-dessus.
        let scale = min(bounds.width / mapping.width, bounds.height / mapping.height)
        let size = CGSize(width: mapping.width * scale, height: mapping.height * scale)
        let portrait = bounds.height >= bounds.width
        let originY = portrait ? bounds.maxY - size.height : bounds.midY - size.height / 2
        let frame = CGRect(x: bounds.midX - size.width / 2, y: originY, width: size.width, height: size.height)
        func place(_ rect: CGRect) -> CGRect {
            CGRect(x: frame.minX + rect.minX * scale, y: frame.minY + rect.minY * scale,
                   width: rect.width * scale, height: rect.height * scale)
        }

        var layout = ControlLayout()
        if representation.screens.isEmpty {
            // Pas d'écran prévu par le skin : l'image du jeu, à son format, dans la place libre (au-dessus d'un skin
            // posé en bas, sinon tout l'écran derrière un skin transparent).
            let usable = bounds.inset(by: safe)
            let area = portrait && frame.minY > usable.minY + 40
                ? CGRect(x: usable.minX, y: usable.minY, width: usable.width, height: frame.minY - usable.minY)
                : usable
            var width = area.width, height = width / max(aspect, 0.1)
            if height > area.height { height = area.height; width = height * aspect }
            let rect = CGRect(x: area.midX - width / 2, y: area.midY - height / 2, width: width, height: height)
            layout.screens = [ScreenPlacement(frame: rect, source: ControlLayout.fullImage, isTouch: false)]
        } else {
            // Repère de `inputFrame` : la taille de l'image du moteur pour cette console, ou plus si le skin la donne
            // plus grande (Ultra64 : 640 × 480 pour la N64).
            let reference = referenceSize(entry.info.system, screens: representation.screens)
            let touch = entry.info.system == .nds || entry.info.system == .n3ds
            // DS et 3DS : écran du haut ou du bas selon la place de `inputFrame`, découpé comme les boutons de PlayTendo.
            // Les skins Manic EMU de 3DS donnent des `inputFrame` d'un autre repère que l'image d'Azahar (400 × 480,
            // écran du bas centré) — New Atomic 3DS : 300 × 400 en portrait, valeurs de DS en paysage — : lus tels
            // quels, l'écran du haut débordait sur celui du bas.
            let topY = representation.screens.compactMap { $0.inputFrame?.minY }.min() ?? 0
            layout.screens = representation.screens.map { screen in
                if touch && representation.screens.count == 2, let input = screen.inputFrame {
                    let top = input.minY <= topY
                    let source = top ? ControlLayout.topScreen
                        : (entry.info.system == .n3ds ? ControlLayout.bottomScreen3DS : ControlLayout.bottomScreen)
                    return ScreenPlacement(frame: place(screen.outputFrame), source: source, isTouch: !top)
                }
                let input = screen.inputFrame ?? CGRect(origin: .zero, size: reference)
                let source = CGRect(x: input.minX / reference.width, y: input.minY / reference.height,
                                    width: input.width / reference.width, height: input.height / reference.height)
                    .intersection(ControlLayout.fullImage)
                return ScreenPlacement(frame: place(screen.outputFrame), source: source.isNull ? ControlLayout.fullImage : source,
                                       isTouch: touch && source.minY >= 0.49)
            }
            // Écrans échangés (menu pause ou bouton du skin) : chaque cadre montre l'autre écran.
            if swapped && layout.screens.count == 2 {
                let first = layout.screens[0]
                layout.screens[0].source = layout.screens[1].source
                layout.screens[0].isTouch = layout.screens[1].isTouch
                layout.screens[1].source = first.source
                layout.screens[1].isTouch = first.isTouch
            }
        }
        layout.gameRect = layout.screens.map(\.frame).reduce(CGRect.null) { $0.union($1) }

        // Zones à toucher. Marges d'une zone : les siennes, sinon celles de la disposition.
        var zones: [SkinZone] = []
        for item in representation.items {
            let edges = item.extendedEdges ?? representation.extendedEdges
            let extended = CGRect(x: item.frame.minX - edges.left, y: item.frame.minY - edges.top,
                                  width: item.frame.width + edges.left + edges.right,
                                  height: item.frame.height + edges.top + edges.bottom)
            let picture = item.asset.map { SkinZone.Picture(url: entry.folder.appendingPathComponent($0), frame: place(item.frame)) }
            let background = item.background.map { socle in
                SkinZone.Picture(url: entry.folder.appendingPathComponent(socle.name),
                                 frame: place(CGRect(x: item.frame.midX + socle.offset.x - socle.size.width / 2,
                                                     y: item.frame.midY + socle.offset.y - socle.size.height / 2,
                                                     width: socle.size.width, height: socle.size.height)))
            }
            // Zone inutilisable par PlayTendo : gardée seulement pour son image.
            guard let kind = zoneKind(item, system: entry.info.system, folder: entry.folder, scale: scale)
                ?? (picture != nil ? .decoration : nil) else { continue }
            var thumb: SkinZone.Thumb?
            if case .directional = kind, let head = item.thumbstick, head.size.width > 0, head.size.height > 0 {
                thumb = SkinZone.Thumb(url: entry.folder.appendingPathComponent(head.name),
                                       size: CGSize(width: head.size.width * scale, height: head.size.height * scale))
            }
            zones.append(SkinZone(kind: kind, frame: place(item.frame), hitFrame: place(extended),
                                  picture: picture, background: background, thumb: thumb))
        }

        // Skin sans bouton menu : celui de PlayTendo, en haut à droite (sinon le menu pause serait inaccessible).
        let hasMenu = zones.contains { if case .press(_, .menu?) = $0.kind { true } else { false } }
        if !hasMenu {
            let usable = bounds.inset(by: safe)
            layout.controls = [PlacedControl(element: .menu, frame: CGRect(x: usable.maxX - 46, y: usable.minY + 8,
                                                                           width: 38, height: 38), label: "")]
        }
        return SkinPlacement(image: entry.folder.appendingPathComponent(representation.image), frame: frame,
                             translucent: representation.translucent, layout: layout, zones: zones)
    }

    /// Ce que fait une zone du skin ; nil si PlayTendo ne sait pas quoi en faire (écran tactile, géré par les écrans ;
    /// bouton inconnu).
    private static func zoneKind(_ item: SkinInfo.Item, system: GameSystem, folder: URL, scale: CGFloat) -> SkinZone.Kind? {
        guard let itemKind = item.kind else { return nil }
        switch itemKind {
        case .buttons(let names):
            var inputs = Set<TouchInput>()
            var command: SkinCommand?
            for name in names {
                switch action(name, system: system) {
                case .input(let input)?: inputs.insert(input)
                case .command(let found)?: command = command ?? found
                case .stick?, nil: break
                }
            }
            guard !inputs.isEmpty || command != nil else { return nil }
            // Une commande de l'app passe seule (pas de bouton de la console avec elle).
            return command != nil ? .press([], command: command) : .press(inputs, command: nil)
        case .directional(let up, let down, let left, let right):
            let actions = [up, down, left, right].map { action($0, system: system) }
            if case .stick(let index)? = actions[0] {
                let thumb = item.thumbstick
                return .stick(index, thumb: thumb.map { folder.appendingPathComponent($0.name) },
                              thumbSize: CGSize(width: (thumb?.size.width ?? 0) * scale, height: (thumb?.size.height ?? 0) * scale))
            }
            let inputs = actions.compactMap { action -> TouchInput? in
                if case .input(let input)? = action { return input }
                return nil
            }
            guard inputs.count == 4 else { return nil }
            return .directional(up: inputs[0], down: inputs[1], left: inputs[2], right: inputs[3])
        case .touchScreen:
            return nil
        }
    }

    private enum Action {
        case input(TouchInput)
        case command(SkinCommand)
        /// Une direction d'un stick (0 = gauche, 1 = droit) : la zone entière devient ce stick.
        case stick(Int)
    }

    /// Nom d'une entrée de skin (Delta, Manic EMU) → bouton de PlayTendo pour cette console. Les lettres suivent la
    /// place des boutons (comme le RetroPad) ; N64 : A = B et B = Y du RetroPad, Z = L2 (comme les boutons de l'app).
    private static func action(_ name: String, system: GameSystem) -> Action? {
        let n64 = system == .n64
        switch name.lowercased() {
        case "up": return .input(.button(.up))
        case "down": return .input(.button(.down))
        case "left": return .input(.button(.left))
        case "right": return .input(.button(.right))
        case "a": return .input(.button(n64 ? .b : .a))
        case "b": return .input(.button(n64 ? .y : .b))
        case "x": return .input(.button(.x))
        case "y": return .input(.button(.y))
        case "start": return .input(.button(.start))
        case "select": return .input(.button(.select))
        case "l", "l1": return .input(.button(.l))
        case "r", "r1": return .input(.button(.r))
        case "l2", "zl", "z": return .input(.button(.l2))
        case "r2", "zr": return .input(.button(.r2))
        case "l3": return .input(.button(.l3))
        case "r3", "home": return .input(.button(.r3))
        case "cup": return .input(.c(.up))
        case "cdown": return .input(.c(.down))
        case "cleft": return .input(.c(.left))
        case "cright": return .input(.c(.right))
        case "menu": return .command(.menu)
        case "quicksave": return .command(.quickSave)
        case "quickload": return .command(.quickLoad)
        case "fastforward": return .command(.fastForward)
        case "togglefastforward": return .command(.toggleFastForward)
        case "reversescreens", "swapscreens": return .command(.reverseScreens)
        case let other where other.hasPrefix("analogstick") || other.hasPrefix("leftthumbstick"): return .stick(0)
        case let other where other.hasPrefix("rightthumbstick"): return .stick(1)
        default: return nil
        }
    }

    /// Disposition du skin pour cette orientation, celle dont la forme est la plus proche de l'écran (iPhone bord à
    /// bord, iPhone classique, iPad ; l'iPhone Duo, presque aux proportions d'un iPad, prend ainsi la disposition iPad
    /// quand le skin en a une). À égalité : bord à bord, puis classique, puis iPad.
    static func representation(of info: SkinInfo, for size: CGSize) -> SkinInfo.Representation? {
        let orientation: SkinInfo.Orientation = size.width > size.height ? .landscape : .portrait
        let screenAspect = size.width / size.height
        // Grand écran (iPad, iPhone Duo ouvert : même seuil que `ControlLayout`) : seulement une disposition iPad ;
        // sinon une disposition iPhone. Aucune ne convient → boutons de PlayTendo, déjà faits pour cet écran.
        let device: SkinInfo.Device = min(size.width, size.height) >= 500 ? .ipad : .iphone
        func mismatch(_ representation: SkinInfo.Representation) -> CGFloat {
            abs(log(representation.mappingSize.width / representation.mappingSize.height / screenAspect))
        }
        func cost(_ representation: SkinInfo.Representation) -> CGFloat {
            let order: CGFloat = switch representation.display {
            case .edgeToEdge: 0
            case .standard: 0.001
            default: 0.002
            }
            return mismatch(representation) + order
        }
        let best = info.representations.filter { $0.orientation == orientation && $0.device == device }
            .min { cost($0) < cost($1) }
        guard let best else { return nil }
        // Skin trop étroit pour l'écran (skin iPhone sur le petit écran trapu du Duo plié, 466×678) : il y serait
        // tout petit, avec des bandes vides sur les côtés. Un skin moins haut que l'écran en portrait (manette seule,
        // posée en bas : N64 Ultra64 414×480) ou moins large en paysage reste valable.
        let spread = log(best.mappingSize.width / best.mappingSize.height / screenAspect)
        if orientation == .portrait ? spread < -0.35 : spread > 0.35 { return nil }
        return best
    }

    /// Taille de l'image du moteur dans le repère des skins (documentation de Delta), agrandie si le skin cite plus.
    private static func referenceSize(_ system: GameSystem, screens: [SkinInfo.Screen]) -> CGSize {
        let known: CGSize = switch system {
        case .gb, .gbc: CGSize(width: 160, height: 144)
        case .gba: CGSize(width: 240, height: 160)
        case .nds: CGSize(width: 256, height: 384)
        case .nes: CGSize(width: 256, height: 240)
        case .snes, .n64: CGSize(width: 256, height: 224)
        default: .zero
        }
        let maxX = screens.compactMap { $0.inputFrame?.maxX }.max() ?? 0
        let maxY = screens.compactMap { $0.inputFrame?.maxY }.max() ?? 0
        let size = CGSize(width: max(known.width, maxX), height: max(known.height, maxY))
        return size.width > 0 && size.height > 0 ? size : CGSize(width: 1, height: 1)
    }
}

/// Image d'un skin rendue à la taille de l'écran (PDF net à toutes les tailles, PNG réduit), hors du fil principal.
struct SkinImageView: View {
    let url: URL
    let size: CGSize
    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?

    var body: some View {
        ZStack {
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .interpolation(.high)
            }
        }
        .frame(width: size.width, height: size.height)
        .task(id: "\(url.path)|\(Int(size.width))|\(Int(size.height))|\(displayScale)") {
            let pixels = max(size.width, size.height) * displayScale
            image = await SkinImageCache.shared.image(url, maxPixels: pixels)
        }
    }
}

/// Dernières images de skins rendues (une partie n'en montre qu'une ou deux : portrait et paysage).
actor SkinImageCache {
    static let shared = SkinImageCache()
    private var images: [String: CGImage] = [:]
    private var order: [String] = []

    func image(_ url: URL, maxPixels: CGFloat) -> CGImage? {
        let key = "\(url.path)|\(Int(maxPixels))"
        if let cached = images[key] { return cached }
        guard let image = SkinImage.render(url, maxPixels: maxPixels) else { return nil }
        images[key] = image
        order.append(key)
        if order.count > 4 { images[order.removeFirst()] = nil }
        return image
    }
}
#endif
