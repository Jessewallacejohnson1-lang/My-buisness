//
//  OnboardingTyped.swift
//  Block Party — onboarding's typed pages, the first six a new account meets (BP app onboarding 73, mock v6;
//  Reference: Stella's first pages, BP app `references/typed-welcome/`): the welcome, then what to call you, a color,
//  an event you love, gender and birthday. White words typed onto black a letter at a time, a soft tick for each
//  letter, then the answer and Next come in. A tap anywhere shows the words at once. `OnboardingFlow` owns the black
//  backdrop, the back chevron and the yellow glass Next; the answers live in `OnboardingStore`.
//

import SwiftUI

/// What a typed page says and when each letter shows. The rate, the fade and the pauses are measured off the
/// Reference at 60 frames a second; `lead` and `breath` are the mock's own.
nonisolated enum TypedScript {
    /// One line as laid out: its words, then the BlockParty. name as the logo art where the line ends on it.
    struct Line: Equatable {
        let words: String
        var logo = false
        /// When its first letter starts to show, and the logo's first, in seconds from the page's start.
        var start = 0.0
        var logoStart = 0.0
    }

    struct Paragraph: Equatable {
        var lines: [Line]
        /// The small grey line under it, and when it fades in.
        var source: String? = nil
        var sourceAt = 0.0
    }

    struct Timed: Equatable {
        var paragraphs: [Paragraph]
        /// One for each letter that isn't a space, and for each of the name's letters.
        var ticks: [Double]
        /// The last letter has started; the answer and Next come `answerAfter` later.
        var end: Double
        /// When the page counts as typed: its answer and Next come in.
        var answer: Double
    }

    /// The welcome's first page, how BlockParty began (Jesse, 2026-12-30, BP app onboarding 81), which goes by itself:
    /// `hold` after its last letter it fades, the screen is black for `blank`, the name shows alone in the middle,
    /// and `hold` later that gives way to `study` (Stella's first page leaves the same way, onboarding 78). "St."
    /// and "Joseph" never part over two lines.
    static let welcome = [
        Paragraph(lines: [Line(words: "A 17-year-old from St.\u{00A0}Joseph, MN had an idea to make a positive impact on his community.")]),
        Paragraph(lines: [Line(words: "And decided to bring it to fruition.")]),
    ]

    /// The name on a line of its own, between the story and the study when every word shows at once.
    static let name = [Paragraph(lines: [Line(words: "", logo: true)])]

    /// The welcome's second page, which asks nothing (Jesse, 2026-12-24). The 48% is Fancourt and Tymoszuk, British Journal of
    /// Psychiatry 214(4), 2019: adults 50 and over, a link, not proof of cause; "community event" is Jesse's word. The
    /// loneliness is Tymoszuk, Perkins, Fancourt and Williamon, Social Psychiatry and Psychiatric Epidemiology 55(7),
    /// 2019: 6,222 adults of the same English ageing study, going every few months or more went with lower odds of
    /// loneliness; also a link. The 48% is depression's alone, so it never sits on loneliness (Jesse, 2026-12-25).
    static let study = [
        Paragraph(lines: [Line(words: "Going to a community event once a month is linked to less loneliness and a 48% lower risk of depression.")],
                  source: "University College London, 2019 · adults 50+"),
    ]

    /// What VoiceOver reads on the welcome, its three pages as one run.
    static let welcomeSpoken = "A 17-year-old from St. Joseph, Minnesota had an idea to make a positive impact on his community. And decided to bring it to fruition. Block Party. Going to a community event once a month is linked to less loneliness and a 48% lower risk of depression. University College London, 2019. Adults over 50."

    /// One letter each 34 ms, each fading in over 100 ms; 1.35 s between paragraphs; the answer 0.3 s after the last
    /// letter. A tap shows every word over 0.15 s.
    static let letter = 0.034
    static let fade = 0.1
    static let pause = 1.35
    static let answerAfter = 0.3
    /// How long the welcome's story, and then its name, stay once they are whole.
    static let hold = 1.4
    /// The black between the story's fade and the name (Jesse, 2026-12-30: yes to 1.0 s).
    static let blank = 1.0
    static let skip = 0.15
    /// Before the welcome's first letter; before a question's, counted from the tap that left the page before it
    /// (that page fades out over `leave` first); between a paragraph's lines; and before a paragraph's source line.
    static let lead = 0.5
    static let pageLead = 0.7
    static let leave = 0.25
    static let breath = 0.25
    static let sourceAfter = 0.2
    /// The name's letters, B to the full stop.
    static let logoLetters = 11
    /// The tick for each letter: Apple's soft impact at this strength, on every `tickEvery`th letter. Guessed until
    /// Jesse feels them on his iPhone (a recording shows no haptic).
    static let tickStrength = 0.4
    static let tickEvery = 1
    /// The name and its comma lead the event question up to this many letters.
    static let nameLimit = 14

    /// A question page: one paragraph, one line.
    static func question(_ words: String) -> [Paragraph] { [Paragraph(lines: [Line(words: words)])] }

    /// "Hey Avery, pick a color.", from the first word of the name; no name asks plainly.
    static func colorQuestion(name: String?) -> String {
        firstWord(name).map { "Hey \($0), pick a color." } ?? "Pick a color."
    }

    /// "Avery, what's an event you love going to?"; a first word past `nameLimit` letters is left out.
    static func eventQuestion(name: String?) -> String {
        guard let first = firstWord(name), first.count <= nameLimit else { return "What’s an event you love going to?" }
        return "\(first), what’s an event you love going to?"
    }

    static func firstWord(_ name: String?) -> String? {
        name?.split(separator: " ").first.map(String.init)
    }

    static func timed(_ script: [Paragraph], lead: Double, answerAfter: Double = TypedScript.answerAfter) -> Timed {
        var clock = lead
        var letters: [Double] = []
        var paragraphs = script
        for p in paragraphs.indices {
            for l in paragraphs[p].lines.indices {
                if l > 0 { clock += breath }
                paragraphs[p].lines[l].start = clock
                let line = paragraphs[p].lines[l]
                for (n, character) in line.words.enumerated() where !character.isWhitespace {
                    letters.append(clock + Double(n) * letter)
                }
                clock += Double(line.words.count) * letter
                guard line.logo else { continue }
                clock += letter   // the space typed before the name
                paragraphs[p].lines[l].logoStart = clock
                letters += (0..<logoLetters).map { clock + Double($0) * letter }
                clock += Double(logoLetters) * letter
            }
            paragraphs[p].sourceAt = clock + sourceAfter
            clock += pause
        }
        let ticks = letters.enumerated().filter { $0.offset % tickEvery == 0 }.map(\.element)
        let end = clock - pause
        return Timed(paragraphs: paragraphs, ticks: ticks, end: end, answer: end + answerAfter)
    }

    /// Every word at once, with no ticks: Reduce Motion, VoiceOver, and the UI tests.
    static func atOnce(reduceMotion: Bool, voiceOver: Bool) -> Bool {
        #if DEBUG
        if LaunchFlags.has(.uiTests) { return true }
        #endif
        return reduceMotion || voiceOver
    }

    /// How strongly letter `n` of a line shows at `clock`: nothing till its turn, full `fade` later.
    static func strength(letter n: Int, start: Double, clock: Double, step: Double = letter, fade: Double = fade) -> Double {
        min(max((clock - start - Double(n) * step) / fade, 0), 1)
    }

    /// A tick due at `due` fires at `now` unless it is more than one letter late (the app came back from the
    /// background), so they never fire in a burst.
    static func ticks(due: Double, now: Double) -> Bool { now - due <= letter }
}

