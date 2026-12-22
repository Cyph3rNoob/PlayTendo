import PhotosUI
#if os(iOS) && PLAYTENDO_APPSTORE
import StoreKit
#endif
import SwiftUI
import UniformTypeIdentifiers

struct LibraryView: View {
#if os(iOS) && PLAYTENDO_APPSTORE
    /// Fenêtre officielle de note d'Apple (moment choisi par `ReviewPrompt`).
    @Environment(\.requestReview) private var requestReview
#endif
    @EnvironmentObject private var library: GameLibrary
    @EnvironmentObject private var metadata: GameMetadata
#if !PLAYTENDO_APPSTORE
    @EnvironmentObject private var jit: JITManager
#endif
    @State private var importing = false
    /// Sélecteur de fichiers ouvert pour la jaquette de ce jeu (sinon : jeux à ajouter). Un seul sélecteur pour les
    /// deux : sur Mac, un second, posé plus bas dans la vue, ne s'ouvrait pas.
    @State private var coverFileGame: Game?
    @State private var showingAbout = false
    @State private var showingSettings = false
#if !PLAYTENDO_APPSTORE
    /// Jeu qui attend l'activation du JIT avant de démarrer.
    @State private var waitingForJIT: Game?
    @State private var jitFailure: JITFailure?
#endif
    @State private var playing: Game?
    @State private var search = ""
    @State private var filter: GameSystem?
    /// Filtre ★ : seulement les favoris (toutes consoles).
    @State private var favoritesOnly = false
    @State private var sectionCache = SectionCache()
    /// Ordre des jeux dans chaque console (les favoris restent en tête).
    @AppStorage(LibrarySort.key) private var sortRaw = LibrarySort.name.rawValue
    @State private var gameToDelete: Game?
    /// Jeu dont on choisit la jaquette dans Photos (menu du jeu › Choisir une jaquette).
    @State private var coverGame: Game?
    @State private var choosingCoverPhoto = false
    @State private var coverPhoto: PhotosPickerItem?
    @State private var coverUnreadable = false
    /// Fiche ouverte (toucher une boîte) ; ce qu'elle demande une fois refermée : jouer ou supprimer.
    @State private var detailGame: Game?
    @State private var afterDetail: DetailAction?

    private enum DetailAction {
        case play(Game), delete(Game)
    }
    /// Langue changée dans les Réglages : le contenu de la bibliothèque est refait aussitôt dans la nouvelle langue.
    @AppStorage(AppLanguage.key) private var language = AppLanguage.automatic
    /// Thème changé dans les Réglages : même chose.
    @AppStorage(AppTheme.key) private var theme = AppTheme.glass
#if os(macOS)
    /// Présentation pas encore vue : un jeu ouvert depuis le Finder est seulement ajouté (elle le cacherait).
    @AppStorage(WelcomeView.seenKey) private var welcomeSeen = 0
#endif

    var body: some View {
        ZStack {
            CyberBackground()
            // Version App Store : la liste s'arrête au-dessus du bandeau de pub, posé sur le fond de l'app (rien si
            // « Retirer les pubs » est acheté, ni tant qu'aucune pub n'est arrivée).
            VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    if library.games.isEmpty {
                        EmptyLibraryView { addGames() }
                            .padding(.top, 30)
                    } else {
                        HStack(spacing: 10) {
                            searchField
                            sortMenu
                        }
                        filterChips
                        if filter == nil, !favoritesOnly, search.isEmpty {
                            let recent = metadata.recentGames(in: library.games)
                            if !recent.isEmpty { continueRow(recent) }
                        }
                        sections
                    }
                }
                .padding(.horizontal, Self.sideMargin)
                .padding(.top, 6)
                .padding(.bottom, 40)
                .id("\(language.rawValue)-\(theme.rawValue)")
            }
#if os(iOS)
            .scrollDismissesKeyboard(.immediately)
#endif
            .refreshable { library.refresh() }
#if PLAYTENDO_APPSTORE
            AdBannerView()
#endif
            }

            // Fondu sombre derrière l'heure et la batterie quand les cartes défilent dessous.
            GeometryReader { proxy in
                LinearGradient(colors: [Neon.background, Neon.background.opacity(0.85), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: proxy.safeAreaInsets.top + 16)
                    .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
        }
        // Jeux : fichiers, archives et dossiers (jeu PS Vita extrait, dossier de jeux) ; jaquette : une image.
        .fileImporter(isPresented: $importing, allowedContentTypes: coverFileGame == nil ? [.item, .folder] : [.image],
                      allowsMultipleSelection: coverFileGame == nil) { result in
            guard case .success(let urls) = result else { return }
            if let game = coverFileGame {
                coverFileGame = nil
                guard let url = urls.first else { return }
                let access = url.startAccessingSecurityScopedResource()
                let data = try? Data(contentsOf: url)
                if access { url.stopAccessingSecurityScopedResource() }
                Task { await applyCover(data, to: game) }
            } else {
                library.importFiles(urls)
            }
        }
        // Bibliothèque relue au retour d'une partie (app compilée avec la PS Vita : un jeu installé a pu quitter Jeux,
        // sa copie installée le remplace).
#if os(iOS)
        .fullScreenCover(item: $playing, onDismiss: {
            library.refresh()
#if PLAYTENDO_APPSTORE
            // Pub plein écran, sinon (moment choisi par ReviewPrompt) la fenêtre de note d'Apple, une fois la
            // partie refermée.
            if !Ads.shared.gameEnded(), ReviewPrompt.gameEnded() {
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    if playing == nil { requestReview() }
                }
            }
#endif
        }) { game in
            EmulatorView(game: game)
        }
