#if os(iOS) && PLAYTENDO_APPSTORE
import Foundation

/// Version App Store : quand proposer la fenêtre officielle d'Apple « Vous aimez PlayTendo ? » (les étoiles).
/// Apple impose sa propre fenêtre (pas de question maison avant) et ne l'affiche pas plus de 3 fois par an ;
/// PlayTendo ne la demande qu'en sortant d'une partie, et seulement :
/// - après au moins 5 parties (d'au moins une minute) et 3 jours depuis la première ;
/// - si la partie qu'on quitte a duré au moins 10 minutes (le joueur vient de passer un bon moment) ;
/// - une seule fois par version de l'app ;
/// - jamais à la place d'une pub plein écran (la bibliothèque ne demande pas de note si une pub vient de s'ouvrir).
/// TestFlight n'affiche jamais cette fenêtre (règle d'Apple) ; au simulateur, l'interrupteur des Réglages
/// « Demande de note d'essai » la déclenche après 15 secondes de jeu, à chaque partie.
@MainActor
enum ReviewPrompt {
    private static let playedKey = "noteParties"
    private static let firstGameKey = "notePremierePartie"
    private static let askedVersionKey = "noteVersionDemandee"
    /// Interrupteur des Réglages (simulateur, compilation Debug seulement).
    static let testKey = "noteEssai"

    private static let minimumGames = 5
    private static let minimumDays: TimeInterval = 3 * 24 * 3600
    private static let minimumPlay: TimeInterval = 10 * 60
    private static let countedPlay: TimeInterval = 60

    private static var startedAt: Date?

    /// Une partie commence.
    static func gameStarted() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: firstGameKey) == nil { defaults.set(Date(), forKey: firstGameKey) }
        startedAt = Date()
    }

    /// La partie est refermée : vrai s'il faut montrer la fenêtre de note maintenant.
    static func gameEnded() -> Bool {
        guard let start = startedAt else { return false }
        startedAt = nil
        let played = Date().timeIntervalSince(start)
        let defaults = UserDefaults.standard
#if DEBUG && targetEnvironment(simulator)
        if defaults.bool(forKey: testKey) {
            guard played >= 15 else { return false }
            PTLogLine("Note : demande d'avis (essai du simulateur)")
            return true
        }
#endif
        if played >= countedPlay { defaults.set(defaults.integer(forKey: playedKey) + 1, forKey: playedKey) }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        guard played >= minimumPlay,
              defaults.integer(forKey: playedKey) >= minimumGames,
              let first = defaults.object(forKey: firstGameKey) as? Date,
              Date().timeIntervalSince(first) >= minimumDays,
              defaults.string(forKey: askedVersionKey) != version else { return false }
        defaults.set(version, forKey: askedVersionKey)
        PTLogLine("Note : demande d'avis (version \(version))")
        return true
    }
}
#endif
