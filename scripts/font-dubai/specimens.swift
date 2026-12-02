import AppKit
import CoreText
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let fontURL = root.appendingPathComponent("outputs/font dubai.ttf")
let descriptor = (CTFontManagerCreateFontDescriptorsFromURL(fontURL as CFURL) as? [CTFontDescriptor])!.first!
func display(_ size: CGFloat) -> CTFont {
    CTFontCreateWithFontDescriptor(descriptor, size, nil)
}
let mapped = try JSONDecoder().decode([String].self, from: Data(contentsOf: root.appendingPathComponent("work/characters.json")))
let charset = CTFontCopyCharacterSet(display(30))
for c in mapped {
    for s in c.unicodeScalars { precondition(CFCharacterSetIsLongCharacterMember(charset, s.value), "Missing \(c)") }
}
let visible = mapped.filter { $0 != " " && $0 != "\u{a0}" && $0 != "\u{ad}" }
let ink = CGColor(red: 0.074, green: 0.11, blue: 0.10, alpha: 1)
let cream = CGColor(red: 0.965, green: 0.936, blue: 0.871, alpha: 1)
let muted = CGColor(red: 0.70, green: 0.76, blue: 0.70, alpha: 1)
let deepGreen = CGColor(red: 0.24, green: 0.33, blue: 0.29, alpha: 1)
let lineOnCream = CGColor(red: 0.80, green: 0.80, blue: 0.74, alpha: 1)
let lineOnInk = CGColor(red: 0.26, green: 0.34, blue: 0.30, alpha: 1)
let width = 1500
let left: CGFloat = 88
let right: CGFloat = 1412
let meta = CTFontCreateWithName("Menlo-Regular" as CFString, 20, nil)
func canvas(_ height: Int, _ fill: CGColor) -> CGContext {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(fill)
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return ctx
}
func draw(_ c: CGContext, _ s: String, _ font: CTFont, _ color: CGColor, _ x: CGFloat, _ y: CGFloat, center: Bool = false) {
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attributes))
    let bounds = CTLineGetBoundsWithOptions(line, [.useGlyphPathBounds])
    c.textPosition = CGPoint(x: center ? x-bounds.midX : x, y: y)
    CTLineDraw(line, c)
}
func rule(_ c: CGContext, _ y: CGFloat, _ color: CGColor) {
    c.setFillColor(color)
    c.fill(CGRect(x: left, y: y, width: right-left, height: 1))
}
func grid(_ c: CGContext, _ chars: [String], _ y: CGFloat, _ cols: Int, _ step: CGFloat, _ size: CGFloat, _ color: CGColor, _ stroke: CGColor) {
    let cell = (right-left)/CGFloat(cols)
    let font = display(size)
    for (i, char) in chars.enumerated() {
        let row = CGFloat(i/cols)
        if i%cols == 0 { rule(c, y-row*step-22, stroke) }
        draw(c, char, font, color, left+(CGFloat(i%cols)+0.5)*cell, y-row*step, center: true)
    }
}
func save(_ c: CGContext, _ name: String) {
    let url = root.appendingPathComponent("outputs/"+name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, c.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(destination))
}
let first = canvas(1200, ink)
draw(first, "FONT DUBAI / BLACK", meta, muted, left, 1126)
draw(first, "01 / BASIC LATIN", meta, muted, 1220, 1126)
rule(first, 1096, lineOnInk)
draw(first, "Dubai Jan 2026", display(188), cream, left-8, 877)
draw(first, "A–Z / a–z", meta, muted, left, 782)
let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz").map(String.init)
grid(first, letters, 680, 13, 104, 79, cream, lineOnInk)
draw(first, "NUMERALS", meta, muted, left, 292)
grid(first, Array("0123456789").map(String.init), 213, 10, 88, 76, cream, lineOnInk)
draw(first, "ASCII PUNCTUATION", meta, muted, left, 121)
let asciiPunctuation = visible.filter { $0.unicodeScalars.first!.value<127 && !letters.contains($0) && !"0123456789".contains($0) }
grid(first, asciiPunctuation, 63, 32, 55, 42, cream, lineOnInk)
save(first, "01 Basic Latin.png")

let nonASCII = visible.filter { $0.unicodeScalars.first!.value>127 }
let extended = nonASCII.filter { $0.unicodeScalars.first!.properties.isAlphabetic }
let signs = nonASCII.filter { !extended.contains($0) }
let second = canvas(1480, cream)
draw(second, "FONT DUBAI / BLACK", meta, deepGreen, left, 1406)
draw(second, "02 / EXTENDED LATIN", meta, deepGreen, 1170, 1406)
rule(second, 1376, lineOnCream)
draw(second, "ÀéÑøŠž", display(164), ink, left-2, 1203)
draw(second, "ACCENTED LETTERS, LIGATURES AND OTHER LATIN LETTERS", meta, deepGreen, left, 1117)
grid(second, extended, 1050, 17, 73, 49, ink, lineOnCream)
let rows = (extended.count+16)/17
let symbolY = 1050 - CGFloat(rows)*73 - 10
draw(second, "ADDITIONAL PUNCTUATION, CURRENCY AND SYMBOLS", meta, deepGreen, left, symbolY)
grid(second, signs, symbolY-69, 17, 61, 46, ink, lineOnCream)
save(second, "02 Extended Latin.png")
print("Core Text verified \(mapped.count) characters. Specimens contain \(visible.count) visible glyphs, including \(extended.count) extended letters and \(signs.count) additional symbols.")