#if PLAYTENDO_APPSTORE
        .onChange(of: playing == nil) { _, idle in
            Ads.shared.inGame = !idle
            if !idle { ReviewPrompt.gameStarted() }
        }
#endif
#else
        // Mac : jeux glissés dans la fenêtre depuis le Finder.
        .dropDestination(for: URL.self) { urls, _ in
            guard playing == nil, !urls.isEmpty else { return false }
            library.importFiles(urls)
            return true
        }
        // Barre des menus (PlayTendoApp) : Ajouter des jeux, Réglages.
        .onReceive(NotificationCenter.default.publisher(for: .playTendoImportGames)) { _ in
            if playing == nil { addGames() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .playTendoShowSettings)) { _ in
            if playing == nil { showingSettings = true }
        }
        // Jeux ouverts depuis le Finder : ajoutés, puis lancés (un seul jeu, et aucune partie en cours).
        .onReceive(NotificationCenter.default.publisher(for: FinderOpen.notification)) { _ in openFromFinder() }
        .onAppear(perform: openFromFinder)
        .onChange(of: library.gameToLaunch) { _, game in
            guard let game else { return }
            library.gameToLaunch = nil
            guard playing == nil, !waitingForTurbo, welcomeSeen >= WelcomeView.version else { return }
            showingSettings = false
            showingAbout = false
            play(game)
        }