/// The mock's measures (BP app `references/typed-welcome/mock.html`, at 402 x 874 pt).
nonisolated enum TypedMetric {
    /// Inter Tight SemiBold 26 on a 34 pt line, 32 pt in from each side, the first line 262 pt down the screen. A
    /// phone under 700 pt tall (the iPhone SE) starts 110 pt down, so the keyboard clears the answer.
    static let size: CGFloat = 26
    static let line: CGFloat = 34
    static let side: CGFloat = 32
    static let top: CGFloat = 262
    static let shortTop: CGFloat = 110
    /// Apple's 15 on a 20 pt line, white at 60%: the welcome's source, 12 pt under its paragraph, and the line under
    /// an answer, 14 pt under it.
    static let smallSize: CGFloat = 15
    static let smallLine: CGFloat = 20
    static let sourceGap: CGFloat = 12
    static let smallGap: CGFloat = 14
    static let sourceFade = 0.4
    /// The logo's capitals as tall as the words': 25 pt from its ascenders to its descender, a word space after "to".
    static let logo: CGFloat = 25
    static let logoGap: CGFloat = 7
    /// The name alone in the welcome's middle: as tall as the Splash screen's, which makes it 179 pt wide (Jesse,
    /// 2026-12-30). It fades in over `riseTime`.
    static let name: CGFloat = 36
    /// The logo's baseline, down its art (row 171 of 216, the foot of the B).
    static let logoBaseline: CGFloat = 171.0 / 216
    /// An answer's line: 8 pt under its letters, 1 pt of white at 28%, then 12 pt.
    static let underGap: CGFloat = 8
    static let under: CGFloat = 1
    static let underBelow: CGFloat = 12
    /// The answer and Next come in 8 pt up over 0.4 s.
    static let rise: CGFloat = 8
    static let riseTime = 0.4
    /// Next: 16 pt in from each side and 58 pt over the screen's bottom (the home indicator's 34 under it).
    static let pillSide: CGFloat = 16
    static let pillLift: CGFloat = 58 - 34
    /// Pick a color: nine 84 pt circles, the rows 20 pt apart; picked wears a 3 pt white ring 4 pt off it.
    static let circle: CGFloat = 84
    static let circleRows: CGFloat = 20
    static let ring: CGFloat = 3
    static let ringGap: CGFloat = 4
    /// Gender: 52 pt pills, 12 pt apart, their words at 20.
    static let pill: CGFloat = 52
    static let pillGap: CGFloat = 12
    static let pillWords: CGFloat = 20
    /// The page's fade: the picked color at 17%, rising from 35% down the screen to the bottom.
    static let fadeFrom: CGFloat = 0.35
    static let fadeStrength = 0.17
    /// Find your friends' logo, 210 pt wide, 4 pt under its line.
    static let logoTop: CGFloat = 4
    /// Contacts' question, 18 pt under its icon circle (Luma's, onboarding 34).
    static let headingGap: CGFloat = 18
    /// Circles and crests under a tap step's typed question: from 70%, 40 ms apart, each over 0.46 s; the 15th and on
    /// come with the 14th (BP app onboarding 76, the mock's).
    static let entranceFrom: CGFloat = 0.7
    static let entranceTime = 0.46
    static let entranceGap = 0.04
    static let entranceLast = 14
}

