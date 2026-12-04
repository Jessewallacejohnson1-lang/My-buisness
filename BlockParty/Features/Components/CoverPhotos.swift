//
//  CoverPhotos.swift
//  Block Party — how a page's cover photos behave, the Place page's and the Group page's alike (BP app
//  codebase-health-3 14): the photo on screen, the ones that failed to load, the credit, the counter and the
//  spoken words. Each page draws it where its own look puts it.
//

import Foundation

/// A page's cover photos. It holds the pager's state, not the photos: a Group's can change while its page is
/// open (Edit group), so each read takes the page's photos as they are now.
struct CoverPhotos: Equatable {
    /// The photo on screen, the pager's page.
    var page: Int? = 0
    /// Photos whose bitmaps are on screen: until then a photo shimmers, and its credit waits.
    var shown: Set<URL> = []
    /// Photos that could not be loaded leave the pager, so a failure never holds a skeleton.
    private(set) var failed: Set<URL> = []

    /// The credit under the photo on screen: its line, the photo a tap reports, and whether it says itself
    /// (with two or more photos the pager says it, with the photo's number).
    struct Credit: Equatable {
        let line: String
        let photo: URL
        let spoken: Bool
    }

    /// The photos still in the pager, in the page's order.
    func photos(_ all: [PlacePicture]) -> [PlacePicture] {
        all.filter { !failed.contains($0.url) }
    }

    /// A photo that failed to load leaves, and the pager stays on a photo that is still there.
    mutating func fail(_ url: URL, of all: [PlacePicture]) {
        failed.insert(url)
        page = min(page ?? 0, max(photos(all).count - 1, 0))
    }

    /// The photo on screen's credit, once it is drawn: the site it came from, or a free photo's author and licence.
    func credit(_ photos: [PlacePicture]) -> Credit? {
        guard let photo = current(photos), PhotoPager.isShown(photo.url, in: shown),
              let line = photo.creditLine else { return nil }
        return Credit(line: line, photo: photo.url, spoken: photos.count < 2)
    }

    /// "2/3"; none with one photo.
    func counter(_ photos: [PlacePicture]) -> String? {
        EventPage.counterText(page: page ?? 0, count: photos.count)
    }

    /// What VoiceOver says of the pager: "Photo 2 of 2, by krewemn.com".
    func spoken(_ photos: [PlacePicture]) -> String {
        let credit = current(photos)?.creditLine
        return "Photo \((page ?? 0) + 1) of \(photos.count)" + (credit.map { ", by \($0)" } ?? "")
    }

    /// The photo on screen.
    func current(_ photos: [PlacePicture]) -> PlacePicture? {
        let index = page ?? 0
        return photos.indices.contains(index) ? photos[index] : nil
    }
}
