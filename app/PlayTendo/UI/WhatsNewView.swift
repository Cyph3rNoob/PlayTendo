import SwiftUI

/// Petite fenêtre « Nouveautés » (demandée le 2026-12-17) : montrée une fois, après l'animation de démarrage, à ceux
/// qui avaient déjà l'app ; un nouveau joueur voit la présentation complète à la place. Rouvrable depuis « À propos ».
/// À chaque version : changer `version` et `lines` (sans lignes, rien ne s'affiche).
enum WhatsNew {
    /// Dernières nouveautés vues (numéro de `version`).
    static let seenKey = "nouveautesVues"
    static let version = "1.1"

    struct Line: Identifiable {
        let icon: String
        let title: String
        let text: String
        var id: String { icon + title }
    }

#if os(iOS)
    static var lines: [Line] {
        [
            Line(icon: "paintbrush", title: tr("Skins"),
                 text: tr("9 skins inclus, et tes skins Delta ou Manic EMU. Réglages › Skins, puis menu pause › Skin.")),
            Line(icon: "gamecontroller", title: "PSP", text: tr("Nouveau moteur PPSSPP 2.0.")),
            Line(icon: "iphone", title: "iPhone Duo", text: tr("Affichage adapté, plié comme déplié.")),
            Line(icon: "wrench.and.screwdriver", title: "", text: tr("Corrections et améliorations.")),
        ]
    }
#else
    /// Mac : pas de fenêtre de nouveautés pour l'instant.
    static let lines: [Line] = []
#endif

    /// Vrai s'il y a des nouveautés que ce joueur n'a pas encore vues.
    static func isPending(seen: String) -> Bool { !lines.isEmpty && seen != version }
}

struct WhatsNewView: View {
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 18) {
                VStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(Neon.magenta)
                        .neonGlow(Neon.magenta, radius: 12)
                    Text(tr("NOUVEAUTÉS DE LA VERSION \(WhatsNew.version)"))
                        .font(.display(18, weight: 900))
                        .tracking(1.5)
                        .foregroundStyle(Neon.text)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(WhatsNew.lines) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Image(systemName: line.icon)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Neon.cyan)
                                    .frame(width: 24)
                                Text("\(Text(heading(line)).bold())\(line.text)")
                            }
                            .font(.body)
                            .foregroundStyle(Neon.text)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .fixedSize(horizontal: false, vertical: true)

                Button(action: onClose) {
                    Text("OK")
                        .font(.display(16, weight: 900))
                        .tracking(2)
                        .foregroundStyle(Neon.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Chamfer(cut: 12).fill(Neon.cyan))
                        .neonGlow(Neon.cyan, radius: 10)
                }
                .buttonStyle(.plain)
            }
            .padding(22)
            .background(Chamfer(cut: 16).fill(Neon.panel))
            .overlay(Chamfer(cut: 16).strokeBorder(Neon.cyan.opacity(0.6), lineWidth: 1.5))
            .frame(maxWidth: 420)
            .padding(24)
        }
    }

    /// « Skins : » en français, « Skins: » en anglais ; rien pour une ligne sans titre.
    private func heading(_ line: WhatsNew.Line) -> String {
        line.title.isEmpty ? "" : line.title + (AppLanguage.isEnglish ? ": " : " : ")
    }
}