/// The nine colors "pick a color" offers, saved by name (`town_profiles.color`). BP yellow first; the rest are colors
/// the app already draws with, and none of the old brand's orange, coral, peach or plum.
enum OnboardingColor: String, CaseIterable {
    case yellow, red, pink, violet, blue, sky, teal, green, silver

    var hue: Color {
        switch self {
        case .yellow: Hue.brandDisc
        case .red:    Hue.heart
        case .pink:   Hue.heartBurstPink
        case .violet: Hue.pickViolet
        case .blue:   Hue.businessBlue
        case .sky:    Hue.pickSky
        case .teal:   Hue.pickTeal
        case .green:  Hue.pickCheck
        case .silver: Hue.pickSilver
        }
    }

    var label: String { rawValue.capitalized }

    /// The fade and the caret on every typed page: the pick, or BP yellow with none.
    static func tint(_ pick: String?) -> Color { pick.flatMap(OnboardingColor.init(rawValue:))?.hue ?? Hue.brandDisc }

    /// White words on the four deep colors, ink on the rest (BP app onboarding 76): white on Blue is 2.9 to 1, as the
    /// business page's blue Yes was; the other three 3.7 or more.
    var whiteWords: Bool { [.red, .pink, .violet, .blue].contains(self) }

    /// The words on a button in `pick`: ink with none.
    static func words(_ pick: OnboardingColor?) -> Color { pick?.whiteWords == true ? .white : Hue.onBrandDisc }

