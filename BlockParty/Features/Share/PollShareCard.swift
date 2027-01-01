//
//  PollShareCard.swift
//  Block Party — a shared poll in the share card's frame (BP app backlog 158, `references/poll-share/`, card B; Jesse,
//  2026-12-29: "when you share a poll, it should be a mock of the poll"): the question over its choices on white, then
//  who asks and our name. No counts: a picture that's kept would show old ones.
//

import SwiftUI

struct PollShareFace: View {
    let question: String
    let choices: [String]
    let name: String

    /// Five or six choices sit closer, so the card keeps to its room in the sheet.
    private var many: Bool { choices.count > 4 }
    /// Every line that fits: a choice may be 80 letters.
    private var lines: Int { choices.count > 4 ? 1 : choices.count > 2 ? 2 : 3 }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text(question)
                    .font(.shareTitle(Metric.question))
                    .tracking(ShareMetric.titleTracking * Metric.question)
                    .lineHeight(Font.titleLine(Metric.questionLine))
                    .lineLimit(3)
                    .minimumScaleFactor(ShareMetric.titleShrink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, Metric.underQuestion)
                VStack(spacing: many ? Metric.closeGap : Metric.gap) {
                    ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                        Text(choice)
                            .font(.sans(many ? Metric.closeChoice : Metric.choice))
                            .lineLimit(lines)
                            .minimumScaleFactor(ShareMetric.titleShrink)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, Metric.choiceSide)
                            .padding(.vertical, many ? Metric.closeWrap : Metric.wrap)
                            .frame(maxWidth: .infinity, minHeight: many ? Metric.closeBox : Metric.box, alignment: .leading)
                            .background(Hue.composerBox, in: RoundedRectangle(cornerRadius: many ? Metric.closeCorner : Metric.corner,
                                                                              style: .continuous))
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .foregroundStyle(Hue.ink)
            .padding(.horizontal, Metric.inset)
            .padding(.top, Metric.top)
            .padding(.bottom, Metric.inset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Hue.surface, in: RoundedRectangle(cornerRadius: Radius.shareFace, style: .continuous))

            HStack(spacing: ShareMetric.wordsTop) {
                Text(name)
                    .font(.shareLine(ShareMetric.line))
                    .tracking(ShareMetric.lineTracking * ShareMetric.line)
                    .lineLimit(1)
                Spacer(minLength: 0)
                BlockPartyWordmark(height: ShareMetric.name)
            }
            .foregroundStyle(Hue.surface)
            .opacity(Metric.footOpacity)
            .padding(.horizontal, ShareMetric.lineLead)
            .padding(.top, Metric.footTop)
            .padding(.bottom, Metric.foot)
        }
        .padding([.top, .horizontal], ShareMetric.pad)
        // A picture of a poll, whole at every text size.
        .dynamicTypeSize(.large)
    }

    /// The mock's card B, at 1 CSS px = 1 pt.
    enum Metric {
        static let question: CGFloat = 18
        static let questionLine: CGFloat = 22.0 / 18
        static let underQuestion: CGFloat = 12
        static let top: CGFloat = 14
        static let inset: CGFloat = 12
        static let choice: CGFloat = 15
        static let box: CGFloat = 40
        static let corner: CGFloat = 11
        static let gap: CGFloat = 6
        static let wrap: CGFloat = 8
        static let choiceSide: CGFloat = 13
        static let closeChoice: CGFloat = 14
        static let closeBox: CGFloat = 31
        static let closeCorner: CGFloat = 9
        static let closeGap: CGFloat = 5
        static let closeWrap: CGFloat = 5
        static let footTop: CGFloat = 11
        static let foot: CGFloat = 15
        static let footOpacity: Double = 0.85
    }
}

/// The poll card's size: as wide as every share card and as tall as its choices need, in whole pixels at 3x. The picture
/// that's sent is never narrower than Messages shows whole (`ShareShape.sentNarrowest`).
struct PollShareShape: Layout {
    let sent: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        func height(_ width: CGFloat) -> CGFloat {
            let tall = subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)).height ?? 0
            return (tall * 3).rounded(.up) / 3
        }
        let width = ShareMetric.picture + ShareMetric.pad * 2
        let tall = height(width)
        guard sent, width < tall * ShareShape.sentNarrowest else { return CGSize(width: (width * 3).rounded() / 3, height: tall) }
        return CGSize(width: (tall * ShareShape.sentNarrowest * 3).rounded(.up) / 3, height: tall)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}
