import Foundation
import SwiftUI

/// Langue de l'interface (Réglages › Apparence) : français, anglais, espagnol, portugais (Brésil), allemand ou italien.
/// « Automatique » suit les langues de l'iPhone (ou celle choisie pour PlayTendo dans les réglages d'iOS) : la première
/// que PlayTendo connaît, sinon l'anglais. Le Journal reste en français.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case automatic = "auto"
    case french = "fr"
    case english = "en"
    case spanish = "es"
    case portuguese = "pt"
    case german = "de"
    case italian = "it"

    var id: String { rawValue }

    static let key = "langue"

    /// Nom dans le choix des Réglages (chaque langue écrite dans sa propre langue).
    var label: String {
        switch self {
        case .automatic: tr("Automatique")
        case .french: "Français"
        case .english: "English"
        case .spanish: "Español"
        case .portuguese: "Português (Brasil)"
        case .german: "Deutsch"
        case .italian: "Italiano"
        }
    }

    /// Choix enregistré.
    static var choice: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .automatic
    }

    /// Langue affichée (jamais `.automatic`) ; choix relu à chaque fois : un changement s'applique tout de suite.
    static var current: AppLanguage {
        let chosen = choice
        return chosen == .automatic ? systemLanguage : chosen
    }

    /// Vrai si l'interface est affichée en français (typographie « : » avec espace, Lisez-moi français…).
    static var isFrench: Bool { current == .french }

    /// Vrai si l'interface est affichée en anglais.
    static var isEnglish: Bool { current == .english }

    /// Code de langue (« fr », « en », « es », « pt », « de », « it ») : résumés et genres de ScreenScraper.
    static var code: String { current.rawValue }

    /// Langues de l'iPhone (ou celle choisie pour PlayTendo dans les réglages d'iOS, qui relancent alors l'app) :
    /// la première que PlayTendo connaît, sinon l'anglais.
    private static let systemLanguage: AppLanguage = {
        for language in Locale.preferredLanguages {
            let prefix = String(language.prefix(2))
            if let known = AppLanguage(rawValue: prefix), known != .automatic { return known }
        }
        return .english
    }()

    /// Table de traduction de la langue (nil pour le français, la langue du code).
    var table: [String: String]? {
        switch self {
        case .automatic, .french: nil
        case .english: English.table
        case .spanish: Spanish.table
        case .portuguese: Portuguese.table
        case .german: German.table
        case .italian: Italian.table
        }
    }

    /// Pour les dates et les tailles de fichiers.
    static var locale: Locale {
        switch current {
        case .automatic, .french: Locale(identifier: "fr_FR")
        case .english: Locale(identifier: "en_US")
        case .spanish: Locale(identifier: "es_ES")
        case .portuguese: Locale(identifier: "pt_BR")
        case .german: Locale(identifier: "de_DE")
        case .italian: Locale(identifier: "it_IT")
        }
    }

    /// Taille de fichier dans la langue de l'interface (« 1,2 Go » / « 1.2 GB »).
    static func bytes(_ count: Int64) -> String {
        count.formatted(.byteCount(style: .file).locale(locale))
    }
}

extension Text {
    /// Texte traduit qui contient du Markdown (**gras**, [lien](https://…)) : `Text(markdown: tr("…"))`.
    init(markdown text: String) {
        self.init(LocalizedStringKey(text))
    }
}

/// Texte de l'interface, écrit en français dans le code : `tr("Réglages")`, `tr("\(n) jeux")`. Dans une autre langue, la
/// traduction est cherchée dans sa table (`English.table`, `Spanish.table`…) sous le texte français où chaque valeur
/// insérée est remplacée par %@ (« %@ jeux ») ; la traduction remet les valeurs à leur place (%@ dans l'ordre, ou %1$@,
/// %2$@… pour un autre ordre). Un texte absent d'une table s'affiche en anglais, puis en français.
func tr(_ text: Tr) -> String {
    text.resolved
}

/// Message venu du code Objective-C (moteurs, archives, JIT) : phrase fixe, ou « début : détail » dont le début est
/// dans la table sous « début : %@ ». Gardé tel quel s'il est inconnu (les moteurs écrivent souvent en anglais).
func trMessage(_ french: String) -> String {
    guard let table = AppLanguage.current.table else { return french }
    if let translated = table[french] ?? English.table[french] { return translated }
    if let separator = french.range(of: " : ") {
        let start = String(french[..<separator.lowerBound]) + " : %@"
        guard let template = table[start] ?? English.table[start] else { return french }
        return Tr.fill(template, with: [trMessage(String(french[separator.upperBound...]))])
    }
    return french
}

struct Tr: ExpressibleByStringInterpolation, Sendable {
    let key: String
    let values: [String]

    init(stringLiteral value: String) {
        key = value
        values = []
    }

    init(stringInterpolation: Interpolation) {
        key = stringInterpolation.key
        values = stringInterpolation.values
    }

    struct Interpolation: StringInterpolationProtocol {
        var key = ""
        var values: [String] = []

        init(literalCapacity: Int, interpolationCount: Int) {}

        mutating func appendLiteral(_ literal: String) {
            key += literal
        }

        mutating func appendInterpolation<Value>(_ value: Value) {
            key += "%@"
            values.append(String(describing: value))
        }
    }

    var resolved: String {
        let template: String
        if let table = AppLanguage.current.table {
            template = table[key] ?? English.table[key] ?? Self.missing(key)
        } else {
            template = key
        }
        return values.isEmpty ? template : Self.fill(template, with: values)
    }

    /// Texte sans traduction : gardé en français (noté une fois au Journal en version de test).
    static func missing(_ key: String) -> String {
#if DEBUG
        missingLock.lock()
        let first = missingKeys.insert(key).inserted
        missingLock.unlock()
        if first { PTLogLine("Traduction manquante : « \(key) »") }
#endif
        return key
    }

#if DEBUG
    nonisolated(unsafe) private static var missingKeys = Set<String>()
    private static let missingLock = NSLock()
#endif

    /// Remplace %@ (dans l'ordre) et %N$@ (la Nième valeur) ; tout autre « % » est gardé tel quel.
    static func fill(_ template: String, with values: [String]) -> String {
        var result = ""
        var next = 0
        var index = template.startIndex
        while index < template.endIndex {
            let character = template[index]
            guard character == "%" else {
                result.append(character)
                index = template.index(after: index)
                continue
            }
            let after = template[template.index(after: index)...]
            if after.hasPrefix("@") {
                result += next < values.count ? values[next] : ""
                next += 1
                index = template.index(index, offsetBy: 2)
            } else if let dollar = after.firstIndex(of: "$"), let position = Int(after[after.startIndex..<dollar]),
                      template[template.index(after: dollar)...].hasPrefix("@") {
                result += position >= 1 && position <= values.count ? values[position - 1] : ""
                index = template.index(dollar, offsetBy: 2)
            } else {
                result.append(character)
                index = template.index(after: index)
            }
        }
        return result
    }
}
