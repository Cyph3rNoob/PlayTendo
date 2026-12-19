// Fabrique l'icône Liquid Glass de PlayTendo (Icon Composer, iOS 26 et plus) à partir de art/logo-source.jpg,
// sans rien redessiner : les vrais pixels du logo sont découpés en calques.
//   - fond.png : le logo entier, comme l'icône classique (scripts/make_icon.swift : coins blancs remplacés) ;
//   - manette-gauche.png / manette-droite.png : les mêmes pixels, limités à chaque manette (contour néon compris).
// Superposés, les calques redonnent exactement le logo ; iOS ajoute le verre (reflets, profondeur) sur les manettes
// et fabrique les versions sombre, claire et teintée.
// Découpage d'une manette : la bande colorée de son néon (rouge à gauche, bleue à droite) entoure son corps ; ce que
// l'extérieur de l'image n'atteint pas sans la traverser est le corps, élargi ensuite pour couvrir le tube néon.
//   swift scripts/make_glass_icon.swift app/PlayTendo/AppIconGlass.icon [dossier des aperçus]   (depuis la racine)
// Icône de l'iPhone et de l'iPad (ASSETCATALOG_COMPILER_APPICON_NAME = AppIconGlass) ; Xcode en tire aussi les images
// plates d'iOS 18. Le Mac garde AppIcon.appiconset (scripts/make_mac_icon.swift).
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let source = "art/logo-source.jpg"
guard CommandLine.arguments.count > 1 else { fatalError("Indique le dossier .icon à remplir") }
let output = CommandLine.arguments[1] + "/Assets"
let previewFolder = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : nil

guard let imageSource = CGImageSourceCreateWithURL(URL(fileURLWithPath: source) as CFURL, nil),
      let logo = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
    fatalError("Logo introuvable : \(source)")
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

/// Le logo à plat, exactement comme scripts/make_icon.swift (fond des coins en dégradé, carré arrondi à 21,5 %).
func renderLogo() -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: size * size * 4)
    pixels.withUnsafeMutableBytes { buffer in
        let ctx = CGContext(data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: size * 4, space: space,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let s = CGFloat(size)
        let gradient = CGGradient(colorsSpace: space, colors: [color(0x160100), color(0x000000), color(0x01071F)] as CFArray,
                                  locations: [0, 0.5, 1])!
        ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: s, y: 0), options: [])
        let radius = s * 0.215
        ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s), cornerWidth: radius,
                           cornerHeight: radius, transform: nil))
        ctx.clip()
        ctx.interpolationQuality = .high
        ctx.draw(logo, in: CGRect(x: 0, y: 0, width: s, height: s))
    }
    return pixels
}

let logoPixels = renderLogo()   // rangées du haut vers le bas (mémoire d'un CGContext)

@inline(__always) func rgb(_ x: Int, _ y: Int) -> (Int, Int, Int) {
    let i = (y * size + x) * 4
    return (Int(logoPixels[i]), Int(logoPixels[i + 1]), Int(logoPixels[i + 2]))
}

/// Distance (chanfrein 3-4, en pixels) de chaque pixel vrai au plus proche pixel faux.
func distanceInside(_ mask: [Bool]) -> [Float] {
    let big: Float = 1e9
    var d = mask.map { $0 ? big : 0 }
    for y in 0..<size {
        for x in 0..<size where d[y * size + x] > 0 {
            var v = d[y * size + x]
            if x > 0 { v = min(v, d[y * size + x - 1] + 3) }
            if y > 0 {
                v = min(v, d[(y - 1) * size + x] + 3)
                if x > 0 { v = min(v, d[(y - 1) * size + x - 1] + 4) }
                if x < size - 1 { v = min(v, d[(y - 1) * size + x + 1] + 4) }
            }
            d[y * size + x] = v
        }
    }
    for y in stride(from: size - 1, through: 0, by: -1) {
        for x in stride(from: size - 1, through: 0, by: -1) where d[y * size + x] > 0 {
            var v = d[y * size + x]
            if x < size - 1 { v = min(v, d[y * size + x + 1] + 3) }
            if y < size - 1 {
                v = min(v, d[(y + 1) * size + x] + 3)
                if x < size - 1 { v = min(v, d[(y + 1) * size + x + 1] + 4) }
                if x > 0 { v = min(v, d[(y + 1) * size + x - 1] + 4) }
            }
            d[y * size + x] = v
        }
    }
    return d.map { $0 / 3 }
}

