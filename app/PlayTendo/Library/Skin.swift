#if os(iOS)
import CoreGraphics
import Foundation
import ImageIO

/// Skin de manette au format Delta (« .deltaskin », repris tel quel par Manic EMU en « .manicskin ») : une archive zip
/// avec un `info.json` et ses images (PDF vectoriel ou PNG). Spécification : wiki de DeltaCore (« Skins ») et
/// Delta-Docs. Le fichier vient d'internet : lecture tolérante (les skins réels contiennent des écarts : réglage
/// rangé au mauvais endroit, fichiers __MACOSX, boutons combinés), mais tout ce qui sert est vérifié.
struct SkinInfo: Equatable {
    let name: String
    let identifier: String
    /// Console du skin (Game Boy et Game Boy Color : `.gbc`, un skin sert aux deux).
    let system: GameSystem
    let representations: [Representation]

    enum Device: String { case iphone, ipad }
    /// iPhone : `standard` (avec bouton d'accueil) ou `edgeToEdge` (écran bord à bord) ; iPad : `standard` ou
    /// `splitView` (fenêtre partagée).
    enum Display: String { case standard, edgeToEdge, splitView }
    enum Orientation: String { case portrait, landscape }

    struct Edges: Equatable {
        var top: CGFloat = 0, bottom: CGFloat = 0, left: CGFloat = 0, right: CGFloat = 0
    }

    /// Une zone à toucher. `frame` et les marges sont dans le repère du skin (`mappingSize`).
    struct Item: Equatable {
        enum Kind: Equatable {
            /// Un ou plusieurs boutons appuyés ensemble (« a », « start », [« l », « r »], « menu », « quickSave »…).
            case buttons([String])
            /// Croix, stick ou boutons C : une entrée par direction.
            case directional(up: String, down: String, left: String, right: String)
            /// Écran tactile de la DS.
            case touchScreen
        }
        /// Nil : zone que PlayTendo ne sait pas utiliser, gardée seulement pour son image (`asset`).
        let kind: Kind?
        let frame: CGRect
        let extendedEdges: Edges?
        /// Image de la tête du stick (fichier de l'archive) et sa taille, dans le repère du skin.
        let thumbstick: (name: String, size: CGSize)?
        /// Manic EMU : image du bouton (« asset » › « normal »), posée sur son cadre par-dessus l'image du skin, qui
        /// n'a alors qu'un emplacement vide (le bouton s'anime quand on l'appuie).
        let asset: String?
        /// Manic EMU : socle du stick (« background »), centré sur la zone et décalé de `offset`.
        let background: (name: String, size: CGSize, offset: CGPoint)?

        static func == (lhs: Item, rhs: Item) -> Bool {
            lhs.kind == rhs.kind && lhs.frame == rhs.frame && lhs.extendedEdges == rhs.extendedEdges
                && lhs.thumbstick?.name == rhs.thumbstick?.name && lhs.thumbstick?.size == rhs.thumbstick?.size
                && lhs.asset == rhs.asset && lhs.background?.name == rhs.background?.name
                && lhs.background?.size == rhs.background?.size && lhs.background?.offset == rhs.background?.offset
        }
    }

    /// Un écran de jeu : la partie de l'image du moteur (`inputFrame`, en pixels ; nil = toute l'image) et sa place
    /// dans le skin (`outputFrame`, repère du skin).
    struct Screen: Equatable {
        let inputFrame: CGRect?
        let outputFrame: CGRect
    }

    struct Representation: Equatable {
        let device: Device
        let display: Display
        let orientation: Orientation
        /// PDF unique (`resizable`) ou PNG en trois tailles (le plus grand présent sert).
        let image: String
        let items: [Item]
        let screens: [Screen]
        let mappingSize: CGSize
        let extendedEdges: Edges
        let translucent: Bool
    }

    /// Fichiers de l'archive dont le skin a besoin (images et têtes de stick).
    var referencedFiles: Set<String> {
        var files = Set<String>()
        for representation in representations {
            files.insert(representation.image)
            for item in representation.items { if let stick = item.thumbstick { files.insert(stick.name) } }
        }
        return files
    }

    var orientations: Set<Orientation> { Set(representations.map(\.orientation)) }

    /// Console d'un identifiant de type de jeu : Delta (`com.rileytestut.delta.game.*`) ou Manic EMU
    /// (`public.aoshuang.game.*`). Nil pour une console absente de PlayTendo.
    static func system(forGameType identifier: String) -> GameSystem? {
        let lower = identifier.lowercased()
        guard lower.hasPrefix("com.rileytestut.delta.game.") || lower.hasPrefix("public.aoshuang.game."),
              let suffix = lower.split(separator: ".").last else { return nil }
        let system: GameSystem? = switch suffix {
        case "nes": .nes
        case "snes": .snes
        case "n64": .n64
        case "gb", "gbc": .gbc
        case "gba": .gba
        case "ds", "nds": .nds
        case "3ds": .n3ds
        case "ps1", "psx": .psx
        case "psp": .psp
        default: nil
        }
        guard let system, system.isAvailable || (system == .gbc && GameSystem.gb.isAvailable) else { return nil }
        return system
    }