    /// A button in `pick` that can't go on yet: the color mixed 45% into white; butter for BP yellow or none, as before.
    static func waiting(_ pick: OnboardingColor?) -> Color {
        guard let pick, pick != .yellow else { return Hue.nextButter }
        return pick.hue.mix(with: .white, by: 0.55)
    }
}

/// Draws a line's letters each at its own strength, so the line is laid out whole before its first letter shows and no
/// word jumps to the next line as it types.
private nonisolated struct TypedLetters: TextRenderer {
    var start: Double
    var clock: Double
    /// 1 once the typing is over or skipped: every letter full.
    var all: Double
    /// The time between letters: none for the source line, which fades in as one.
    var step = TypedScript.letter
    var fade = TypedScript.fade

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(clock, all) }
        set { clock = newValue.first; all = newValue.second }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        var n = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    var letter = context
                    letter.opacity = max(all, TypedScript.strength(letter: n, start: start, clock: clock, step: step, fade: fade))
                    letter.draw(glyph)
                    n += 1
                }
            }
        }
    }
}

/// Wipes the logo in from its left over its letters' time, behind an edge as soft as a letter's fade.
private struct LogoWipe: ViewModifier, Animatable {
    var start: Double
    var clock: Double
    var all: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(clock, all) }
        set { clock = newValue.first; all = newValue.second }
    }

    func body(content: Content) -> some View {
        let span = Double(TypedScript.logoLetters) * TypedScript.letter
        let soft = TypedScript.fade / span
        // The edge's leading side, from `-soft` (nothing shows) to 1 (all of it).
        let shown = max(all, min(max((clock - start) / span, 0), 1))
        let edge = shown * (1 + soft) - soft
        content.mask {
            LinearGradient(stops: [.init(color: .black, location: edge), .init(color: .clear, location: edge + soft)],
                           startPoint: .leading, endPoint: .trailing)
        }
    }
}

/// A page's words typed out a letter at a time with a soft tick for each, then `typed` set, `answerAfter` past the
/// last letter; shown whole at once once `typed` is (a tap, Reduce Motion, VoiceOver). The typed pages' words, and
/// every tap step's question from the photo to notifications (BP app onboarding 76).
struct TypedWords: View {
    let script: TypedScript.Timed
    /// What VoiceOver reads for the words.
    let spoken: String
    var color: Color = .white
    var alignment: HorizontalAlignment = .leading
    /// The logo's height: the words' capitals inline, Find your friends' 210 pt wide on its own line.
    var logo: CGFloat = TypedMetric.logo
    /// The phone number's and its code's are larger (BP app onboarding 82).
    var size = TypedMetric.size
    var line = TypedMetric.line
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool

    /// Seconds since the page came, run by one linear animation; the letters read their strength off it.
    @State private var clock = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private var all: Double { typed ? 1 : 0 }

