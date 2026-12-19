import Foundation

/// Packs de textures HD ajoutés par le joueur (Réglages › Textures HD) : la console est reconnue d'après le contenu,
/// puis le pack est rangé là où son moteur le cherche (`TexturePacks.folders`) :
/// - `hires.txt` → NES (Mesen). Un .zip/.hdn avec hires.txt à la racine est copié tel quel (Mesen le lit et le
///   reconnaît par `<supportedRom>`, sinon par son nom = nom du fichier du jeu) ; sinon décompressé dans un dossier.
/// - `textures.ini` → PSP (PPSSPP) : dossier `<identifiant du jeu>` (nom du dossier, sinon section [games]).
/// - `*_HIRESTEXTURES.hts/.htc` → N64 (GLideN64, dossier cache) ; aussi en fichier seul.
/// - dossier à 16 chiffres hexadécimaux → 3DS (Azahar, identifiant du titre).
/// - images au format Rice (« NOM#… .png ») → N64 (`hires_texture/<nom interne du jeu>`).
/// Même destination = mise à jour (l'ancien est remplacé).
@MainActor
final class TextureImports: ObservableObject {
    static let shared = TextureImports()

    struct Pack: Identifiable, Equatable, Sendable {
        let system: GameSystem
        let name: String
        let url: URL
        let size: Int64
        /// NES seulement : comment Mesen trouvera le jeu du pack.
        var nesLink: NESLink? = nil
        /// PSP, 3DS, N64 : clés (`Game.key`) des jeux de la bibliothèque auxquels le pack s'applique.
        var games: [String] = []
        var id: String { url.path }
    }

    /// Mesen active un pack NES si `hires.txt` donne l'empreinte de la cartouche (`<supportedRom>`), sinon seulement si
    /// le pack porte exactement le nom du fichier du jeu.
    enum NESLink: Equatable, Sendable {
        case fingerprint
        case game(String)
        case unknown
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

    private init() { reload() }

    func packs(for system: GameSystem) -> [Pack] { packs.filter { $0.system == system } }

    func reload() {
        Task {
            let found = await Task.detached(priority: .utility) { Self.scan() }.value
            packs = found
        }
    }

    /// Pack NES sans empreinte : renommé au nom du fichier du jeu choisi (Mesen le cherche sous ce nom).
    func assign(_ pack: Pack, toGame game: String) {
        let destination = pack.url.deletingLastPathComponent()
            .appendingPathComponent(pack.url.pathExtension.isEmpty ? game : game + "." + pack.url.pathExtension)
        guard destination.standardizedFileURL != pack.url.standardizedFileURL else { return }
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: destination.path) { try? fileManager.removeItem(at: destination) }
        do {
            try fileManager.moveItem(at: pack.url, to: destination)
            PTLogLine("Textures HD : pack « \(pack.name) » associé au jeu NES « \(game) »")
        } catch {
            PTLogLine("Textures HD : association de « \(pack.name) » impossible (\(error.localizedDescription))")
        }
        reload()
    }

    /// Noms de fichier (sans extension) des jeux NES de la bibliothèque, pour associer un pack.
    nonisolated static func nesGameNames() -> [String] {
        let extensions = GameSystem.nes.extensions
        guard let walker = FileManager.default.enumerator(at: Paths.games, includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles]) else { return [] }
        var names = Set<String>()
        for case let url as URL in walker where extensions.contains(url.pathExtension.lowercased()) {
            names.insert(url.deletingPathExtension().lastPathComponent)
        }
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func delete(_ pack: Pack) {
        try? FileManager.default.removeItem(at: pack.url)
        PTLogLine("Textures HD : « \(pack.name) » (\(pack.system.name)) supprimé")
        packs.removeAll { $0.id == pack.id }
    }

    // MARK: Liste