/// Pixels atteints depuis le bord de l'image sans traverser `wall`.
func reachedFromBorder(_ wall: [Bool]) -> [Bool] {
    var seen = [Bool](repeating: false, count: size * size)
    var stack: [Int] = []
    for i in 0..<size {
        for p in [i, (size - 1) * size + i, i * size, i * size + size - 1] where !wall[p] && !seen[p] {
            seen[p] = true
            stack.append(p)
        }
    }
    while let p = stack.popLast() {
        let x = p % size, y = p / size
        for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < size && ny < size {
            let q = ny * size + nx
            if !wall[q] && !seen[q] {
                seen[q] = true
                stack.append(q)
            }
        }
    }
    return seen
}

/// Plus grande pièce d'un seul tenant.
func largestPiece(_ mask: [Bool]) -> [Bool] {
    var label = [Int32](repeating: 0, count: size * size)
    var best: Int32 = 0, bestCount = 0, current: Int32 = 0
    for start in 0..<(size * size) where mask[start] && label[start] == 0 {
        current += 1
        var count = 0
        var stack = [start]
        label[start] = current
        while let p = stack.popLast() {
            count += 1
            let x = p % size, y = p / size
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && ny >= 0 && nx < size && ny < size {
                let q = ny * size + nx
                if mask[q] && label[q] == 0 {
                    label[q] = current
                    stack.append(q)
                }
            }
        }
        if count > bestCount { bestCount = count; best = current }
    }
    return label.map { $0 == best }
}

/// Une manette : `isWall` dit si un pixel appartient à la bande colorée de son néon (rouge ou bleue, présente des deux
/// côtés du trait blanc). L'intérieur (pixels hors paroi que l'extérieur n'atteint pas) est le corps de la manette ;
/// il est ouvert (rayons retirés), réduit à sa plus grande pièce, puis élargi de `grow` pixels pour recouvrir tout le
/// tube néon. L'éclair du milieu, hors de la manette, n'est pas pris. Seule la zone x ∈ `columns` est regardée.
/// Rend l'opacité (0…1) du calque.
func controllerMask(columns: Range<Int>, opening: Float, grow: Float, isWall: (Int, Int, Int) -> Bool) -> [Float] {
    var wall = [Bool](repeating: true, count: size * size)
    for y in 0..<size {
        for x in columns {
            let (r, g, b) = rgb(x, y)
            wall[y * size + x] = isWall(r, g, b)
        }
    }
    // Hors de `columns` : ni paroi ni intérieur (l'extérieur y passe).
    for y in 0..<size {
        for x in 0..<size where !columns.contains(x) { wall[y * size + x] = false }
    }
    let outside = reachedFromBorder(wall)
    var shape = (0..<(size * size)).map { !outside[$0] && !wall[$0] }
    let core = distanceInside(shape).map { $0 > opening }
    shape = distanceInside(core.map { !$0 }).map { $0 <= opening + 0.5 }
    shape = largestPiece(shape)
    shape = distanceInside(shape.map { !$0 }).map { $0 <= grow }
    // Bord adouci sur un pixel (anticrénelage).
    let inside = distanceInside(shape), outsideDistance = distanceInside(shape.map { !$0 })
    return (0..<(size * size)).map { i in
        let signed = shape[i] ? inside[i] : -outsideDistance[i]
        return max(0, min(1, signed + 0.5))
    }
}

// Mesures sur le logo (rangée 600) : à gauche, halo rouge, trait blanc (x 140-144), bande rouge, puis le corps
// noir teinté de rouge (x ≥ 159) ; à droite, corps blanc (x ≤ 896), bande bleue, trait blanc (905-908), halo bleu.
// Paroi = rouge (ou bleu) nettement dominant ; `grow` = distance du bord du corps au bord extérieur du tube.
let middle = size / 2
let left = controllerMask(columns: 0..<(middle + 24), opening: 6, grow: 24) { r, g, b in r - max(g, b) > 50 }
let right = controllerMask(columns: (middle - 24)..<size, opening: 6, grow: 16) { r, g, b in b - r > 50 }