    /// Console dont on règle le skin pour un jeu : Game Boy et Game Boy Color partagent les leurs.
    static func skinSystem(for system: GameSystem) -> GameSystem { system == .gb ? .gbc : system }

    enum ParseError: Error { case invalid(String) }

    /// Lit un `info.json`. Erreur avec un message pour l'utilisateur si le skin ne peut pas servir.
    static func parse(_ data: Data) throws -> SkinInfo {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ParseError.invalid(tr("Description du skin illisible (info.json)."))
        }
        // Nom affiché : sans les tirets ou étoiles que certains auteurs mettent devant pour remonter en tête de liste.
        let name = (root["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            .drop { "-–—_*·. ".contains($0) }.trimmingCharacters(in: .whitespaces) ?? ""
        let identifier = (root["identifier"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !identifier.isEmpty else { throw ParseError.invalid(tr("Ce skin n'a pas d'identifiant.")) }
        let gameType = root["gameTypeIdentifier"] as? String ?? ""
        guard let system = Self.system(forGameType: gameType) else {
            throw ParseError.invalid(tr("Console non prise en charge par PlayTendo (\(gameType))."))
        }
        var representations: [Representation] = []
        for (deviceKey, displays) in root["representations"] as? [String: Any] ?? [:] {
            guard let device = Device(rawValue: deviceKey.lowercased()), let displays = displays as? [String: Any] else { continue }
            for (displayKey, orientations) in displays {
                guard let display = Display(caseInsensitive: displayKey), let orientations = orientations as? [String: Any] else { continue }
                for (orientationKey, body) in orientations {
                    guard let orientation = Orientation(rawValue: orientationKey.lowercased()),
                          let body = body as? [String: Any],
                          let representation = parseRepresentation(body, device: device, display: display,
                                                                    orientation: orientation) else { continue }
                    representations.append(representation)
                }
            }
        }
        guard !representations.isEmpty else {
            throw ParseError.invalid(tr("Ce skin ne contient aucune disposition utilisable."))
        }
        return SkinInfo(name: name.isEmpty ? identifier : String(name.prefix(80)), identifier: String(identifier.prefix(200)),
                        system: system, representations: representations)
    }

    private static func parseRepresentation(_ body: [String: Any], device: Device, display: Display,
                                             orientation: Orientation) -> Representation? {
        guard let mapping = size(body["mappingSize"]), mapping.width > 0, mapping.height > 0,
              let assets = body["assets"] as? [String: Any] else { return nil }
        // PDF (« resizable »), sinon le plus grand PNG donné.
        let image = ["resizable", "large", "medium", "small"].lazy.compactMap { assets[$0] as? String }.first { !$0.isEmpty }
        guard let image else { return nil }
        let edgesBody = body["extendedEdges"] as? [String: Any]
        // Écart vu dans de vrais skins : « translucent » rangé dans « extendedEdges ».
        let translucent = (body["translucent"] as? Bool) ?? (edgesBody?["translucent"] as? Bool) ?? false
        let items = (body["items"] as? [[String: Any]] ?? []).prefix(200).compactMap(parseItem)
        var screens = (body["screens"] as? [[String: Any]] ?? []).prefix(4).compactMap { screen -> Screen? in
            guard let output = rect(screen["outputFrame"]) else { return nil }
            return Screen(inputFrame: rect(screen["inputFrame"]), outputFrame: output)
        }
        // Anciens skins : un seul écran, « gameScreenFrame ».
        if screens.isEmpty, let legacy = rect(body["gameScreenFrame"]) {
            screens = [Screen(inputFrame: nil, outputFrame: legacy)]
        }
        return Representation(device: device, display: display, orientation: orientation, image: image, items: items,
                              screens: screens, mappingSize: mapping, extendedEdges: edges(edgesBody) ?? Edges(),
                              translucent: translucent)
    }

    private static func parseItem(_ body: [String: Any]) -> Item? {
        guard let frame = rect(body["frame"]) else { return nil }
        var kind: Item.Kind?
        if let list = body["inputs"] as? [String] {
            let inputs = list.filter { !$0.isEmpty }.prefix(8)
            if !inputs.isEmpty { kind = .buttons(Array(inputs)) }
        } else if let map = body["inputs"] as? [String: String] {
            if map["x"] == "touchScreenX" || map["y"] == "touchScreenY" {
                kind = .touchScreen
            } else if let up = map["up"], let down = map["down"], let left = map["left"], let right = map["right"] {
                kind = .directional(up: up, down: down, left: left, right: right)
            }
        }
        var thumbstick: (name: String, size: CGSize)?
        if let stick = body["thumbstick"] as? [String: Any], let name = stick["name"] as? String, !name.isEmpty,
           let width = number(stick["width"]), let height = number(stick["height"]), width > 0, height > 0 {
            thumbstick = (name, CGSize(width: width, height: height))
        }
        // Image du bouton : { "normal": "btn-a.pdf" } (ou directement le nom du fichier).
        let assetName = (body["asset"] as? [String: Any])?["normal"] as? String ?? body["asset"] as? String
        let asset = assetName.flatMap(fileName)
        var background: (name: String, size: CGSize, offset: CGPoint)?
        if let socle = body["background"] as? [String: Any], let name = (socle["name"] as? String).flatMap(fileName),
           let width = number(socle["width"]), let height = number(socle["height"]), width > 0, height > 0 {
            background = (name, CGSize(width: width, height: height),
                          CGPoint(x: number(socle["offsetX"]) ?? 0, y: number(socle["offsetY"]) ?? 0))
        }
        // Une zone sans entrée utilisable ne sert que si elle a une image à montrer.
        guard kind != nil || asset != nil else { return nil }
        return Item(kind: kind, frame: frame, extendedEdges: edges(body["extendedEdges"] as? [String: Any]),
                    thumbstick: thumbstick, asset: asset, background: background)
    }

    /// Nom d'un fichier de l'archive cité par le skin : vide, chemin absolu ou « .. » refusés (le fichier est lu dans
    /// le dossier du skin, jamais ailleurs).
    private static func fileName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !trimmed.hasPrefix("/"), !trimmed.split(separator: "/").contains("..") else { return nil }
        return trimmed
    }

    private static func number(_ value: Any?) -> CGFloat? {
        // Un booléen JSON est aussi un NSNumber : refusé.
        guard let value = value as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
        let double = value.doubleValue
        return double.isFinite && abs(double) < 100_000 ? CGFloat(double) : nil
    }

    private static func size(_ value: Any?) -> CGSize? {
        guard let body = value as? [String: Any], let width = number(body["width"]), let height = number(body["height"]) else { return nil }
        return CGSize(width: width, height: height)
    }

    private static func rect(_ value: Any?) -> CGRect? {
        guard let body = value as? [String: Any], let x = number(body["x"]), let y = number(body["y"]),
              let width = number(body["width"]), let height = number(body["height"]), width > 0, height > 0 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }

    private static func edges(_ body: [String: Any]?) -> Edges? {
        guard let body else { return nil }
        return Edges(top: number(body["top"]) ?? 0, bottom: number(body["bottom"]) ?? 0,
                     left: number(body["left"]) ?? 0, right: number(body["right"]) ?? 0)
    }
}

private extension SkinInfo.Display {
    init?(caseInsensitive key: String) {
        switch key.lowercased() {
        case "standard": self = .standard
        case "edgetoedge": self = .edgeToEdge
        case "splitview": self = .splitView
        default: return nil
        }
    }
}

/// Images des skins : PDF rendu à la taille voulue, PNG réduit. Fichiers venus d'internet : ImageIO et CGPDF lisent,
/// la taille rendue est plafonnée.
enum SkinImage {
    /// Image d'un fichier du skin, son plus grand côté ramené à `maxPixels` au plus.
    static func render(_ url: URL, maxPixels: CGFloat) -> CGImage? {
        url.pathExtension.lowercased() == "pdf" ? renderPDF(url, maxPixels: maxPixels) : renderBitmap(url, maxPixels: maxPixels)
    }

    private static func renderBitmap(_ url: URL, maxPixels: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceShouldCacheImmediately: true,
                                        kCGImageSourceThumbnailMaxPixelSize: max(1, Int(min(maxPixels, 4096)))]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    private static func renderPDF(_ url: URL, maxPixels: CGFloat) -> CGImage? {
        guard let document = CGPDFDocument(url as CFURL), let page = document.page(at: 1) else { return nil }
        let box = page.getBoxRect(.mediaBox)
        guard box.width > 0, box.height > 0 else { return nil }
        let scale = min(maxPixels, 4096) / max(box.width, box.height)
        let width = max(1, Int((box.width * scale).rounded())), height = max(1, Int((box.height * scale).rounded()))
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -box.minX, y: -box.minY)
        context.drawPDFPage(page)
        return context.makeImage()
    }
}
#endif
