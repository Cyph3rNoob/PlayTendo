import SwiftUI

/// « Envoyer un rapport » (À propos › Un souci ?) : le journal technique (Journal.txt et Journal-precedent.txt, les
/// 400 derniers Ko de chacun), un message facultatif et, si le joueur veut une réponse, son adresse, envoyés en https
/// au relais des rapports (`relais/worker.js`, adresse et jeton dans les clés masquées) qui les transmet par e-mail à
/// l'équipe. Rien ne part sans appui sur « Envoyer » ; en cas d'échec, le journal peut être partagé à la main.
struct ReportView: View {
    private enum Status: Equatable {
        case idle, sending, sent, tooSoon, failed
    }

    @State private var message = ""
    @State private var contact = ""
    @State private var status = Status.idle

    /// Vrai si l'app a été compilée avec l'adresse et le jeton du relais.
    static var isAvailable: Bool {
        PTReportURL() != nil && PTReportToken() != nil
    }

    nonisolated private static let maxLogBytes = 400_000

    var body: some View {
        Form {
            Section {
                Text(tr("Le rapport contient le journal technique : jeux lancés, consoles, modèle de l'appareil et messages des moteurs. Ni tes jeux, ni tes sauvegardes, ni ton nom."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section(tr("Que s'est-il passé ? (facultatif)")) {
                TextEditor(text: $message)
                    .frame(minHeight: 110)
            }

            Section {
                emailField
            } footer: {
                Text(tr("Seulement si tu veux une réponse."))
            }

            Section {
                Button {
                    Task { await send() }
                } label: {
                    HStack {
                        Label(tr("Envoyer"), systemImage: "paperplane")
                        if status == .sending {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(status == .sending || status == .sent)

                switch status {
                case .sent:
                    Label(tr("Rapport envoyé, merci !"), systemImage: "checkmark.circle")
                        .foregroundStyle(.green)
                case .tooSoon:
                    Label(tr("Un rapport vient d'être envoyé : réessaie dans quelques minutes."), systemImage: "clock")
                        .foregroundStyle(.orange)
                case .failed:
                    Label(tr("Envoi impossible (pas de connexion ?). Tu peux partager le journal à la place."),
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    ShareLink(item: Paths.logFile) {
                        Label(tr("Partager le journal technique"), systemImage: "doc.text.magnifyingglass")
                    }
                case .idle, .sending:
                    EmptyView()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(CyberBackground())
        .navigationTitle(tr("Envoyer un rapport"))
    }

    @ViewBuilder
    private var emailField: some View {
#if os(iOS)
        TextField(tr("Ton e-mail (facultatif)"), text: $contact)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
#else
        TextField(tr("Ton e-mail (facultatif)"), text: $contact)
            .textContentType(.emailAddress)
            .autocorrectionDisabled()
#endif
    }

    @MainActor
    private func send() async {
        guard let address = PTReportURL(), let url = URL(string: address), url.scheme == "https",
              let token = PTReportToken() else {
            status = .failed
            return
        }
        status = .sending
        PTLogLine("Rapport : envoi demandé")
        PTLogFlush()

        let note = String(message.prefix(4000))
        let email = String(contact.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        let body = await Task.detached(priority: .userInitiated) {
            Self.makeBody(message: note, contact: email)
        }.value
        guard let body else {
            status = .failed
            return
        }

        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "X-PlayTendo")
        do {
            let (_, response) = try await URLSession.shared.upload(for: request, from: body)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            switch code {
            case 200: status = .sent
            case 429: status = .tooSoon
            default: status = .failed
            }
            PTLogLine("Rapport : réponse du relais \(code)")
        } catch {
            status = .failed
            PTLogLine("Rapport : envoi impossible (\(error.localizedDescription))")
        }
    }

    /// Corps JSON attendu par le relais (voir relais/worker.js).
    nonisolated private static func makeBody(message: String, contact: String) -> Data? {
        let previous = Paths.logFile.deletingLastPathComponent().appendingPathComponent("Journal-precedent.txt")
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
#if PLAYTENDO_APPSTORE
        let variant = " App Store"
#else
        let variant = ""
#endif
        let fields: [String: String] = [
            "version": "\(short) (\(build))\(variant)",
            "appareil": deviceModel(),
            "systeme": systemVersion(),
            "message": message,
            "contact": contact,
            "journal": tail(of: Paths.logFile),
            "precedent": tail(of: previous),
        ]
        return try? JSONSerialization.data(withJSONObject: fields)
    }

    /// Fin d'un journal (au plus `maxLogBytes` octets) : les dernières lignes sont les plus utiles.
    nonisolated private static func tail(of url: URL) -> String {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return "" }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let start = size > UInt64(maxLogBytes) ? size - UInt64(maxLogBytes) : 0
        guard (try? handle.seek(toOffset: start)) != nil else { return "" }
        let data = (try? handle.readToEnd()) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// Modèle de l'appareil (« iPhone12,1 », « Mac15,3 »…).
    nonisolated private static func deviceModel() -> String {
#if os(macOS)
        let name = "hw.model"
#else
        let name = "hw.machine"
#endif
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return "?" }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &bytes, &size, nil, 0) == 0 else { return "?" }
        return String(cString: bytes)
    }

    nonisolated private static func systemVersion() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
#if os(macOS)
        let system = "macOS"
#else
        let system = "iOS"
#endif
        return "\(system) \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }
}

/// Section « Un souci ? » : conseil de démarrage, « Envoyer un rapport » (si le relais est connu) et partage du
/// journal. Sur l'accueil des Réglages (iPhone, iPad), dans À propos sur Mac.
struct TroubleSection: View {
    var body: some View {
        Section(tr("Un souci ?")) {
#if PLAYTENDO_APPSTORE
            Label(tr("Un jeu ne démarre pas : vérifie son format et, pour la PlayStation, son BIOS."), systemImage: "questionmark.circle")
#else
            Label(tr("Un jeu ne démarre pas : vérifie son format, le BIOS (PS2) et le turbo."), systemImage: "questionmark.circle")
#endif
            if ReportView.isAvailable {
                NavigationLink {
                    ReportView()
                } label: {
                    Label(tr("Envoyer un rapport"), systemImage: "paperplane")
                }
            }
            ShareLink(item: Paths.logFile) {
                Label(tr("Partager le journal technique"), systemImage: "doc.text.magnifyingglass")
            }
        }
    }
}