    var body: some View {
        VStack(alignment: alignment, spacing: TypedMetric.line) {
            ForEach(Array(script.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                VStack(alignment: alignment, spacing: 0) {
                    ForEach(Array(paragraph.lines.enumerated()), id: \.offset) { _, line in row(line) }
                    if let source = paragraph.source {
                        TypedSmallLine(source)
                            .textRenderer(TypedLetters(start: paragraph.sourceAt, clock: clock, all: all, step: 0,
                                                       fade: TypedMetric.sourceFade))
                            .padding(.top, TypedMetric.sourceGap)
                    }
                }
            }
        }
        .typedWords(color, size: size, line: line)
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($focused)
        // A relaunch that resumes here types once the launch over it has gone.
        .task(id: LaunchStage.shared.finished) { if LaunchStage.shared.finished { await type() } }
    }

    @ViewBuilder private func row(_ line: TypedScript.Line) -> some View {
        let words = Text(line.words)
            .textRenderer(TypedLetters(start: line.start, clock: clock, all: all))
        if line.logo && line.words.isEmpty {
            // The logo on a line of its own (Find your friends), as wide as the step drew it before.
            BlockPartyWordmark(height: logo)
                .modifier(LogoWipe(start: line.logoStart, clock: clock, all: all))
                .padding(.top, TypedMetric.logoTop)
        } else if line.logo {
            HStack(alignment: .firstTextBaseline, spacing: TypedMetric.logoGap) {
                words
                BlockPartyWordmark(height: logo)
                    .alignmentGuide(.firstTextBaseline) { $0.height * TypedMetric.logoBaseline }
                    .modifier(LogoWipe(start: line.logoStart, clock: clock, all: all))
            }
        } else {
            words.fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Runs the clock and ticks once for each letter, then shows what comes after the words.
    private func type() async {
        guard !typed else { return }
        guard !TypedScript.atOnce(reduceMotion: reduceMotion, voiceOver: voiceOver) else { typed = true; return }
        Haptics.prepare()
        let began = ContinuousClock.now
        withAnimation(.linear(duration: script.end + TypedScript.fade)) { clock = script.end + TypedScript.fade }
        for tick in script.ticks {
            try? await Task.sleep(until: began + .seconds(tick), clock: .continuous)
            if Task.isCancelled || typed { return }
            if TypedScript.ticks(due: tick, now: (ContinuousClock.now - began) / .seconds(1)) { Haptics.letter() }
        }
        try? await Task.sleep(until: began + .seconds(script.answer), clock: .continuous)
        if !Task.isCancelled { typed = true }
    }
}

/// One typed page: its words typed out, then `answer` under them, one empty line down.
struct OnboardingTypedPage<Answer: View>: View {
    let script: TypedScript.Timed
    /// What VoiceOver reads for the words.
    let spoken: String
    /// A phone under 700 pt tall: the words start higher.
    var short = false
    /// The typing is over, by itself or by a tap: the answer shows, and the flow brings Next.
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool
    /// What a tap does once the words are whole: nothing, but on the welcome's first page.
    var onward: (() -> Void)? = nil
    @ViewBuilder let answer: Answer

    @State private var came = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: TypedMetric.line) {
            TypedWords(script: script, spoken: spoken, typed: $typed, focused: $focused)
            answer
                .typedRest(typed)
        }
        .typedWords()
        .padding(.horizontal, TypedMetric.side)
        .padding(.top, short ? TypedMetric.shortTop : TypedMetric.top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
        .onTapGesture { skip() }
        .ignoresSafeArea(.container)
        // The words hold their spot as the keyboard comes; only Next rides it.
        .ignoresSafeArea(.keyboard)
        // Large text grows the words, never under Next (an iPhone SE at the largest sizes).
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// A tap anywhere: every word now, over a short fade, and the answer. Not while the page before is still leaving,
    /// so Next's second tap skips nothing.
    private func skip() {
        guard !typed else { onward?(); return }
        guard Date.now.timeIntervalSince(came) > TypedScript.leave else { return }
        withAnimation(.easeOut(duration: TypedScript.skip)) { typed = true }
    }
}

/// The typed welcome (BP app onboarding 81): the story of how BlockParty began types and holds, then fades out whole;
/// after a second of black the name shows alone in the middle, holds, and fades; and the study types in its place, as
/// Stella's first page gives way to its second (onboarding 78). A tap shows the story or the name at once, and a tap
/// on either whole goes on. With every word at once (Reduce Motion, VoiceOver) all three are one page, which starts
/// higher so its last line clears Next, and nothing leaves by itself.
struct OnboardingTypedWelcome: View {
    var short = false
    /// The study is whole: the flow brings Next.
    @Binding var typed: Bool
    @AccessibilityFocusState.Binding var focused: Bool

    private enum Stage { case story, name, study }

    @State private var stage = Stage.story
    @State private var told = false
    @State private var named = false
    @State private var nameCame = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private static let story = TypedScript.timed(TypedScript.welcome, lead: TypedScript.lead, answerAfter: 0)
    private static let study = TypedScript.timed(TypedScript.study, lead: TypedScript.pageLead)
    private static let whole = TypedScript.timed(TypedScript.welcome + TypedScript.name + TypedScript.study, lead: TypedScript.lead)

    var body: some View {
        ZStack {
            if TypedScript.atOnce(reduceMotion: reduceMotion, voiceOver: voiceOver) {
                // Too tall for an iPhone SE: there it scrolls, and its end comes up a line clear of Next. A phone it
                // fits never moves.
                ScrollView {
                    page(Self.whole, short: true, typed: $typed)
                }
                .scrollBounceBehavior(.basedOnSize)
                .contentMargins(.bottom, TypedMetric.pillLift + OnboardingNextBar.height + TypedMetric.line,
                                for: .scrollContent)
                .ignoresSafeArea(.container, edges: .top)
            } else {
                switch stage {
                case .story:
                    page(Self.story, short: short, typed: $told, onward: { go(.name) })
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                        .task(id: told) {
                            guard told else { return }
                            try? await Task.sleep(for: .seconds(TypedScript.hold))
                            if !Task.isCancelled { go(.name) }
                        }
                case .name:
                    name
                        .transition(.asymmetric(insertion: .identity, removal: .opacity))
                case .study:
                    page(Self.study, short: short, typed: $typed)
                        .transition(.identity)
                }
            }
        }
    }

    /// The name alone in the screen's middle: in over `riseTime` with one soft tick once the story has left and the
    /// black has held, then on to the study `hold` after it is whole.
    private var name: some View {
        BlockPartyWordmark(height: TypedMetric.name)
            .foregroundStyle(.white)
            .opacity(named ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture { nameTapped() }
            .ignoresSafeArea(.container)
            .accessibilityLabel("Block Party")
            .onAppear { nameCame = .now }
            .task {
                try? await Task.sleep(for: .seconds(TypedScript.leave + TypedScript.blank))
                if Task.isCancelled { return }
                if !named {
                    Haptics.letter()
                    withAnimation(.easeOut(duration: TypedMetric.riseTime)) { named = true }
                }
            }
            .task(id: named) {
                guard named else { return }
                try? await Task.sleep(for: .seconds(TypedMetric.riseTime + TypedScript.hold))
                if !Task.isCancelled { go(.study) }
            }
    }

    private func page(_ script: TypedScript.Timed, short: Bool, typed: Binding<Bool>, onward: (() -> Void)? = nil) -> some View {
        OnboardingTypedPage(script: script, spoken: TypedScript.welcomeSpoken, short: short, typed: typed,
                            focused: $focused, onward: onward) { EmptyView() }
    }

    /// A tap on the black shows the name at once, and a tap on the name goes on; not while the story is still leaving.
    private func nameTapped() {
        guard !named else { go(.study); return }
        guard Date.now.timeIntervalSince(nameCame) > TypedScript.leave else { return }
        withAnimation(.easeOut(duration: TypedScript.skip)) { named = true }
    }

    private func go(_ next: Stage) {
        guard stage != next else { return }
        withAnimation(.linear(duration: TypedScript.leave)) { stage = next }
    }
}

extension View {
    /// What comes after the typed words: in 8 pt up over 0.4 s once they have typed, taking no tap before.
    func typedRest(_ typed: Bool) -> some View { modifier(TypedRest(typed: typed)) }

    /// A circle or crest under typed words: in from 70% one after another, 40 ms apart, each over 0.46 s, once the
    /// words have typed (BP app onboarding 76, the mock's).
    func typedEntrance(_ typed: Bool, index: Int) -> some View { modifier(TypedEntrance(typed: typed, index: index)) }
}

private struct TypedRest: ViewModifier {
    let typed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(typed ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: TypedMetric.riseTime), value: typed)
            .offset(y: typed || reduceMotion ? 0 : TypedMetric.rise)
            .animation(reduceMotion ? nil : Motion.outQuint(TypedMetric.riseTime), value: typed)
            .allowsHitTesting(typed)
            .accessibilityHidden(!typed)
    }
}

private struct TypedEntrance: ViewModifier {
    let typed: Bool
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(typed ? 1 : 0)
            .scaleEffect(typed || reduceMotion ? 1 : TypedMetric.entranceFrom)
            .animation(reduceMotion ? nil : Motion.outQuint(TypedMetric.entranceTime)
                .delay(Double(min(index, TypedMetric.entranceLast)) * TypedMetric.entranceGap), value: typed)
            .allowsHitTesting(typed)
    }
}

extension View {
    /// The typed pages' letters: white Inter Tight SemiBold 26 on a 34 pt line, -1% tracking; ink on a white step.
    func typedWords(_ color: Color = .white, size: CGFloat = TypedMetric.size, line: CGFloat = TypedMetric.line) -> some View {
        font(.displaySemi(size))
            .tracking(-size / 100)
            .lineHeight(.multiple(factor: line / size))
            .foregroundStyle(color)
    }
}

/// The small line: the welcome's source, "Only you see this."
struct TypedSmallLine: View {
    let words: String
    init(_ words: String) { self.words = words }