#endif
        .sheet(isPresented: $showingAbout) {
            AboutView()
        }
        .sheet(item: $detailGame, onDismiss: {
            // Jeu lancé (ou suppression demandée) une fois la fiche refermée : deux fenêtres ne s'ouvrent pas à la fois.
            switch afterDetail {
            case .play(let game): play(game)
            case .delete(let game): gameToDelete = game
            case nil: break
            }
            afterDetail = nil
        }) { game in
            GameDetailView(game: game,
                           onPlay: { afterDetail = .play(game) },
                           onDelete: { afterDetail = .delete(game) })
                .environmentObject(metadata)
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
#if !PLAYTENDO_APPSTORE
        .overlay {
            if let game = waitingForJIT {
                JITActivationView(status: jit.status) {
                    // La préparation continue en arrière-plan : elle servira à la prochaine partie.
                    waitingForJIT = nil
                    launch(game)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: waitingForJIT)
        .alert(tr("Mode turbo non activé"), isPresented: Binding(get: { jitFailure != nil }, set: { if !$0 { jitFailure = nil } }),
               presenting: jitFailure) { failure in
            Button(tr("Réessayer")) { play(failure.game) }
            // Toujours proposé, sauf pour la PS Vita (app compilée avec elle : Vita3K n'a pas d'interpréteur).
            if !JITManager.requires(failure.game.system) {
                Button(tr("Jouer sans JIT")) { launch(failure.game) }
            }
            Button(tr("Annuler"), role: .cancel) {}
        } message: { failure in
            Text(failure.message)
        }
#endif
        .alert(tr("Supprimer ce jeu ?"), isPresented: Binding(get: { gameToDelete != nil }, set: { if !$0 { gameToDelete = nil } }),
               presenting: gameToDelete) { game in
#if PLAYTENDO_VITA
            // PS Vita : ses sauvegardes peuvent partir aussi (sinon gardées pour le réinstaller sans perdre la partie).
            if game.system == .vita {
                Button(tr("Supprimer, garder les sauvegardes")) { library.delete(game) }
                Button(tr("Tout supprimer, sauvegardes comprises"), role: .destructive) {
                    library.delete(game, removingSaves: true)
                }
            } else {
                Button(tr("Supprimer"), role: .destructive) { library.delete(game) }
            }
#else
            Button(tr("Supprimer"), role: .destructive) { library.delete(game) }
#endif
            Button(tr("Annuler"), role: .cancel) {}
        } message: { game in
            Text(deleteMessage(for: game))
        }
        .alert(library.importFailures.count == 1 ? tr("Fichier non ajouté") : tr("Fichiers non ajoutés"),
               isPresented: Binding(get: { !library.importFailures.isEmpty },
                                    set: { if !$0 { library.importFailures = [] } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(library.importFailures.joined(separator: "\n"))
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 10) {
                if let progress = library.importProgress {
                    ImportProgressView(progress: progress, cancelling: library.importCancelRequested) {
                        library.cancelImport()
                    }
                }
                if let message = library.message {
                    ToastView(text: message)
                        .task(id: message) {
                            try? await Task.sleep(nanoseconds: 2_500_000_000)
                            if library.message == message { library.message = nil }
                        }
                }
            }
            .padding(.bottom, 30)
        }
        .animation(.easeInOut(duration: 0.25), value: library.message)
        .animation(.easeInOut(duration: 0.25), value: library.importProgress == nil)
        .animation(.easeInOut(duration: 0.2), value: filter)
        .task(id: library.games) { metadata.update(library.games) }
#if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            library.refresh()
        }
#else
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            if playing == nil { library.refresh() }
        }
        // Partie : par-dessus tout le reste, dans la fenêtre (Échap ouvre le menu pause).
        .overlay {
            if let game = playing {
                EmulatorView(game: game) {
                    playing = nil
                    library.refresh()
                }
            }
        }
#endif
    }

#if PLAYTENDO_VITA
    /// PS Vita, menu du jeu : version (celle de sa mise à jour si elle est installée), DLC installés, et DLC ou mise à
    /// jour rangés dans Jeux qui seront installés au prochain lancement.
    private func vitaContentSummary(for game: Game) -> String? {
        guard let titleID = VitaGame.titleID(of: game.url) else { return nil }
        let installed = VitaGame.installedContent(titleID: titleID)
        let pending = VitaGame.pendingAddons(for: titleID).filter { !$0.isInstalled }.count
        var parts: [String] = []
        if let version = installed.version ?? VitaGame.version(of: game.url) { parts.append(tr("Version \(version)")) }
        if installed.dlcCount > 0 { parts.append(tr("\(installed.dlcCount) DLC")) }
        if pending > 0 { parts.append(tr("\(pending) à installer au prochain lancement")) }
        if VitaGame.rePatchFolder(for: titleID) != nil { parts.append("rePatch") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
#endif

    /// Message de la confirmation de suppression (fichiers associés, sauvegardes).
    private func deleteMessage(for game: Game) -> String {
        let title = metadata.display(for: game).title
#if PLAYTENDO_VITA
        if game.system == .vita {
#if os(iOS)
            return tr("« \(title) » sera supprimé de l'iPhone. Tu peux garder ses sauvegardes, pour le réinstaller sans perdre ta partie, ou les supprimer aussi.")
#else
            return tr("« \(title) » sera supprimé de ce Mac. Tu peux garder ses sauvegardes, pour le réinstaller sans perdre ta partie, ou les supprimer aussi.")
#endif
        }
#endif
        let extra = GameLibrary.files(of: game).count - 1
        let companions = extra == 1 ? tr(" avec son fichier associé")
            : extra > 1 ? tr(" avec ses \(extra) fichiers associés") : ""
#if os(iOS)
        return tr("« \(title) » sera supprimé de l'iPhone\(companions). Ses sauvegardes sont conservées.")
#else
        return tr("« \(title) » sera supprimé de ce Mac\(companions). Ses sauvegardes sont conservées.")
#endif
    }

    /// Une partie attend l'activation du mode turbo.
    private var waitingForTurbo: Bool {
#if PLAYTENDO_APPSTORE
        false
#else
        waitingForJIT != nil
#endif
    }

    private func play(_ game: Game) {
#if PLAYTENDO_APPSTORE
        launch(game)
#else
        guard JITManager.benefits(game.system), jit.method != .off, !jit.isActive else {
            launch(game)
            return
        }
        waitingForJIT = game
        Task {
            do {
                try await jit.activate()
                if waitingForJIT == game {
                    waitingForJIT = nil
                    launch(game)
                }
            } catch {
                if waitingForJIT == game {
                    waitingForJIT = nil
                    let slow = JITManager.requires(game.system)
                        ? tr("\n\nSans turbo, la \(game.system.name) ne peut pas démarrer.")
                        : [.ps2, .gameCube, .wii, .n3ds].contains(game.system)
                        ? tr("\n\nSans turbo, la \(game.system.name) est très lente (injouable).") : ""
                    jitFailure = JITFailure(game: game, message: error.localizedDescription + slow)
                }
            }
        }
#endif
    }

    private func launch(_ game: Game) {
        metadata.markPlayed(game)
        playing = game
    }

#if os(macOS)
    private func openFromFinder() {
        let urls = FinderOpen.take()
        guard !urls.isEmpty else { return }
        library.importFiles(urls, launch: true)
    }
#endif

    // MARK: Haut de page

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Text("PLAYTENDO")
                .font(.display(30, weight: 900))
                .tracking(2)
                .foregroundStyle(LinearGradient(colors: [Neon.cyan, Neon.magenta], startPoint: .leading, endPoint: .trailing))
                .themedShadow(Neon.cyan.opacity(0.55), radius: 10)
                .shadow(color: theme == .neon ? Neon.magenta.opacity(0.35) : .clear, radius: 18)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 8)
            GlassGroup(spacing: 6) {
                HStack(spacing: 10) {
                    NeonIconButton(systemName: "info", color: Neon.violet) { showingAbout = true }
                        .accessibilityLabel(tr("À propos"))
                    NeonIconButton(systemName: "gearshape.fill", color: Neon.magenta) { showingSettings = true }
                        .accessibilityLabel(tr("Réglages"))
                    NeonIconButton(systemName: "plus") { addGames() }
                        .accessibilityLabel(tr("Ajouter des jeux"))
                }
            }
        }
        .padding(.top, 8)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Neon.cyan)
            TextField("", text: $search, prompt: Text(tr("RECHERCHER UN JEU")).foregroundStyle(Neon.dim))
                // Sans le cadre gris des champs de macOS : la barre néon seule, comme sur iPhone.
                .textFieldStyle(.plain)
                .font(Neon.mono(14, weight: .medium))
                .foregroundStyle(Neon.text)