    nonisolated private static func scan() -> [Pack] {
        let fileManager = FileManager.default
        var found: [Pack] = []
        let nesGames = Set(nesGameNames())
        for system in [GameSystem.nes, .n64, .psp, .n3ds] {
            let library = system == .nes ? [:] : libraryKeys(for: system)
            for folder in TexturePacks.folders(for: system) {
                let items = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                                  options: [.skipsHiddenFiles])) ?? []
                for item in items {
                    let isFolder = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    var name = item.lastPathComponent
                    switch system {
                    case .nes:
                        guard isFolder || ["zip", "hdn"].contains(item.pathExtension.lowercased()) else { continue }
                        if !isFolder { name = item.deletingPathExtension().lastPathComponent }
                    case .n64 where folder.lastPathComponent == "cache":
                        guard !isFolder, let range = name.range(of: "_HIRESTEXTURES.") else { continue }
                        name = String(name[..<range.lowerBound])
                    default:
                        guard isFolder else { continue }
                    }
                    var pack = Pack(system: system, name: name, url: item, size: size(of: item))
                    if system == .nes {
                        pack.nesLink = knowsRom(item) ? .fingerprint : nesGames.contains(name) ? .game(name) : .unknown
                    } else {
                        pack.games = library[name.uppercased()] ?? []
                    }
                    found.append(pack)
                }
            }
        }
        return found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Jeux de la console dans Jeux, rangés par clé de pack (`GameIdentifier.texturePackKey`) → `Game.key`.
    nonisolated private static func libraryKeys(for system: GameSystem) -> [String: [String]] {
        let extensions = system.extensions
        guard let walker = FileManager.default.enumerator(at: Paths.games, includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles]) else { return [:] }
        var found: [String: [String]] = [:]
        for case let url as URL in walker where extensions.contains(url.pathExtension.lowercased()) {
            guard let key = GameIdentifier.texturePackKey(for: url, system: system) else { continue }
            found[key, default: []].append(Game(url: url, system: system).key)
        }
        return found
    }

    /// Vrai si le hires.txt du pack (dossier, ou .zip/.hdn) donne l'empreinte de la cartouche.
    nonisolated static func knowsRom(_ url: URL) -> Bool {
        var text = ""
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            text = (try? String(contentsOf: url.appendingPathComponent("hires.txt"), encoding: .utf8)) ?? ""
        } else if let reader = try? PTArchiveReader(url: url) {
            while (try? reader.nextEntry()) == true {
                guard reader.entryPath.lowercased() == "hires.txt" else { continue }
                if let data = try? reader.readEntry(withLimit: 8 * 1024 * 1024) { text = String(decoding: data, as: UTF8.self) }
                break
            }
        }
        return text.lowercased().contains("<supportedrom>")
    }

    /// Titre sans les précisions entre parenthèses ou crochets (« Super Mario Bros. (Europe) » → « super mario bros. »).
    nonisolated private static func bareTitle(_ name: String) -> String {
        let cut = name.firstIndex { $0 == "(" || $0 == "[" } ?? name.endIndex
        return name[..<cut].trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// Le seul jeu NES de la bibliothèque au même titre que le pack (nil : aucun ou plusieurs).
    nonisolated private static func matchingNESGame(for name: String) -> String? {
        let title = bareTitle(name)
        let matches = nesGameNames().filter { bareTitle($0) == title }
        return matches.count == 1 ? matches[0] : nil
    }

    nonisolated private static func size(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isDirectoryKey]
        guard (try? url.resourceValues(forKeys: keys).isDirectory) == true else {
            return Int64((try? url.resourceValues(forKeys: keys).fileSize) ?? 0)
        }
        var total: Int64 = 0
        let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        while let item = walker?.nextObject() as? URL {
            total += Int64((try? item.resourceValues(forKeys: keys).fileSize) ?? 0)
        }
        return total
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
                lines.append(result.replaced ? tr("« \(result.name) » mis à jour (\(result.system.name)).")
                                             : tr("« \(result.name) » ajouté (\(result.system.name))."))
                if let note = result.note { lines.append(note) }
                PTLogLine("Textures HD : « \(result.name) » \(result.replaced ? "mis à jour" : "ajouté") pour \(result.system.name) → \(result.destination.lastPathComponent)")
            } catch {
                lines.append("\(fileName) : \(error.localizedDescription)")
                PTLogLine("Textures HD : import de \(fileName) refusé (\(error.localizedDescription))")
            }
        }
        packs = await Task.detached(priority: .utility) { Self.scan() }.value
        return ImportReport(lines: lines, succeeded: anySuccess)
    }

    private struct Installed: Sendable {
        let system: GameSystem
        let name: String
        let destination: URL
        let replaced: Bool
        let note: String?
    }

    /// Ce qu'il faut extraire : les fichiers sous `root` (composants de chemin), rangés dans `destination`.
    private struct Plan {
        let system: GameSystem
        let name: String
        let root: [String]
        let destination: URL
        var note: String?
        /// NES : l'archive est copiée telle quelle (hires.txt à la racine d'un .zip/.hdn).
        var copyArchive = false
        /// N64 (.hts/.htc dans une archive) : seul ce fichier est extrait, posé à `destination`.
        var onlyFile: String?
    }

    nonisolated private static let allowedExtensions: Set<String> =
        ["png", "jpg", "jpeg", "bmp", "dds", "ktx2", "zim", "txt", "ini", "ogg", "wav", "hts", "htc"]
    nonisolated private static let maximumFiles = 300_000

    nonisolated private static func install(_ url: URL) throws -> Installed {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let fileManager = FileManager.default
        let ext = url.pathExtension.lowercased()
        let size = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        let margin: Int64 = 300 * 1024 * 1024
        let free = freeSpace()

        // Pack N64 en un seul fichier (.hts / .htc) : copié dans le dossier cache de GLideN64.
        if ext == "hts" || ext == "htc" {
            guard let range = url.lastPathComponent.range(of: "_HIRESTEXTURES.") else {
                throw ImportError(message: tr("Ce fichier N64 doit s'appeler « NOM DU JEU_HIRESTEXTURES.hts »."))
            }
            guard size + margin <= free else { throw ImportError(message: tr("Pas assez de place libre pour ce pack.")) }
            let folder = TexturePacks.folders(for: .n64)[0]
            try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
            let destination = folder.appendingPathComponent(url.lastPathComponent)
            let replaced = fileManager.fileExists(atPath: destination.path)
            if replaced { try fileManager.removeItem(at: destination) }
            try PTFileCopy.copyItem(at: url, to: destination) { _, _ in true }
            return Installed(system: .n64, name: String(url.lastPathComponent[..<range.lowerBound]),
                             destination: destination, replaced: replaced, note: nil)
        }
        guard ["zip", "hdn", "7z", "rar"].contains(ext) else {
            throw ImportError(message: tr("Choisis un pack de textures (.zip, .7z, .rar, .hdn ou .hts)."))
        }
        guard size + margin <= free else { throw ImportError(message: tr("Pas assez de place libre pour ce pack.")) }

        // 1er passage : la liste des fichiers (et hires.txt / textures.ini lus au passage) pour reconnaître la console.
        var paths: [[String]] = []
        var texts: [String: String] = [:]
        let lister = try PTArchiveReader(url: url)
        while try lister.nextEntry() {
            guard let parts = cleanPath(lister.entryPath) else { continue }
            paths.append(parts)
            guard paths.count <= maximumFiles else { throw ImportError(message: tr("Ce pack contient trop de fichiers.")) }
            let last = parts.last!.lowercased()
            if (last == "hires.txt" || last == "textures.ini") && texts[last] == nil,
               let data = try? lister.readEntry(withLimit: 8 * 1024 * 1024) {
                texts[last] = String(decoding: data, as: UTF8.self)
                texts[last + ".root"] = parts.dropLast().joined(separator: "/")
            }
        }
        let base = url.deletingPathExtension().lastPathComponent
        let plan = try makePlan(paths: paths, texts: texts, archiveName: base, archiveExtension: ext)

        // Rangement (même destination = mise à jour).
        try fileManager.createDirectory(at: plan.destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        let replaced = fileManager.fileExists(atPath: plan.destination.path)
        if plan.copyArchive {
            if replaced { try fileManager.removeItem(at: plan.destination) }
            try PTFileCopy.copyItem(at: url, to: plan.destination) { _, _ in true }
            return Installed(system: plan.system, name: plan.name, destination: plan.destination, replaced: replaced, note: plan.note)
        }

        // 2e passage : décompression des fichiers du pack dans un dossier caché, puis mise en place.
        let staging = plan.destination.deletingLastPathComponent()
            .appendingPathComponent(".import-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: staging) }
        let reader = try PTArchiveReader(url: url)
        var written: Int64 = 0
        let budget = free - margin
        var count = 0
        while try reader.nextEntry() {
            guard let parts = cleanPath(reader.entryPath), parts.count > plan.root.count,
                  Array(parts.prefix(plan.root.count)) == plan.root,
                  allowedExtensions.contains((parts.last! as NSString).pathExtension.lowercased()),
                  plan.onlyFile == nil || parts.count == plan.root.count + 1 && parts.last == plan.onlyFile else { continue }
            let relative = parts.dropFirst(plan.root.count)
            let target = relative.reduce(staging) { $0.appendingPathComponent($1) }
            try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            reader.maximumEntrySize = max(0, budget - written)
            var entryBytes: Int64 = 0
            try reader.extractEntry(to: target) { bytes in
                entryBytes = bytes
                return written + bytes <= budget
            }
            written += entryBytes
            count += 1
        }
        guard count > 0 else { throw ImportError(message: tr("Aucune image trouvée dans ce pack.")) }
        if replaced { try fileManager.removeItem(at: plan.destination) }
        if let only = plan.onlyFile {
            // Fichier .hts/.htc rangé dans le dossier cache : le seul fichier extrait.
            try fileManager.moveItem(at: staging.appendingPathComponent(only), to: plan.destination)
        } else {
            try fileManager.moveItem(at: staging, to: plan.destination)
        }
        return Installed(system: plan.system, name: plan.name, destination: plan.destination, replaced: replaced, note: plan.note)
    }

    nonisolated private static func makePlan(paths: [[String]], texts: [String: String], archiveName: String,
                                             archiveExtension: String) throws -> Plan {
        func components(_ key: String) -> [String] {
            (texts[key] ?? "").split(separator: "/").map(String.init)
        }
        // NES : hires.txt.
        if let hires = texts["hires.txt"] {
            let root = components("hires.txt.root")
            let folder = TexturePacks.folders(for: .nes)[0]
            let knowsGame = hires.lowercased().contains("<supportedrom>")
            // Sans empreinte : nommé comme le fichier du jeu NES de même titre s'il n'y en a qu'un, sinon le joueur
            // choisit le jeu dans la liste (`assign`).
            var name = safeName(root.isEmpty && ["zip", "hdn"].contains(archiveExtension) ? archiveName : root.last ?? archiveName)
            var note: String?
            if !knowsGame {
                if let game = matchingNESGame(for: name) {
                    name = game
                    note = tr("Associé à ton jeu « \(game) ».")
                } else {
                    note = tr("Ce pack ne dit pas pour quel jeu il est fait : touche-le dans la liste pour choisir ton jeu.")
                }
            }
            if root.isEmpty && ["zip", "hdn"].contains(archiveExtension) {
                return Plan(system: .nes, name: name, root: [],
                            destination: folder.appendingPathComponent(name + "." + archiveExtension), note: note, copyArchive: true)
            }
            return Plan(system: .nes, name: name, root: root, destination: folder.appendingPathComponent(name, isDirectory: true),
                        note: note)
        }
        // PSP : textures.ini ; identifiant = nom du dossier, sinon section [games], sinon nom de l'archive.
        if let ini = texts["textures.ini"] {
            let root = components("textures.ini.root")
            let candidates = [root.last, firstPSPGameID(in: ini), archiveName].compactMap { $0 }
            guard let id = candidates.first(where: isPSPGameID) else {
                throw ImportError(message: tr("Identifiant du jeu PSP introuvable dans ce pack (dossier « ULUS12345 »…)."))
            }
            return Plan(system: .psp, name: id.uppercased(), root: root,
                        destination: TexturePacks.folders(for: .psp)[0].appendingPathComponent(id.uppercased(), isDirectory: true))
        }
        // N64 : fichier .hts/.htc dans l'archive.
        if let hts = paths.first(where: { $0.last!.contains("_HIRESTEXTURES.") &&
                                          ["hts", "htc"].contains(($0.last! as NSString).pathExtension.lowercased()) }) {
            let file = hts.last!
            let name = String(file[..<file.range(of: "_HIRESTEXTURES.")!.lowerBound])
            return Plan(system: .n64, name: name, root: Array(hts.dropLast()),
                        destination: TexturePacks.folders(for: .n64)[0].appendingPathComponent(file), onlyFile: file)
        }
        // 3DS : dossier au nom de l'identifiant du titre (16 chiffres hexadécimaux).
        for parts in paths {
            if let index = parts.dropLast().firstIndex(where: isTitleID) {
                let id = parts[index].uppercased()
                return Plan(system: .n3ds, name: id, root: Array(parts.prefix(index + 1)),
                            destination: TexturePacks.folders(for: .n3ds)[0].appendingPathComponent(id, isDirectory: true))
            }
        }
        // N64 au format Rice : images « NOM#… .png » dans un dossier au nom interne du jeu.
        if let rice = paths.first(where: { $0.count >= 2 && $0.last!.contains("#") && $0.last!.lowercased().hasSuffix(".png") }) {
            let root = Array(rice.dropLast())
            let name = root.last!
            return Plan(system: .n64, name: name, root: root,
                        destination: TexturePacks.folders(for: .n64)[1].appendingPathComponent(safeName(name), isDirectory: true))
        }
        throw ImportError(message: tr("Pack non reconnu : il faut un pack HD de Mesen (NES), GLideN64 (N64), PPSSPP (PSP) ou Azahar/Citra (3DS)."))
    }

    /// Chemin d'un fichier de l'archive, nettoyé ; nil pour ce qu'on ignore (« .. », fichiers cachés, __MACOSX).
    nonisolated private static func cleanPath(_ path: String) -> [String]? {
        let parts = path.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
        guard let last = parts.last, !parts.contains(".."), !parts.contains("__MACOSX"), !last.hasPrefix(".") else { return nil }
        return parts
    }

    nonisolated private static func safeName(_ name: String) -> String {
        let cleaned = String(name.map { $0 == "/" || $0 == ":" ? "_" : $0 }.prefix(120)).trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty || cleaned.hasPrefix(".") ? "Pack" : cleaned
    }

    nonisolated private static func isPSPGameID(_ text: String) -> Bool {
        text.range(of: "^[A-Za-z]{4}[0-9]{5}$", options: .regularExpression) != nil
    }

    nonisolated private static func isTitleID(_ text: String) -> Bool {
        text.range(of: "^[0-9A-Fa-f]{16}$", options: .regularExpression) != nil
    }

    /// Premier identifiant de la section [games] de textures.ini (« ULUS10041 = true »).
    nonisolated private static func firstPSPGameID(in ini: String) -> String? {
        var inGames = false
        for line in ini.split(whereSeparator: \.isNewline) {
            let text = line.trimmingCharacters(in: .whitespaces)
            if text.hasPrefix("[") { inGames = text.lowercased() == "[games]"; continue }
            guard inGames, let key = text.split(separator: "=").first else { continue }
            let id = key.trimmingCharacters(in: .whitespaces)
            if isPSPGameID(id) { return id }
        }
        return nil
    }

    nonisolated private static func freeSpace() -> Int64 {
        (try? Paths.documents.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?
            .volumeAvailableCapacityForImportantUsage ?? 0
    }
}