    var body: some View {
        Text(words)
            .font(.apple(TypedMetric.smallSize))
            .tracking(0)
            .lineHeight(.multiple(factor: TypedMetric.smallLine / TypedMetric.smallSize))
            .foregroundStyle(.white.opacity(0.6))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// An answer's underline, under whatever sits on it.
private struct TypedUnderline: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.bottom, TypedMetric.underGap)
            .frame(maxWidth: .infinity, minHeight: TypedMetric.line + TypedMetric.underGap, alignment: .bottomLeading)
            .overlay(alignment: .bottom) { Rectangle().fill(.white.opacity(0.28)).frame(height: TypedMetric.under) }
            .padding(.bottom, TypedMetric.underBelow)
    }
}

/// An answer typed on an underlined line in the question's letters: the name, the event. The keyboard comes once the
/// question has typed (not under VoiceOver, so the question is heard first).
struct TypedAnswerLine: View {
    @Binding var text: String
    let hint: String
    /// What VoiceOver calls the line, where the hint is an example.
    var spoken: String?
    let limit: Int
    let content: UITextContentType?
    let capitals: TextInputAutocapitalization
    let caret: Color
    let box: NameBox
    /// The flow's, so a move to the next page drops the keyboard first.
    var typing: FocusState<NameBox?>.Binding
    let typed: Bool
    let submit: () -> Void

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        TextField(hint, text: $text, prompt: Text(hint).foregroundStyle(.white.opacity(0.3)))
            .textContentType(content)
            .textInputAutocapitalization(capitals)
            .autocorrectionDisabled()
            .submitLabel(.next)
            .onSubmit(submit)
            .focused(typing, equals: box)
            .tint(caret)
            // Its own geometry: without it the hint rode the keyboard's drop down the page and back as the page left.
            .geometryGroup()
            .modifier(TypedUnderline())
            // The whole line takes the tap.
            .contentShape(Rectangle())
            .onTapGesture { typing.wrappedValue = box }
            .accessibilityLabel(spoken ?? hint)
            .onChange(of: typed, initial: true) { _, typed in if typed, !voiceOver { typing.wrappedValue = box } }
            // The line stops at the limit as it is typed, as Edit profile's does.
            .onChange(of: text) { _, now in if now.count > limit { text = String(now.prefix(limit)) } }
    }
}