#if os(iOS)
                .textInputAutocapitalization(.never)
#endif
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Neon.dim)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .themedFrame(10, fill: Neon.text.opacity(0.05),
                     stroke: LinearGradient(colors: [Neon.cyan.opacity(0.8), Neon.magenta.opacity(0.5)],
                                            startPoint: .leading, endPoint: .trailing),
                     glass: .panel)
    }

    private var sort: LibrarySort { LibrarySort(rawValue: sortRaw) ?? .name }

    /// Ordre des jeux : par nom, par dernière partie ou par ajout.
    private var sortMenu: some View {
        Menu {
            Picker(tr("Trier"), selection: $sortRaw) {
                ForEach(LibrarySort.allCases) { option in
                    Label(option.label, systemImage: option.icon).tag(option.rawValue)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Neon.cyan)
                .frame(width: 44, height: 44)
                .themedFrame(10, fill: Neon.text.opacity(0.05), stroke: Neon.cyan.opacity(0.6), glass: .control)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel(tr("Trier"))
    }

    private var presentSystems: [GameSystem] {
        let present = Set(library.games.map(\.system.libraryGroup))
        return GameSystem.libraryGroups.filter(present.contains)
    }

    /// Marge de la bibliothèque à gauche et à droite. Les rangées qui défilent de côté (filtres, Continuer) la
    /// reprennent à l'intérieur : elles défilent ainsi jusqu'au bord de l'écran au lieu d'être coupées à la marge.
    static let sideMargin: CGFloat = 16

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup(spacing: 4) {
            HStack(spacing: 8) {
                FilterChip(label: tr("TOUT"), color: Neon.cyan, onColor: Neon.onAccent,
                           selected: filter == nil && !favoritesOnly) {
                    filter = nil
                    favoritesOnly = false
                }
                if library.games.contains(where: metadata.isFavorite) {
                    FilterChip(label: tr("★ FAVORIS"), color: Self.favoriteColor, onColor: .black, selected: favoritesOnly) {
                        favoritesOnly.toggle()
                        filter = nil
                    }
                }
                ForEach(presentSystems) { system in
                    FilterChip(label: system.badgeName, note: system.isExperimental ? tr("EXPÉRIMENTAL") : nil,
                               color: system.neon, selected: filter == system) {
                        filter = filter == system ? nil : system
                        favoritesOnly = false
                    }
                }
            }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, Self.sideMargin + 2)
        }
        .padding(.vertical, -8)
        .padding(.horizontal, -Self.sideMargin)
    }

    // MARK: Continuer

    private func continueRow(_ games: [Game]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            NeonSectionTitle(text: tr("CONTINUER"), color: Neon.magenta)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(games) { game in
                        Button { play(game) } label: { ContinueCard(game: game) }
                            .buttonStyle(CardPressStyle())
                    }
                }
                .padding(.vertical, 10)
                .padding(.horizontal, Self.sideMargin + 2)
            }
            .padding(.vertical, -10)
            .padding(.horizontal, -Self.sideMargin)
        }
    }

    // MARK: Jeux

    /// Listes rangées des consoles, gardées tant que rien de ce qui les change ne bouge : une jaquette qui arrive (une
    /// par seconde au premier remplissage) ne re-trie plus toute la bibliothèque.
    private final class SectionCache {
        var key: Int?
        var lists: [GameSystem: [Game]] = [:]
    }

    private var sectionLists: [GameSystem: [Game]] {
        var hasher = Hasher()
        hasher.combine(library.games)
        hasher.combine(search)
        hasher.combine(filter)
        hasher.combine(favoritesOnly)
        hasher.combine(sortRaw)
        hasher.combine(metadata.favorites)
        hasher.combine(metadata.namesVersion)
        if sort == .recent { hasher.combine(metadata.lastPlayed) }
        let key = hasher.finalize()
        if key != sectionCache.key {
            var lists: [GameSystem: [Game]] = [:]
            for system in filter.map({ [$0] }) ?? GameSystem.libraryGroups { lists[system] = filteredGames(for: system) }
            sectionCache.key = key
            sectionCache.lists = lists
        }
        return sectionCache.lists
    }

    private var sections: some View {
        let lists = sectionLists
        return LazyVStack(alignment: .leading, spacing: 28) {
            ForEach(filter.map { [$0] } ?? GameSystem.libraryGroups) { system in
                let games = lists[system] ?? []
                if !games.isEmpty {
                    VStack(alignment: .leading, spacing: 14) {
                        NeonSectionTitle(text: system.libraryTitle, color: system.neon, count: games.count)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 220), spacing: 14, alignment: .top)],
                                  spacing: 20) {
                            ForEach(games) { game in
                                Button { detailGame = game } label: { GameCard(game: game) }
                                    .buttonStyle(CardPressStyle())
                                    .contextMenu {
#if PLAYTENDO_VITA
                                        if game.system == .vita, let summary = vitaContentSummary(for: game) {
                                            Text(summary)
                                        }
#endif
                                        Button { metadata.toggleFavorite(game) } label: {
                                            if metadata.isFavorite(game) {
                                                Label(tr("Retirer des favoris"), systemImage: "star.slash")
                                            } else {
                                                Label(tr("Ajouter aux favoris"), systemImage: "star")
                                            }
                                        }
                                        Menu {
                                            Button {
                                                coverGame = game
                                                choosingCoverPhoto = true
                                            } label: {
                                                Label(tr("Photos"), systemImage: "photo.on.rectangle")
                                            }
                                            Button {
                                                coverFileGame = game
                                                importing = true
                                            } label: {
                                                Label(tr("Fichiers"), systemImage: "folder")
                                            }
                                        } label: {
                                            Label(tr("Choisir une jaquette"), systemImage: "photo")
                                        }
                                        if metadata.hasCustomCover(game) {
                                            Button { metadata.removeCustomCover(for: game) } label: {
                                                Label(tr("Retirer ma jaquette"), systemImage: "photo.badge.minus")
                                            }
                                        } else {
                                            Button { metadata.retryCover(for: game) } label: {
                                                Label(tr("Actualiser la jaquette"), systemImage: "arrow.clockwise")
                                            }
                                        }
                                        Button(role: .destructive) { gameToDelete = game } label: {
                                            Label(tr("Supprimer"), systemImage: "trash")
                                        }
                                    }
                            }
                        }
                    }
                }
            }
            if lists.values.allSatisfy(\.isEmpty) {
                Text(tr("AUCUN JEU NE CORRESPOND"))
                    .font(Neon.mono(13, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Neon.dim)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 30)
            }
        }
        // Jaquette choisie pour un jeu dans Photos (Fichiers : le sélecteur des jeux, `coverFileGame`).
        .photosPicker(isPresented: $choosingCoverPhoto, selection: $coverPhoto, matching: .images)
        .onChange(of: coverPhoto) { _, item in
            guard let item, let game = coverGame else { return }
            coverPhoto = nil
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                await applyCover(data, to: game)
            }
        }
        .alert(tr("Image illisible"), isPresented: $coverUnreadable) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(tr("Choisis une image PNG, JPEG ou HEIC."))
        }
    }

    /// Sélecteur de fichiers pour ajouter des jeux (une jaquette choisie puis annulée n'y reste pas accrochée).
    private func addGames() {
        coverFileGame = nil
        importing = true
    }

    private func applyCover(_ data: Data?, to game: Game) async {
        coverGame = nil
        guard let data, await metadata.setCustomCover(data, for: game) else {
            coverUnreadable = true
            return
        }
    }

    /// Jeux d'une console, triés par titre affiché, filtrés par la recherche.
    /// Jeux d'une catégorie (GB/C : Game Boy et Game Boy Color ensemble).
    static let favoriteColor = Color(red: 1, green: 0.8, blue: 0.2)

    /// Jeux d'une console, filtrés (recherche, favoris) et rangés : favoris en tête, puis l'ordre choisi.
    private func filteredGames(for system: GameSystem) -> [Game] {
        let favorites = metadata.favorites
        let order = sort
        let games = system.groupMembers.flatMap { library.games(for: $0) }
            .filter { !favoritesOnly || favorites.contains($0.key) }
            .map { ($0, metadata.display(for: $0)) }
            .sorted { lhs, rhs in
                let lhsFavorite = favorites.contains(lhs.0.key)
                if lhsFavorite != favorites.contains(rhs.0.key) { return lhsFavorite }
                switch order {
                case .recent:
                    let left = metadata.lastPlayed[lhs.0.key] ?? 0
                    let right = metadata.lastPlayed[rhs.0.key] ?? 0
                    if left != right { return left > right }
                case .added:
                    let left = Self.addedDate(lhs.0)
                    let right = Self.addedDate(rhs.0)
                    if left != right { return left > right }
                case .name:
                    break
                }
                return lhs.1.sortKey.localizedStandardCompare(rhs.1.sortKey) == .orderedAscending
            }
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return games.map(\.0) }
        return games.filter { game, display in
            display.title.localizedCaseInsensitiveContains(query)
                || (display.subtitle?.localizedCaseInsensitiveContains(query) ?? false)
                || game.baseName.localizedCaseInsensitiveContains(query)
        }.map(\.0)
    }
}