func save(_ pixels: [UInt8], opaque: Bool, to path: String) {
    var data = pixels
    let image: CGImage = data.withUnsafeMutableBytes { buffer in
        let ctx = CGContext(data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: size * 4, space: space,
                            bitmapInfo: (opaque ? CGImageAlphaInfo.noneSkipLast : CGImageAlphaInfo.premultipliedLast).rawValue)!
        return ctx.makeImage()!
    }
    let url = URL(fileURLWithPath: path)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("Écriture impossible : \(path)") }
    print("OK  \(path)")
}

/// Pixels du logo multipliés par une opacité (prémultipliés).
func cutout(_ alpha: [Float]) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: size * size * 4)
    for i in 0..<(size * size) where alpha[i] > 0 {
        let a = alpha[i]
        pixels[i * 4] = UInt8((Float(logoPixels[i * 4]) * a).rounded())
        pixels[i * 4 + 1] = UInt8((Float(logoPixels[i * 4 + 1]) * a).rounded())
        pixels[i * 4 + 2] = UInt8((Float(logoPixels[i * 4 + 2]) * a).rounded())
        pixels[i * 4 + 3] = UInt8((255 * a).rounded())
    }
    return pixels
}

try? FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
// Réglages Icon Composer : fond sans verre ; manettes en verre, reflets et lumière propres à chacune, ombre légère,
// pas de transparence (les couleurs du logo restent pleines en mode normal).
let settings = #"""
{
  "groups" : [
    {
      "blend-mode" : "normal",
      "hidden" : false,
      "layers" : [
        {
          "glass" : true,
          "hidden" : false,
          "image-name" : "manette-gauche.png",
          "name" : "manette-gauche"
        },
        {
          "glass" : true,
          "hidden" : false,
          "image-name" : "manette-droite.png",
          "name" : "manette-droite"
        }
      ],
      "lighting" : "individual",
      "name" : "Manettes",
      "shadow" : {
        "kind" : "neutral",
        "opacity" : 0.5
      },
      "specular" : true,
      "translucency" : {
        "enabled" : false,
        "value" : 0
      }
    },
    {
      "blend-mode" : "normal",
      "hidden" : false,
      "layers" : [
        {
          "glass" : false,
          "hidden" : false,
          "image-name" : "fond.png",
          "name" : "fond"
        }
      ],
      "lighting" : "combined",
      "name" : "Fond",
      "shadow" : {
        "kind" : "none",
        "opacity" : 0
      },
      "specular" : false,
      "translucency" : {
        "enabled" : false,
        "value" : 0
      }
    }
  ],
  "supported-platforms" : {
    "squares" : "shared"
  }
}
"""#
try! (settings + "\n").write(toFile: CommandLine.arguments[1] + "/icon.json", atomically: true, encoding: .utf8)
print("OK  \(CommandLine.arguments[1])/icon.json")
save(logoPixels, opaque: true, to: "\(output)/fond.png")
save(cutout(left), opaque: false, to: "\(output)/manette-gauche.png")
save(cutout(right), opaque: false, to: "\(output)/manette-droite.png")

// Aperçu des découpes : logo assombri, manettes en pleine lumière, liseré vert au bord de chaque masque.
if let folder = previewFolder {
    var preview = [UInt8](repeating: 255, count: size * size * 4)
    for i in 0..<(size * size) {
        let a = max(left[i], right[i])
        let edge = (a > 0.05 && a < 0.95)
        for c in 0..<3 {
            let v = Float(logoPixels[i * 4 + c])
            preview[i * 4 + c] = edge ? (c == 1 ? 255 : 0) : UInt8(v * (0.25 + 0.75 * a))
        }
    }
    save(preview, opaque: true, to: "\(folder)/apercu-decoupe.png")
}