/// Pick a color: nine circles, three to a row, the columns spread to the words' edges. A tap rings one and turns the
/// page's fade to it; a second tap takes it off.
struct TypedColorGrid: View {
    @Binding var pick: String?

    var body: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: TypedMetric.circleRows) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        let color = OnboardingColor.allCases[row * 3 + column]
                        circle(color)
                            .frame(maxWidth: .infinity, alignment: column == 0 ? .leading : column == 1 ? .center : .trailing)
                    }
                }
            }
        }
    }

    private func circle(_ color: OnboardingColor) -> some View {
        let on = pick == color.rawValue
        return Button {
            Haptics.selection()
            pick = on ? nil : color.rawValue
        } label: {
            Circle()
                .fill(color.hue)
                .frame(width: TypedMetric.circle, height: TypedMetric.circle)
                .overlay {
                    Circle()
                        .strokeBorder(.white.opacity(on ? 1 : 0), lineWidth: TypedMetric.ring)
                        .padding(-(TypedMetric.ring + TypedMetric.ringGap))
                }
                .animation(.easeOut(duration: 0.2), value: on)
                .contentShape(Circle())
        }
        .buttonStyle(.press(.squish))
        .accessibilityLabel(color.label)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Gender: four equal pills, two to a row, and who sees it. Optional: a tap on the picked one clears it. The kids page
/// wears the same pills with its two answers, one row (onboarding 75).
struct TypedGenderPills: View {
    var options = Self.genders
    @Binding var pick: String?
    /// The picked color, which the picked answer wears (BP app onboarding 76); white with none.
    var color: OnboardingColor?

    static let genders = [(value: "female", label: "Female"), (value: "male", label: "Male"),
                          (value: "nonbinary", label: "Nonbinary"), (value: "other", label: "Not listed")]
    static let yesNo = [(value: "yes", label: "Yes"), (value: "no", label: "No")]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Grid(horizontalSpacing: TypedMetric.pillGap, verticalSpacing: TypedMetric.pillGap) {
                ForEach(0..<options.count / 2, id: \.self) { row in
                    GridRow {
                        ForEach(options[(row * 2)..<(row * 2 + 2)], id: \.value) { option in
                            pill(option.label, on: pick == option.value) {
                                pick = pick == option.value ? nil : option.value
                            }
                        }
                    }
                }
            }
            TypedSmallLine("Only you see this.")
                .padding(.top, TypedMetric.smallGap)
        }
    }

    private func pill(_ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.displaySemi(TypedMetric.pillWords))
                .tracking(-TypedMetric.pillWords / 100)
                .lineLimit(1)
                .minimumScaleFactor(0.7)   // the largest text sizes, in a half-width pill
                .foregroundStyle(on ? OnboardingColor.words(color) : .white)
                .frame(maxWidth: .infinity, minHeight: TypedMetric.pill)
                .background(on ? fill : .white.opacity(0.06), in: Capsule())
                .overlay { Capsule().strokeBorder(on ? fill : .white.opacity(0.28), lineWidth: 1) }
                .contentShape(Capsule())
                .animation(.easeOut(duration: 0.18), value: on)
        }
        .buttonStyle(.press(.squish, haptic: true))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// The picked answer's fill: the color, white with none.
    private var fill: Color { color?.hue ?? .white }
}

/// Birthday: the date on an underlined line in the question's letters, grey "Your birthday" until Apple's wheel
/// turns, then the age and who sees it.
struct TypedBirthdayLine: View {
    let date: Date?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(date.map { $0.formatted(Date.FormatStyle(date: .long, time: .omitted, timeZone: OnboardingAge.calendar.timeZone)) }
                 ?? "Your birthday")
                .foregroundStyle(.white.opacity(date == nil ? 0.3 : 1))
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .modifier(TypedUnderline())
            TypedSmallLine(date.map { "\(OnboardingAge.years(from: $0, to: now)) years old. Only you see your birthday." }
                           ?? "Only you see your birthday.")
                .padding(.top, TypedMetric.smallGap)
        }
        .accessibilityElement(children: .combine)
    }
}