private extension GameDisplay {
    var sortKey: String { subtitle.map { "\(title) \($0)" } ?? title }
}

/// Ordre des jeux dans la bibliothèque (bouton à côté de la recherche).
enum LibrarySort: String, CaseIterable, Identifiable {
    case name, recent, added

    static let key = "triBibliotheque"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .name: tr("Nom")
        case .recent: tr("Dernière partie")
        case .added: tr("Ajout récent")
        }
    }

    var icon: String {
        switch self {
        case .name: "textformat"
        case .recent: "clock"
        case .added: "plus.square.on.square"
        }
    }
}

extension LibraryView {
    /// Date d'ajout d'un jeu (création de son fichier dans Jeux), gardée en mémoire : le tri ne relit pas le disque.
    nonisolated(unsafe) private static var addedDates: [String: Date] = [:]

    fileprivate static func addedDate(_ game: Game) -> Date {
        if let date = addedDates[game.id] { return date }
        let date = (try? game.url.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
        addedDates[game.id] = date
        return date
    }
}

// MARK: - Éléments

private struct FilterChip: View {
    let label: String
    /// Petit mot après le nom (« EXPÉRIMENTAL » pour la PS Vita).
    var note: String?
    let color: Color
    /// Couleur du texte une fois la pastille choisie (posé sur `color`).
    var onColor = Neon.onConsole
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(label)
                    .font(.display(12, weight: 800))
                    .tracking(1.5)
                if let note {
                    Text(note)
                        .font(.display(8, weight: 700))
                        .tracking(1)
                        .opacity(0.8)
                }
            }
                // Liquid Glass : texte blanc sur le verre teinté de la pastille choisie.
                .foregroundStyle(selected ? (AppTheme.current == .glass ? .white : onColor) : color)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .themedFrame(8, fill: selected ? color : color.opacity(0.08), stroke: color.opacity(selected ? 0 : 0.55),
                             glass: selected ? .tinted(color) : .control)
                .themedShadow(selected ? color.opacity(0.7) : .clear, radius: 8)
        }
        .buttonStyle(.plain)
    }
}

