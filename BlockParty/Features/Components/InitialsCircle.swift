//
//  InitialsCircle.swift
//  Block Party — a name's initials in Apple's rounded font, white on a circle of two tones: your Profile's round button
//  without a photo (BP app you-tab 17), and a host, Place or Group with no logo and no photo on every screen (Jesse,
//  2026-12-27 and 2026-12-28, town-feed 102 and 103, `references/initials-circle-everywhere/`).
//

import SwiftUI

struct InitialsCircle: View {
    let letters: String
    let size: CGFloat
    let top: Color
    let foot: Color

    /// The letters' size over the circle's: 17 pt on 38, a 12 pt cap height.
    static let share: CGFloat = 17 / 38
    /// How much black the foot of a picked color has.
    static let footBlack = 0.18

    var body: some View {
        Text(letters)
            .font(.glyph(Self.letterSize(size), weight: .semibold, design: .rounded))
            .foregroundStyle(Hue.initialsInk)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [top, foot], startPoint: .top, endPoint: .bottom))
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

extension InitialsCircle {
    /// Two letters don't read on a circle under this, the mark beside a small card's host: it shows the first alone.
    static let twoLetters: CGFloat = 20
    /// That one letter's size over its circle's, larger than two letters' so it reads: 9 pt on 14.
    static let oneShare: CGFloat = 9 / 14

    static func letterSize(_ size: CGFloat) -> CGFloat { (size * (size < twoLetters ? oneShare : share)).rounded() }

    /// A host's or Place's: the color is its name's own. A name not read yet is plain grey, so no wrong letters or color
    /// show first.
    init(name: String, size: CGFloat) {
        guard !name.isEmpty else { self.init(letters: "", size: size, top: Hue.fill, foot: Hue.fill); return }
        let color = Self.color(for: name), letters = Self.letters(name)
        self.init(letters: size < Self.twoLetters ? String(letters.prefix(1)) : letters, size: size, top: color.hue,
                  foot: color.hue.mix(with: .black, by: Self.footBlack, in: .device))
    }

    /// The name's initials, a word with no letter or number in it (an emoji, a dash) passed over.
    nonisolated static func letters(_ name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace).filter { $0.contains { $0.isLetter || $0.isNumber } }
        return YouButton.initials(words.joined(separator: " ")) ?? ""
    }

    /// The six Jesse picked for large white letters, of the colors people pick from: no yellow, silver or sky.
    nonisolated static let colors: [OnboardingColor] = [.red, .pink, .violet, .blue, .teal, .green]

    /// The same name has the same color on every phone and every launch, which `hashValue` doesn't give.
    nonisolated static func color(for name: String) -> OnboardingColor {
        colors[Int(name.unicodeScalars.reduce(UInt32(0)) { $0 &* 31 &+ $1.value } % UInt32(colors.count))]
    }
}
