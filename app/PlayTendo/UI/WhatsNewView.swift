import SwiftUI

/// Petite fenêtre « Nouveautés » (demandée le 2026-12-17) : montrée une fois, après l'animation de démarrage, à ceux
/// qui avaient déjà l'app ; un nouveau joueur voit la présentation complète à la place. Rouvrable depuis « À propos ».
/// À chaque version : changer `version` et `lines` (sans lignes, rien ne s'affiche).
enum WhatsNew {
    /// Dernières nouveautés vues (numéro de `version`).
    static let seenKey = "nouveautesVues"
    static let version = "1.2"

    struct Line: Identifiable {
        let icon: String
        let title: String
        let text: String
        var id: String { icon + title }
    }

#if os(iOS)
    static var lines: [Line] {
        [
            Line(icon: "drop", title: tr("Liquid Glass"),
                 text: tr("Nouveau thème en verre, clair ou sombre selon ton appareil : Réglages › Apparence › Thème.")),
            Line(icon: "globe", title: tr("Langues"),
                 text: tr("PlayTendo parle aussi espagnol, portugais, allemand et italien.")),
            Line(icon: "camera.filters", title: tr("Shaders"),
                 text: tr("Effets d'écran CRT, LCD et plus, ou les tiens : menu pause › IMAGE › Filtre, et Réglages › Shaders.")),
            Line(icon: "photo.stack", title: tr("Textures HD"),
                 text: tr("Packs de textures HD faits par des fans pour la NES, la N64, la PSP et la 3DS : Réglages › Textures HD.")),
            Line(icon: "paintbrush", title: tr("Skins"),
                 text: tr("9 skins de manette inclus, et tes propres skins : Réglages › Skins, puis menu pause › Skin.")),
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
            // Liquid Glass : voile plus léger, la bibliothèque reste visible à travers le verre.
            Color.black.opacity(AppTheme.current == .glass ? 0.25 : 0.6)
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
                        .themedFrame(12, fill: Neon.cyan, stroke: Color.clear, glass: .accent(Neon.cyan))
                        .neonGlow(Neon.cyan, radius: 10)
                }
                .buttonStyle(.plain)
            }
            .padding(22)
            .themedFrame(16, fill: Neon.panel, stroke: Neon.cyan.opacity(0.6), lineWidth: 1.5, glass: .panel)
            .frame(maxWidth: 420)
            .padding(24)
        }
    }

    /// « Skins : » en français, « Skins: » en anglais ; rien pour une ligne sans titre.
    private func heading(_ line: WhatsNew.Line) -> String {
        line.title.isEmpty ? "" : line.title + (AppLanguage.isFrench ? " : " : ": ")
    }
}