/// Carte d'un jeu : jaquette, étiquette de console, titre, sous-titre et région.
private struct GameCard: View {
    @EnvironmentObject private var metadata: GameMetadata
    let game: Game

    var body: some View {
        let display = metadata.display(for: game)
        let color = game.system.neon
        VStack(alignment: .leading, spacing: 9) {
            CoverArt(game: game, title: display.title)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if metadata.isFavorite(game) {
                        Image(systemName: "star.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(LibraryView.favoriteColor)
                            .accessibilityLabel(tr("Favori"))
                    }
                    Text(display.title)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Neon.text)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if let subtitle = display.subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Neon.text.opacity(0.65))
                        .lineLimit(1)
                }
                if let region = display.region {
                    Text(region.uppercased())
                        .font(Neon.mono(10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(color.opacity(0.9))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Jaquette du jeu seule, sans cadre (boîte 3D sur fond transparent), dans une place à la forme des boîtes de sa
/// console (BoxArt.aspect : couchée pour la N64, haute et étroite pour la PS Vita…) : toutes les boîtes d'une rangée ont
/// la même hauteur et reposent sur la même ligne. Sans jaquette : une jaquette générée, dans un cadre aux couleurs de
/// la console.
private struct CoverArt: View {
    @EnvironmentObject private var metadata: GameMetadata
    let game: Game
    let title: String
    @State private var cover: PlatformImage?

    var body: some View {
        let color = game.system.neon
        let file = metadata.coverFile(for: game)
        // Déjà en mémoire : affichée tout de suite, la carte garde sa taille en défilant.
        let shown = cover ?? file.flatMap { CoverImages.cached($0) }
        let aspect = BoxArt.aspect(for: game.system)
        Group {
            if let shown {
                Color.clear
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay(alignment: .bottom) {
                        Image(platformImage: shown)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .shadow(color: .black.opacity(0.45), radius: 6, y: 4)
                    }
                    .transition(.opacity)
            } else if file != nil {
                // Jaquette en cours de lecture : sa place, vide.
                Color.clear.aspectRatio(aspect, contentMode: .fit)
            } else {
                GeneratedCover(system: game.system, title: title)
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        SystemBadge(system: game.system, size: 9).padding(9)
                    }
                    .clipShape(Chamfer(cut: 16))
                    .overlay(Chamfer(cut: 16).stroke(LinearGradient(colors: [color, color.opacity(0.15),
                                                                             Neon.magenta.opacity(0.55)],
                                                                    startPoint: .topLeading, endPoint: .bottomTrailing),
                                                     lineWidth: 1.2))
                    .themedShadow(color.opacity(0.28), radius: 12)
            }
        }
        .task(id: "\(game.key)#\(metadata.coverRevision(for: game))") {
            guard let file else {
                cover = nil
                return
            }
            let image = await CoverImages.load(file)
            withAnimation(.easeOut(duration: 0.25)) { cover = image }
        }
    }
}

/// Jaquette de remplacement : dégradé de la console, grille et nom en Orbitron.
struct GeneratedCover: View {
    let system: GameSystem
    let title: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [system.neon.opacity(0.35), Neon.panel, Neon.coverBase],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                var lines = Path()
                var x: CGFloat = -size.height
                while x < size.width {
                    lines.move(to: CGPoint(x: x, y: size.height))
                    lines.addLine(to: CGPoint(x: x + size.height, y: 0))
                    x += 14
                }
                context.stroke(lines, with: .color(system.neon.opacity(0.08)), lineWidth: 1)
            }
            VStack(spacing: 10) {
                Text(system.badgeName)
                    .font(.display(34, weight: 900))
                    .foregroundStyle(system.neon.opacity(0.85))
                    .neonGlow(system.neon, radius: 10)
                Text(title.uppercased())
                    .font(.display(11, weight: 700))
                    .tracking(1)
                    .foregroundStyle(Neon.text.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 12)
            }
        }
    }
}

