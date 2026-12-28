//
//  InitialsCircle.swift
//  Block Party — a name's initials in Apple's rounded font, white on a circle of two tones: your Profile's round button
//  without a photo (BP app you-tab 17), and a small card with no photo and no logo (Jesse, 2026-12-27, town-feed 102,
//  `references/no-yellow-tile/`).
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
            .font(.glyph((size * Self.share).rounded(), weight: .semibold, design: .rounded))
            .foregroundStyle(Hue.initialsInk)
            .frame(width: size, height: size)
            .background(LinearGradient(colors: [top, foot], startPoint: .top, endPoint: .bottom))
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

extension InitialsCircle {
    /// A host's or Place's: the color is its name's own.
    init(name: String, size: CGFloat) {
        let color = Self.color(for: name)
        self.init(letters: Self.letters(name), size: size, top: color.hue,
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
