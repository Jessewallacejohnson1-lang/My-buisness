// A results PDF's text by Apple's Vision (team-pages 09: the league's results that are pictures), one line a row,
// a row's pieces joined by " | " left to right. Each page is read whole, then again in tiles (two columns, four
// bands, overlapping): a whole page loses small print (the 6A section swim meet's team scores), tiles cut some
// lines (the state cross country's places). team_seasons.standings keeps the longest run of places of either read.
//   swift pdf_ocr.swift <file.pdf>
import Foundation
import PDFKit
import Vision

func read(_ image: CGImage, _ tile: CGRect) throws -> [(CGRect, String)] {
    let req = VNRecognizeTextRequest()
    req.recognitionLevel = .accurate
    req.usesLanguageCorrection = false
    req.regionOfInterest = tile
    try VNImageRequestHandler(cgImage: image).perform([req])
    return (req.results ?? []).compactMap { o in
        guard let t = o.topCandidates(1).first?.string else { return nil }
        let b = o.boundingBox  // relative to the tile; made relative to the page
        return (CGRect(x: tile.minX + b.minX * tile.width, y: tile.minY + b.minY * tile.height,
                       width: b.width * tile.width, height: b.height * tile.height), t)
    }
}

func rows(_ obs: [(CGRect, String)]) {
    var rows: [[(CGRect, String)]] = []
    for o in obs.sorted(by: { $0.0.midY > $1.0.midY }) {
        if let last = rows.last, abs(last[0].0.midY - o.0.midY) < 0.004 { rows[rows.count - 1].append(o) }
        else { rows.append([o]) }
    }
    for r in rows { print(r.sorted { $0.0.minX < $1.0.minX }.map { $0.1 }.joined(separator: " | ")) }
}

let doc = PDFDocument(url: URL(fileURLWithPath: CommandLine.arguments[1]))!
var images: [CGImage] = []
for i in 0..<doc.pageCount {
    let page = doc.page(at: i)!
    let box = page.bounds(for: .mediaBox)
    let scale: CGFloat = 3
    let ctx = CGContext(data: nil, width: Int(box.width * scale), height: Int(box.height * scale), bitsPerComponent: 8,
                        bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(CGColor(gray: 1, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height))
    ctx.scaleBy(x: scale, y: scale)
    page.draw(with: .mediaBox, to: ctx)
    images.append(ctx.makeImage()!)
}
for image in images { rows(try read(image, CGRect(x: 0, y: 0, width: 1, height: 1))) }
print("---- tiles")
for image in images {
    var obs: [(CGRect, String)] = []
    for col in 0..<2 {
        for band in 0..<4 {
            let x0 = max(0, CGFloat(col) * 0.5 - 0.05), x1 = min(1, CGFloat(col + 1) * 0.5 + 0.05)
            let y0 = max(0, CGFloat(band) * 0.25 - 0.03), y1 = min(1, CGFloat(band + 1) * 0.25 + 0.03)
            for o in try read(image, CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
            where !obs.contains(where: { $0.1 == o.1 && abs($0.0.midY - o.0.midY) < 0.004 }) {
                obs.append(o)  // a line read twice where tiles overlap is kept once
            }
        }
    }
    rows(obs)
}