/// Carte large de la rangée « Continuer » : dernière image du jeu, jaquette et date.
private struct ContinueCard: View {
    @EnvironmentObject private var metadata: GameMetadata
    let game: Game
    @State private var snapshot: PlatformImage?
    @State private var cover: PlatformImage?

    var body: some View {
        let display = metadata.display(for: game)
        ZStack(alignment: .bottomLeading) {
            Group {
                if let snapshot {
                    Image(platformImage: snapshot).resizable().interpolation(.medium).aspectRatio(contentMode: .fill)
                } else if let cover {
                    Image(platformImage: cover).resizable().aspectRatio(contentMode: .fill).blur(radius: 6).opacity(0.7)
                } else {
                    GeneratedCover(system: game.system, title: display.title)
                }
            }
            .frame(width: 270, height: 152)
            .clipped()
            .frame(width: 270, height: 152)

            LinearGradient(colors: [.clear, .black.opacity(0.92)], startPoint: .center, endPoint: .bottom)

            HStack(alignment: .bottom, spacing: 10) {
                if let cover {
                    Image(platformImage: cover)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 46, height: 62, alignment: .bottom)
                        .shadow(color: .black, radius: 4)
                }
                VStack(alignment: .leading, spacing: 3) {
                    // Toujours clair : posé sur l'image du jeu assombrie, quel que soit le thème.
                    Text(display.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color(white: 0.95))
                        .lineLimit(1)
                    if let date = metadata.lastPlayedDate(for: game) {
                        Text(Self.relative(date))
                            .font(Neon.mono(10, weight: .semibold))
                            .tracking(1)
                            .foregroundStyle(Neon.magenta)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(Neon.onAccent)
                    .frame(width: 32, height: 32)
                    .themedFrame(7, fill: Neon.cyan, stroke: Color.clear, glass: .tinted(Neon.cyan))
                    .neonGlow(Neon.cyan, radius: 6)
            }
            .padding(12)
        }
        .frame(width: 270, height: 152)
        .overlay(alignment: .topLeading) { SystemBadge(system: game.system, size: 9).padding(10) }
        .clipShape(Chamfer(cut: 14))
        // Liquid Glass : liseré clair, comme le reflet d'un bord de verre.
        .overlay(Chamfer(cut: 14).stroke(LinearGradient(colors: AppTheme.current == .glass
                                                            ? [.white.opacity(0.6), .white.opacity(0.08)]
                                                            : [Neon.magenta, Neon.cyan.opacity(0.4)],
                                                        startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.2))
        .themedShadow(Neon.magenta.opacity(0.3), radius: 12)
        .task(id: "\(game.key)#\(metadata.coverRevision(for: game))") { await load() }
        .onReceive(NotificationCenter.default.publisher(for: .thumbnailUpdated)) { note in
            if note.object as? String == game.id {
                CoverImages.forget(Paths.thumbnailFile(for: game))
                Task { await load() }
            }
        }
    }

    private func load() async {
        snapshot = await CoverImages.load(Paths.thumbnailFile(for: game), maxPixel: 600)
        if let url = metadata.coverFile(for: game) { cover = await CoverImages.load(url) }
    }

    private static func relative(_ date: Date) -> String {
        // Partie qui vient de se terminer : le formateur dirait « dans 0 seconde ».
        guard Date().timeIntervalSince(date) >= 60 else { return tr("À L'INSTANT") }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = AppLanguage.locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date()).uppercased()
    }
}

private struct CardPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

private struct EmptyLibraryView: View {
#if PLAYTENDO_APPSTORE
    private static let homeConsoles: [GameSystem] = [.nes, .snes, .n64]
#else
    private static let homeConsoles: [GameSystem] = [.nes, .snes, .n64, .gameCube, .wii]
#endif
    let onImport: () -> Void

