import SwiftUI

/// Animation de démarrage, selon le thème : verre (Liquid Glass) ou écran cathodique (les autres).
struct BootView: View {
    let onFinish: () -> Void

    var body: some View {
        if AppTheme.current == .glass {
            GlassBootView(onFinish: onFinish)
        } else {
            CRTBootView(onFinish: onFinish)
        }
    }
}

/// Animation de démarrage : un écran cathodique s'allume sur le logo, une étincelle jaillit entre
/// les deux manettes, puis « PLAYTENDO » s'écrit.
/// Un toucher la passe. Version sobre si « Réduire les animations » est activé. Son : `BootSound`.
private struct CRTBootView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lineWidth: CGFloat = 0
    @State private var lineOpacity = 1.0
    @State private var logoScaleY: CGFloat = 0.004
    @State private var logoOpacity = 0.0
    @State private var flash = 0.0
    @State private var glow = 0.0
    @State private var spark: CGFloat = 0
    @State private var sparkOpacity = 0.0
    @State private var letters = 0
    @State private var leaving = false
    @State private var finished = false

    /// Logo rangé à la racine de l'app (hors catalogue d'images, pour garder sa pleine définition).
    fileprivate static let logo = PlatformImage(named: "BootLogo") ?? PlatformImage()
    fileprivate static let title = Array("PLAYTENDO")
    private static let red = Color(red: 1.0, green: 0.12, blue: 0.16)
    private static let blue = Color(red: 0.12, green: 0.45, blue: 1.0)
    private let logoSize: CGFloat = 210

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 30) {
                ZStack {
                    // Trait lumineux de l'écran qui s'allume.
                    Capsule()
                        .fill(Color.white)
                        .frame(width: lineWidth, height: 3)
                        .shadow(color: .white, radius: 6)
                        .shadow(color: Self.blue, radius: 16)
                        .opacity(lineOpacity)

                    Image(platformImage: Self.logo)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: logoSize, height: logoSize)
                        .overlay(Color.white.opacity(flash))
                        .clipShape(RoundedRectangle(cornerRadius: logoSize * 0.2237, style: .continuous))
                        .shadow(color: Self.red.opacity(0.75 * glow), radius: 28, x: -14)
                        .shadow(color: Self.blue.opacity(0.75 * glow), radius: 28, x: 14)
                        .scaleEffect(x: 1, y: logoScaleY)
                        .opacity(logoOpacity)

                    // Étincelle au point de rencontre des deux manettes.
                    RadialGradient(colors: [.white, Color.white.opacity(0.6), .clear], center: .center,
                                   startRadius: 0, endRadius: 90)
                        .frame(width: 180, height: 180)
                        .scaleEffect(spark)
                        .opacity(sparkOpacity)
                        .blendMode(.screen)
                        .allowsHitTesting(false)
                }
                .frame(height: logoSize)
                .background {
                    // Halos rouge et bleu autour du logo, qui se mêlent en violet au milieu.
                    ZStack {
                        RadialGradient(colors: [Self.red.opacity(0.38), .clear], center: UnitPoint(x: 0.4, y: 0.5),
                                       startRadius: 0, endRadius: 330)
                        RadialGradient(colors: [Self.blue.opacity(0.38), .clear], center: UnitPoint(x: 0.6, y: 0.5),
                                       startRadius: 0, endRadius: 330)
                    }
                    .frame(width: 1000, height: 1000)
                    .opacity(glow)
                    .allowsHitTesting(false)
                }

                HStack(spacing: 0) {
                    ForEach(Self.title.indices, id: \.self) { index in
                        Text(String(Self.title[index]))
                            .opacity(index < letters ? 1 : 0)
                            .offset(y: index < letters ? 0 : 6)
                    }
                }
                .font(.orbitron(34, weight: 900))
                .tracking(5)
                .foregroundStyle(LinearGradient(colors: [Self.red, .white, Self.blue], startPoint: .leading, endPoint: .trailing))
                .shadow(color: Self.blue.opacity(0.6 * glow), radius: 12)
                .shadow(color: Self.red.opacity(0.4 * glow), radius: 18)
            }
        }
        .overlay(BootScanlines().ignoresSafeArea())
        .opacity(leaving ? 0 : 1)
        .scaleEffect(leaving && !reduceMotion ? 1.06 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task { await run() }
        .accessibilityLabel("PlayTendo")
    }

    // MARK: Déroulé

    private func run() async {
        // Son calé sur ce déroulé : écran ouvert à 0,41 s, étincelle à 0,81 s.
        BootSound.play()
        if reduceMotion {
            lineOpacity = 0
            logoScaleY = 1
            withAnimation(.easeOut(duration: 0.4)) {
                logoOpacity = 1
                glow = 1
                letters = Self.title.count
            }
            await pause(1.1)
            finish()
            return
        }

        await pause(0.15)
        withAnimation(.easeOut(duration: 0.22)) { lineWidth = logoSize + 40 }
        await pause(0.26)

        // L'écran s'ouvre verticalement, avec un éclair blanc.
        logoOpacity = 1
        flash = 1
        withAnimation(.easeOut(duration: 0.22)) {
            logoScaleY = 1
            lineOpacity = 0
        }
        withAnimation(.easeOut(duration: 0.4)) { flash = 0 }
        await pause(0.24)

        // Petit grésillement.
        for value in [0.45, 1, 0.7, 1] {
            logoOpacity = value
            await pause(0.04)
        }

        // Étincelle et halos.
#if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.8)
#endif
        sparkOpacity = 1
        withAnimation(.easeOut(duration: 0.5)) {
            spark = 1.7
            sparkOpacity = 0
        }
        withAnimation(.easeInOut(duration: 0.6)) { glow = 1 }
        await pause(0.15)

        for count in 1...Self.title.count {
            withAnimation(.easeOut(duration: 0.12)) { letters = count }
            await pause(0.055)
        }
        // Le titre reste un instant avant le fondu.
        await pause(0.7)
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeIn(duration: 0.35)) { leaving = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { onFinish() }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

/// Animation de démarrage du thème Liquid Glass, au même rythme que l'animation cathodique (le son « Puissance » est
/// calé dessus) : sur le fond coloré du thème, une goutte de verre se forme (0,12 s), s'étire en plaque d'icône où le
/// logo apparaît à travers le verre (0,41 s), une onde de verre part du logo avec une petite vibration (0,81 s), puis
/// « PLAYTENDO » s'écrit. Jouée une fois à l'ouverture, plus rien ne bouge ensuite. Un toucher la passe ; version
/// sobre si « Réduire les animations » est activé. Vrai verre sur iOS 26, flou du système avant (`liquidGlass`).
private struct GlassBootView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var plate: CGFloat = 0
    @State private var radius: CGFloat = 0
    @State private var logoOpacity = 0.0
    @State private var logoBlur: CGFloat = 14
    @State private var logoScale: CGFloat = 0.82
    @State private var wave: CGFloat = 1
    @State private var waveOpacity = 0.0
    @State private var letters = 0
    @State private var leaving = false
    @State private var finished = false

    private let logoSize: CGFloat = 196
    /// Bord de verre visible autour du logo.
    private let rim: CGFloat = 14
    private var plateSize: CGFloat { logoSize + rim * 2 }
    /// Coins de la plaque concentriques à ceux du logo (forme des icônes d'Apple).
    private var plateRadius: CGFloat { logoSize * 0.2237 + rim }

    var body: some View {
        ZStack {
            CyberBackground()

            VStack(spacing: 30) {
                ZStack {
                    // Onde de verre au « tic » du son.
                    RoundedRectangle(cornerRadius: plateRadius, style: .continuous)
                        .stroke(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.25)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2.5)
                        .frame(width: plateSize, height: plateSize)
                        .scaleEffect(wave)
                        .opacity(waveOpacity)

                    // Goutte, puis plaque de verre où le logo apparaît.
                    Image(platformImage: CRTBootView.logo)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: logoSize, height: logoSize)
                        .clipShape(RoundedRectangle(cornerRadius: logoSize * 0.2237, style: .continuous))
                        .blur(radius: logoBlur)
                        .scaleEffect(logoScale)
                        .opacity(logoOpacity)
                        .frame(width: plate, height: plate)
                        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
                        .liquidGlass(RoundedRectangle(cornerRadius: radius, style: .continuous))
                }
                .frame(height: plateSize)

                HStack(spacing: 0) {
                    ForEach(CRTBootView.title.indices, id: \.self) { index in
                        Text(String(CRTBootView.title[index]))
                            .opacity(index < letters ? 1 : 0)
                            .offset(y: index < letters ? 0 : 6)
                    }
                }
                .font(.display(34, weight: 900))
                .tracking(6)
                .foregroundStyle(Neon.text)
            }
        }
        .opacity(leaving ? 0 : 1)
        .scaleEffect(leaving && !reduceMotion ? 1.06 : 1)
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .task { await run() }
        .accessibilityLabel("PlayTendo")
    }

    private func run() async {
        BootSound.play()
        if reduceMotion {
            plate = plateSize
            radius = plateRadius
            withAnimation(.easeOut(duration: 0.4)) {
                logoOpacity = 1
                logoBlur = 0
                logoScale = 1
                letters = CRTBootView.title.count
            }
            await pause(1.1)
            finish()
            return
        }

        // La goutte se forme.
        await pause(0.12)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) {
            plate = 58
            radius = 29
        }
        await pause(0.29)

        // Elle s'étire en plaque d'icône ; le logo se dessine à travers le verre.
        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
            plate = plateSize
            radius = plateRadius
        }
        withAnimation(.easeOut(duration: 0.45).delay(0.06)) {
            logoOpacity = 1
            logoBlur = 0
            logoScale = 1
        }
        await pause(0.4)

        // Onde de verre et petite vibration.
#if os(iOS)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.8)
#endif
        waveOpacity = 0.9
        withAnimation(.easeOut(duration: 0.7)) {
            wave = 1.8
            waveOpacity = 0
        }
        await pause(0.15)

        for count in 1...CRTBootView.title.count {
            withAnimation(.easeOut(duration: 0.12)) { letters = count }
            await pause(0.055)
        }
        await pause(0.7)
        finish()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeIn(duration: 0.35)) { leaving = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { onFinish() }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}

/// Lignes de balayage par-dessus l'animation, comme un écran cathodique.
private struct BootScanlines: View {
    var body: some View {
        Canvas { context, size in
            var lines = Path()
            var y: CGFloat = 0
            while y < size.height {
                lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                y += 3
            }
            context.fill(lines, with: .color(.black.opacity(0.22)))
        }
        .allowsHitTesting(false)
    }
}