    private var hint: String {
#if os(iOS)
        tr("Ajoute tes jeux avec le bouton ci-dessous (les .zip, .7z et .rar sont acceptés), ou dépose-les dans l'app Fichiers : **Sur mon iPhone › PlayTendo › Jeux**.")
#else
        tr("Ajoute tes jeux avec le bouton ci-dessous, ou glisse-les dans cette fenêtre depuis le Finder (les .zip, .7z et .rar sont acceptés).")
#endif
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 58))
                .foregroundStyle(LinearGradient(colors: [Neon.cyan, Neon.magenta], startPoint: .topLeading, endPoint: .bottomTrailing))
                .neonGlow(Neon.cyan, radius: 14)
            Text(tr("BIBLIOTHÈQUE VIDE"))
                .font(.display(20, weight: 900))
                .tracking(2)
                .foregroundStyle(Neon.text)
            Text(markdown: hint)
                .font(.callout)
                .foregroundStyle(Neon.dim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
            Button(action: onImport) {
                Label(tr("AJOUTER DES JEUX"), systemImage: "plus")
                    .font(.display(14, weight: 800))
                    .tracking(1.5)
                    .foregroundStyle(Neon.onAccent)
                    .padding(.horizontal, 22)
                    .frame(height: 48)
                    .themedFrame(12, fill: Neon.cyan, stroke: Color.clear, glass: .tinted(Neon.cyan))
                    .neonGlow(Neon.cyan, radius: 10)
            }
            .buttonStyle(.plain)

            VStack(spacing: 8) {
                // Consoles de salon Nintendo, portables Nintendo, puis Sony (seulement celles de cette version).
                HStack(spacing: 8) { ForEach(Self.homeConsoles) { SystemBadge(system: $0) } }
                HStack(spacing: 8) { ForEach([GameSystem.gb, .gba, .nds, .n3ds]) { SystemBadge(system: $0) } }
                HStack(spacing: 8) { ForEach(GameSystem.displayOrder.filter { $0.brand == .sony }) { SystemBadge(system: $0) } }
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Bandeau d'avancement de l'import : décompression ou copie d'un jeu, avec annulation.
struct ImportProgressView: View {
    let progress: GameLibrary.ImportProgress
    let cancelling: Bool
    let cancel: () -> Void

    private var fraction: Double? {
        progress.total > 0 ? min(1, Double(progress.done) / Double(progress.total)) : nil
    }

    private var title: String {
        let step = progress.step == .extracting ? tr("DÉCOMPRESSION") : tr("COPIE")
        return progress.count > 1 ? "\(step) · \(progress.index)/\(progress.count)" : step
    }

    private var detail: String {
        let format = AppLanguage.bytes
        if cancelling { return tr("Annulation…") }
        if let fraction { return tr("\(format(progress.done)) sur \(format(progress.total)) · \(Int(fraction * 100)) %") }
        return progress.done > 0 ? format(progress.done) : tr("Préparation…")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: progress.step == .extracting ? "archivebox" : "doc.on.doc")
                    .foregroundStyle(Neon.cyan)
                Text(title)
                    .font(.display(11))
                    .foregroundStyle(Neon.cyan)
                Spacer()
                Button(action: cancel) {
                    Text(tr("ANNULER"))
                        .font(.display(10))
                        .foregroundStyle(Neon.magenta)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .overlay(Chamfer(cut: 5).stroke(Neon.magenta.opacity(0.8), lineWidth: 1))
                }
                .disabled(cancelling)
                .opacity(cancelling ? 0.4 : 1)
            }
            Text(progress.fileName)
                .font(Neon.mono(12, weight: .semibold))
                .foregroundStyle(Neon.text)
                .lineLimit(1)
                .truncationMode(.middle)
            bar
            Text(detail)
                .font(Neon.mono(11))
                .foregroundStyle(Neon.dim)
                .monospacedDigit()
        }
        .padding(14)
        .themedFrame(10, fill: Neon.panel.opacity(0.95), stroke: Neon.cyan.opacity(0.7), glass: .panel)
        .neonGlow(Neon.cyan, radius: 6)
        .frame(maxWidth: 520)
        .padding(.horizontal, 16)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private var bar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Neon.text.opacity(0.1))
                if let fraction {
                    Capsule()
                        .fill(LinearGradient(colors: [Neon.cyan, Neon.magenta], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, proxy.size.width * fraction))
                        .animation(.linear(duration: 0.1), value: fraction)
                } else {
                    // Taille inconnue : un trait qui va et vient.
                    TimelineView(.animation) { timeline in
                        let phase = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                        let position = (phase < 0.5 ? phase : 1 - phase) * 2 * proxy.size.width * 0.7
                        Capsule()
                            .fill(Neon.cyan)
                            .frame(width: proxy.size.width * 0.3)
                            .offset(x: position)
                    }
                }
            }
        }
        .frame(height: 6)
    }
}
