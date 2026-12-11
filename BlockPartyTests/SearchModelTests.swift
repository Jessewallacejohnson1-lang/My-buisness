//
//  SearchModelTests.swift
//  BlockPartyTests — the Search tab's data: the bundled logos, how the Town's places
//  split into rows and in what order, the photos Block Party saved of them and what a
//  business's page shows, the Town's groups and what a Group page says, typed search, the
//  recents, and the backdrop's colour maths.
//

import XCTest
@testable import BlockParty

@MainActor
final class SearchModelTests: XCTestCase {
    private var defaults: UserDefaults!
    /// Nothing these tests do reads; a read would reach this fake, never the network.
    private var supabase: Supabase { Supabase(auth: FakeTokenProvider(), send: FakeServer().send) }

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "SearchModelTests")
        defaults.removePersistentDomain(forName: "SearchModelTests")
    }

    private func poi(_ placeId: String, _ name: String, _ family: PlaceFamily, _ type: String,
                     logo: SearchLogo.Row? = nil, entry: String? = nil, types: [String]? = nil) -> POI {
        POI(id: UUID().uuidString, placeId: placeId, name: name, lat: 45.56, lon: -94.32, family: family,
            primaryType: type, types: types ?? [type], address: nil, logoUrl: nil, searchLogo: logo, entryId: entry)
    }

    private func picture(_ name: String, site: String = "https://www.krewemn.com/", credit: String? = nil) -> PlacePicture {
        PlacePicture(url: URL(string: "https://x.supabase.co/places/\(name).webp")!, kind: .photo, credit: credit,
                     site: URL(string: site))
    }

    private func logo(wall: Bool? = nil) -> SearchLogo.Row {
        SearchLogo.Row(url: URL(string: "https://example.com/logo-0.webp")!, hue: 354, chroma: true, wall: wall)
    }

    /// A places row as Supabase sends it carries its Search logo: the file, the backdrop's
    /// hue, 3D, its place in the row, and whether it stays off the wall.
    func testPlacesRowCarriesItsLogo() throws {
        let json = """
        [{"id": "a", "place_id": "stjoe-bruno-press", "name": "Bruno Press", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": null, "types": [], "address": null, "logo_url": null,
          "search_logo": {"url": "https://x.supabase.co/storage/v1/object/public/places/st-joseph/stjoe-bruno-press/logo-1a2b3c4d.webp",
                          "hue": 354, "chroma": true, "d3": true, "rank": 2}},
         {"id": "b", "place_id": "ChIJ-pharmacy", "name": "Coborn's Pharmacy", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": null, "types": [], "address": null, "logo_url": null,
          "search_logo": {"url": "https://x.supabase.co/a.webp", "hue": 80, "chroma": true, "wall": false}},
         {"id": "c", "place_id": "stjoe-plain", "name": "Plain Shop", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": null, "types": [], "address": null, "logo_url": null,
          "search_logo": null}]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let items = SearchModel.places(from: try decoder.decode([POI].self, from: Data(json.utf8)))
        let bruno = try XCTUnwrap(items[0].logo)
        XCTAssertEqual(bruno.url.lastPathComponent, "logo-1a2b3c4d.webp")
        XCTAssertTrue(bruno.is3D && bruno.chroma && bruno.onWall)
        XCTAssertEqual(bruno.rank, 2)
        XCTAssertEqual(items[0].rank, 2)
        XCTAssertEqual(items[1].logo?.onWall, false)
        XCTAssertEqual(items[1].logo?.is3D, false)
        XCTAssertNil(items[2].logo)
    }

    /// Only a school's and a team's logo keep the tilt glow; every other logo shows flat (BP app logos-flat,
    /// Jesse 2026-12-10): a places row asks for it with `lit`, a team's crest always has it.
    func testOnlySchoolsAndTeamsGlow() throws {
        let decoder = JSONDecoder()
        let business = try decoder.decode(SearchLogo.Row.self, from: Data(#"{"url": "https://x.co/a.webp", "hue": 4, "chroma": true}"#.utf8))
        let school = try decoder.decode(SearchLogo.Row.self, from: Data(#"{"url": "https://x.co/b.webp", "hue": 4, "chroma": true, "lit": true}"#.utf8))
        XCTAssertFalse(SearchLogo(placeId: "biz", row: business).lit, "a business's logo is flat")
        XCTAssertTrue(SearchLogo(placeId: "school", row: school).lit, "a school's logo keeps the glow")
        let team = LocalSchool(id: "apollo", uuid: "a1", name: "Apollo", schoolName: nil, logoUrl: "https://x.co/c.webp")
        XCTAssertEqual(team.crest?.lit, true, "a team's crest keeps the glow")
    }

    /// Businesses show on the row with their logo, or their letter disc while they have none (place-pages
    /// 01); one whose logo is already on the wall stays off; food splits into coffee and the rest; names
    /// lose what only repeats the kind of place.
    func testPlacesSplitIntoRows() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([
            poi("stjoe-bruno-press", "Bruno Press", .business, "print_shop", logo: logo()),
            poi("stjoe-no-logo", "Plain Shop", .business, "store"),
            poi("ChIJ-bSQp6VZtFIRsrFXg1RYwFs", "Coborn's Pharmacy", .business, "pharmacy", logo: logo(wall: false)),
            poi("stjoe-blend", "The Local Blend", .food, "coffee_shop"),
            poi("stjoe-flour", "Flour & Flower", .food, "bakery"),
            poi("stjoe-krewe", "Krewe Restaurant", .food, "cajun_restaurant"),
            poi("stjoe-centennial", "Centennial Park", .business, "park", entry: "centennial-park"),
        ])
        XCTAssertEqual(model.row(.business).map(\.name), ["Bruno Press", "Plain Shop"],
                       "its logo is on the wall already; a city park's row isn't listed beside the park itself")
        XCTAssertEqual(model.row(.business).last?.initial, "P", "a place with no logo shows its first letter")
        XCTAssertEqual(Set(model.row(.coffee).map(\.name)), ["The Local Blend", "Flour & Flower"])
        XCTAssertEqual(model.row(.restaurant).map(\.name), ["Krewe"])
        XCTAssertEqual(model.row(.restaurant).first?.sub, "Cajun")
        XCTAssertEqual(SearchModel.label("print_shop"), "Print shop")
        XCTAssertTrue(model.chips.contains(.businesses))
    }

    /// A cidery reads as one and stays with the town's drink places: onboarding's Bars pick and a
    /// search for "brewery" (BP app backlog 23).
    func testCidery() {
        let item = SearchModel.places(from: [poi("stjoe-milk-honey-ciders", "Milk & Honey Ciders", .food, "cidery")])[0]
        XCTAssertEqual(item.sub, "Cidery")
        XCTAssertEqual(item.kind, .restaurant)
        XCTAssertTrue(item.keywords.contains("brewery"))
        XCTAssertEqual(FollowSuggestions.interests(ofKind: "cidery"), ["bars"])
    }

    /// A place's row says the word it uses for itself (`places.category`, search-helpful 09); with none, Google's
    /// type in a neighbour's words, and nothing for a catch-all. The type's word still finds a place with its own.
    func testAPlacesOwnWord() throws {
        let json = """
        [{"id": "a", "place_id": "stjoe-mission", "name": "Mission Nutrition", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": "personal_or_beauty_service", "types": [], "address": null,
          "logo_url": null, "category": "Nutrition club"},
         {"id": "b", "place_id": "stjoe-impressions", "name": "Impressions Hair Studio", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": "personal_or_beauty_service", "types": [], "address": null,
          "logo_url": null, "category": null},
         {"id": "c", "place_id": "stjoe-woodcrest", "name": "Woodcrest of Country Manor", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": "point_of_interest", "types": [], "address": null, "logo_url": null}]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let items = SearchModel.places(from: try decoder.decode([POI].self, from: Data(json.utf8)))
        XCTAssertEqual(items.map(\.sub), ["Nutrition club", "Beauty & wellness", nil])
        XCTAssertTrue(items[0].alsoFinds.contains("Beauty & wellness"), "today's word still finds it")
    }

    /// Restaurants and coffee shops open their page as a business does, with a logo or, until one is
    /// made, their letter disc (Jesse, 2026-11-08).
    func testWhatOpens() {
        let items = SearchModel.places(from: [
            poi("ChIJmTKJ0M9ZtFIRm7FAmBzwApc", "The Local Blend", .food, "coffee_shop", logo: logo()),
            poi("stjoe-krewe", "Krewe Restaurant", .food, "cajun_restaurant"),
        ])
        XCTAssertEqual(items.first { $0.name == "The Local Blend" }?.opens, true)
        XCTAssertEqual(items.first { $0.name == "Krewe" }?.opens, true, "no logo: its letter disc flies")
        XCTAssertEqual(items.first { $0.name == "Krewe" }?.initial, "K")
    }

    /// A name's disc shows its first letter or digit (BP app backlog 20: "N" for 2nd Avenue Cuts).
    func testANameThatStartsWithANumberShowsTheNumber() {
        XCTAssertEqual("2nd Avenue Cuts".initial, "2")
        XCTAssertEqual("(the) bad habit".initial, "T")
        XCTAssertEqual("".initial, "")
        XCTAssertEqual("🎉".initial, "🎉", "no letter or digit: its first character")
    }

    /// A food card shows the cover Block Party saved of its place, found by its registry entry;
    /// a business keeps its logo on the row and its photos for its page; a place with none, or
    /// not in the registry, has no photo, so its card shows its logo (no Google lookup).
    func testSavedPhotosReachCardsAndPages() {
        let photos = ["krewe": [picture("food-1"), picture("food-2")], "bruno-press": [picture("press")]]
        let items = SearchModel.places(from: [
            poi("stjoe-krewe", "Krewe Restaurant", .food, "cajun_restaurant", entry: "krewe"),
            poi("stjoe-bruno-press", "Bruno Press", .business, "print_shop", logo: logo(), entry: "bruno-press"),
            poi("stjoe-gary", "Gary's Pizza", .food, "pizza_restaurant", logo: logo(), entry: "garys-pizza"),
            poi("stjoe-smash", "Joetown Smashburger", .food, "restaurant", logo: logo()),
        ], photos: photos)
        func named(_ name: String) -> SearchItem? { items.first { $0.name == name } }
        XCTAssertEqual(named("Krewe")?.photo, .saved(picture("food-1")), "the cover")
        XCTAssertEqual(named("Krewe")?.photos.count, 2)
        XCTAssertEqual(named("Krewe")?.photo?.credited, true)
        XCTAssertNil(named("Bruno Press")?.photo, "the row shows its logo")
        XCTAssertEqual(named("Bruno Press")?.photos, [picture("press")])
        XCTAssertNil(named("Gary's Pizza")?.photo)
        XCTAssertNil(named("Joetown Smashburger")?.photo, "not in the registry yet")
    }

    /// A park's saved photo comes first, then its bundled one; with neither it has no photo
    /// (Jesse, 2026-10-17: the tree mark until one is saved). Nothing asks Google.
    func testParksTakeSavedThenBundledPhotos() {
        let parks = SearchModel.parks(photos: ["centennial-park": [picture("centennial")]])
        func photo(_ title: String) -> SearchItem.Photo? { parks.first { $0.name == title }?.photo }
        XCTAssertEqual(photo("Centennial Park"), .saved(picture("centennial")))
        XCTAssertEqual(photo("Memorial Park"), .bundled("memorial-park"))
        XCTAssertTrue(parks.contains { $0.name == "Northland Park" })
        XCTAssertNil(photo("Northland Park"))
    }

    /// A places row carries what its page shows: its entry, its own words and its links.
    func testPlacesRowCarriesItsPage() throws {
        let json = """
        [{"id": "a", "place_id": "ChIJ-krewe", "name": "Krewe Restaurant", "lat": 45.5, "lon": -94.3,
          "family": "food", "primary_type": "cajun_restaurant", "types": [], "address": "24 College Ave N Ste 104, St Joseph, MN 56374, USA",
          "logo_url": null, "search_logo": null, "entry_id": "krewe", "about": "  Southern cooking.  ",
          "links": [{"kind": "website", "url": "https://krewemn.com/"}, {"kind": "rss", "url": "https://krewemn.com/feed"}]},
         {"id": "b", "place_id": "stjoe-plain", "name": "Plain Shop", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": null, "types": [], "address": null, "logo_url": null,
          "search_logo": null}]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let items = SearchModel.places(from: try decoder.decode([POI].self, from: Data(json.utf8)))
        XCTAssertEqual(items[0].street, "24 College Ave N Ste 104")
        XCTAssertEqual(items[0].about, "Southern cooking.")
        XCTAssertEqual(items[0].links.count, 2, "kept as sent; the page picks what it can draw")
        XCTAssertNil(items[1].street)
        XCTAssertNil(items[1].about)
        XCTAssertTrue(items[1].links.isEmpty, "a row from before the page had links")
        XCTAssertNil(SearchModel.street("  , St. Joseph"))
    }

    /// The saved photos read: grouped by entry, cover first as sent, credited to their site or
    /// their author; a row that doesn't decode is only that photo gone.
    func testPlacePhotosRead() throws {
        let json = """
        [{"entry_id": "krewe", "url": "https://x/food-1.webp", "kind": "photo", "credit": null, "site": "https://www.krewemn.com/"},
         {"entry_id": "krewe", "url": "https://x/food-2.webp", "kind": "photo", "credit": null, "site": "https://www.krewemn.com/"},
         {"entry_id": "sju", "url": "https://x/abbey.webp", "kind": "photo", "credit": "Tomruen · CC BY-SA 4.0", "site": null},
         {"entry_id": "bad", "url": 7, "kind": "photo"},
         {"url": "https://x/orphan.webp", "kind": "photo"}]
        """
        let photos = try CommunityAPI.placePhotos(from: Data(json.utf8))
        XCTAssertEqual(Set(photos.keys), ["krewe", "sju"])
        XCTAssertEqual(photos["krewe"]?.map(\.url.lastPathComponent), ["food-1.webp", "food-2.webp"])
        XCTAssertEqual(photos["krewe"]?.first?.creditLine, "krewemn")
        XCTAssertEqual(photos["sju"]?.first?.creditLine, "Tomruen · CC BY-SA 4.0")
    }

    /// Places read without their photos show, and say so, so the next try reads the photos.
    func testPlacesWithoutTheirPhotos() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-krewe", "Krewe Restaurant", .food, "cajun_restaurant", entry: "krewe")], photos: nil)
        XCTAssertTrue(model.placesLoaded)
        XCTAssertFalse(model.photosLoaded)
        XCTAssertNil(model.row(.restaurant).first?.photo)
        model.show([poi("stjoe-krewe", "Krewe Restaurant", .food, "cajun_restaurant", entry: "krewe")],
                   photos: ["krewe": [picture("food-1")]])
        XCTAssertTrue(model.photosLoaded)
        XCTAssertEqual(model.row(.restaurant).first?.photo, .saved(picture("food-1")))
    }

    /// A business's page draws its website by name, then Facebook, then Instagram, one of each,
    /// and nothing it can't open.
    func testBusinessPageLinkRows() {
        let rows = BusinessPage.rows([
            PlaceLink(kind: "instagram", url: "https://www.instagram.com/krewe/"),
            PlaceLink(kind: "facebook", url: "https://www.facebook.com/krewerestaurant/"),
            PlaceLink(kind: "website", url: "https://www.krewemn.com/"),
            PlaceLink(kind: "website", url: "https://other.example/"),
            PlaceLink(kind: "rss", url: "https://krewemn.com/feed"),
        ])
        XCTAssertEqual(rows.map(\.text), ["krewemn.com", "Facebook", "Instagram"])
        XCTAssertEqual(rows.map(\.glyph), ["globe", "f.circle", "camera"])
        // Each tap counts for the Place's Insights as its own kind (business-accounts 10).
        XCTAssertEqual(rows.map(\.kind), [.website, .facebook, .instagram])
        XCTAssertEqual(rows.first?.url.absoluteString, "https://www.krewemn.com/")
        XCTAssertTrue(BusinessPage.rows([PlaceLink(kind: "website", url: "mailto:a@b.c"),
                                         PlaceLink(kind: "facebook", url: "not a url")]).isEmpty)
    }

    /// A badly written link costs only itself (data-audit 08): the places still read, Search's and the map's.
    func testABadLinkNeverCostsThePlaces() throws {
        let json = """
        [{"id": "a", "place_id": "stjoe-krewe", "name": "Krewe", "lat": 45.5, "lon": -94.3, "family": "food",
          "primary_type": null, "types": [], "address": null, "logo_url": null,
          "links": [{"kind": "website"}, {"url": "https://www.facebook.com/krewe/"}, null, "https://x.example",
                    {"kind": "instagram", "url": "https://www.instagram.com/krewe/"},
                    {"kind": "website", "url": "https://www.krewemn.com/"}]},
         {"id": "b", "place_id": "stjoe-plain", "name": "Plain Shop", "lat": 45.5, "lon": -94.3, "family": "business",
          "primary_type": null, "types": [], "address": null, "logo_url": null, "links": []}]
        """
        let places = try Supabase.decode(Data(json.utf8), as: [POI].self)
        XCTAssertEqual(places.map(\.name), ["Krewe", "Plain Shop"])
        XCTAssertEqual(BusinessPage.rows(places[0].links ?? []).map(\.text), ["krewemn.com", "Instagram"],
                       "a website with no address never hides the one after it")
    }

    /// The logo rests at the left with its middle on the cover's foot, a person's picture's spot (profile-left 03):
    /// Luma's cover, 228 pt down a 402 pt phone, with a straight edge; its 80 pt disc 20 pt from the side, the logo
    /// 70 pt square inside it.
    func testTheLogoRestsAtTheLeftOnTheCoversFoot() {
        let logo = BusinessPage.logo(width: 402, top: 62, cover: true)
        XCTAssertEqual(logo.width, 70)
        XCTAssertEqual(logo.midX, 60, accuracy: 0.01)
        XCTAssertEqual(logo.midY, 228, accuracy: 0.2)
        XCTAssertEqual(BusinessPage.edge(width: 402, top: 62, cover: true), 228, accuracy: 0.2)
    }

    /// With no cover the logo starts at the top, as a person's picture: its disc's top 56 pt under the safe
    /// area, its middle 158 pt down (the mock's).
    func testWithNoCoverTheLogoSitsAtTheTop() {
        let logo = BusinessPage.logo(width: 402, top: 62, cover: false)
        XCTAssertEqual(logo.midX, 60, accuracy: 0.01)
        XCTAssertEqual(logo.midY, 158, accuracy: 0.01)
        XCTAssertEqual(BusinessPage.edge(width: 402, top: 62, cover: false), 158)
    }

    /// On its disc a logo's ink, its file's empty border left out, is the mock's 66 pt across; a square's
    /// corners stay inside the disc, so it sits smaller.
    func testTheLogoOnItsDiscIsTheMocksSize() {
        func shown(_ draw: (CGContext, CGRect) -> Void, _ name: String) -> CGFloat {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let file = UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200), format: format).image { ctx in
                UIColor.black.setFill()
                draw(ctx.cgContext, CGRect(x: 40, y: 40, width: 120, height: 120))
            }
            let grow = BusinessPage.logoGrow(file, url: URL(string: "https://example.com/\(name).png")!)
            return BusinessPage.logoSide * grow * 120 / 200
        }
        XCTAssertEqual(shown({ $0.fillEllipse(in: $1) }, "badge"), 66, accuracy: 3)
        XCTAssertEqual(shown({ $0.fill($1) }, "square"), 50, accuracy: 3, "70 pt circle: a square's corners on it")
    }

    /// The Group, Town and school pages keep their own cover (profile-left 03 gives a Place's its own shape).
    func testAGroupsCoverIsUnchanged() {
        XCTAssertEqual(402 / GroupPage.Metric.heroAspect, 245.1, accuracy: 0.1)
    }

    /// The photo a card shows is the one that grows: a saved photo's, else none (an Event's or a park's
    /// opens its own page).
    func testTheCoverIsTheCardsSavedPhoto() {
        let cover = picture("krewe-0")
        XCTAssertEqual(SearchItem(id: "p:k", kind: .restaurant, name: "Krewe", photo: .saved(cover)).cover, cover.url)
        XCTAssertNil(SearchItem(id: "k:t", kind: .park, name: "Trail", photo: .bundled("trail")).cover)
    }

    /// The mockup's order first (the 3D logos lead), then by name.
    func testRowsKeepTheMockupsOrder() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([
            poi("stjoe-aaa", "Aardvark", .business, "store"),
            poi("stjoe-white-peony-boutique", "White Peony Boutique", .business, "clothing_store",
                logo: SearchLogo.Row(url: URL(string: "https://example.com/w.webp")!, hue: 0, chroma: false, rank: 1)),
            poi("stjoe-bruno-press", "Bruno Press", .business, "print_shop",
                logo: SearchLogo.Row(url: URL(string: "https://example.com/b.webp")!, hue: 354, chroma: true, rank: 0)),
        ])
        // Aardvark has no logo: its letter disc comes after the logos (place-pages 01).
        XCTAssertEqual(model.row(.business).map(\.name), ["Bruno Press", "White Peony Boutique", "Aardvark"])
        XCTAssertEqual(model.row(.park).first?.group, "Parks")
        XCTAssertEqual(model.row(.park).last?.group, "Trails")
    }

    // MARK: Groups (BP app rsvp-and-groups 05)

    /// A `get_groups` row as Supabase sends it: a bad photo or meeting is left out, never the group.
    func testGroupsRowDecodes() throws {
        let json = """
        [{"id": "g1", "name": "St. Joseph Lions Club", "kind": "Service club", "schedule": "1st and 3rd Tuesdays at 6 PM",
          "location": "Lions Building, Millstream Park", "about": "Supper at 6.", "page_url": "https://e-clubhouse.org/sites/stjosephmn/",
          "photos": [{"url": "https://x/lions-1.webp", "kind": "photo", "credit": null, "site": "https://e-clubhouse.org/"},
                     {"kind": "photo"}],
          "logo": null,
          "meetings": [{"what": "Meeting", "day": "2026-10-20", "time": "18:00", "where": null}, {"day": "2026-11-03"}],
          "member_count": 2, "joined": true},
         {"id": "g2", "name": "Sons of the American Legion", "kind": null, "schedule": null, "location": null, "about": null,
          "page_url": null, "photos": [], "logo": {"url": "https://x/sal.webp", "kind": "logo", "hue": null},
          "meetings": [], "member_count": 0, "joined": false}]
        """
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let groups = try decoder.decode([TownGroup].self, from: Data(json.utf8))
        XCTAssertEqual(groups[0].photos.map(\.url.lastPathComponent), ["lions-1.webp"], "the photo with no address is dropped")
        XCTAssertEqual(groups[0].photos.first?.creditLine, "e-clubhouse")
        XCTAssertEqual(groups[0].meetings, [TownGroup.Meeting(what: "Meeting", day: "2026-10-20", time: "18:00")])
        XCTAssertEqual(groups[0].pageUrl, "https://e-clubhouse.org/sites/stjosephmn/")
        XCTAssertEqual([groups[0].memberCount, groups[1].memberCount], [2, 0])
        XCTAssertTrue(groups[0].joined)
        XCTAssertEqual(groups[1].logo?.kind, .logo)
        XCTAssertNil(groups[1].kind)
    }

    /// Search's Groups row, in the server's order: the cover photo, else the logo on its backdrop
    /// (a grey one on the studio hue), else what kind of thing it is; and no made-up samples.
    func testGroupsReachTheShelf() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        XCTAssertTrue(model.isLoading(.club), "a skeleton row until they're read")
        XCTAssertTrue(model.row(.club).isEmpty, "the made-up Book Group, Morning Pages and Potluck are gone")
        model.show([
            TownGroup(id: "b", name: "Book Discussion Group", kind: "Book club", photos: [picture("church")]),
            TownGroup(id: "s", name: "Sons of the American Legion",
                      logo: PlacePicture(url: URL(string: "https://x/sal.webp")!, kind: .logo)),
            TownGroup(id: "w", name: "St. Joseph Women of Today", kind: "Service club"),
        ])
        XCTAssertFalse(model.isLoading(.club))
        let row = model.row(.club)
        XCTAssertEqual(row.map(\.name), ["Book Discussion Group", "Sons of the American Legion", "St. Joseph Women of Today"])
        XCTAssertEqual(row[0].photo, .saved(picture("church")))
        XCTAssertNil(row[0].logo)
        XCTAssertEqual(row[1].logo?.chroma, false)
        XCTAssertNil(row[1].photo)
        XCTAssertEqual(row[2].glyph, "person.2")
        XCTAssertEqual(row.map(\.id), ["g:b", "g:s", "g:w"])
        XCTAssertEqual(row[0].townGroup?.id, "b", "it opens its Group page")
        XCTAssertFalse(row[0].opens, "not the business page")
        XCTAssertEqual(model.results(for: "book", in: .all).first?.items.first?.name, "Book Discussion Group",
                       "typing still finds a Group under All (five-tabs 04)")
    }

    /// What a Group page says: never "0 members", the town after the kind, when and where in one line.
    func testGroupPageWords() {
        XCTAssertNil(GroupPage.membersText(0))
        XCTAssertEqual(GroupPage.membersText(1), "1 member")
        XCTAssertEqual(GroupPage.membersText(12), "12 members")
        var group = TownGroup(id: "b", name: "Book Discussion Group", kind: "Book club")
        XCTAssertEqual(GroupPage.kindLine(group), "Book club · St. Joseph")
        XCTAssertNil(GroupPage.whenLine(group))
        group.schedule = "1st Tuesdays at 9:30 AM"
        group.location = "Fireside Room, Resurrection Lutheran"
        XCTAssertEqual(GroupPage.whenLine(group), "1st Tuesdays at 9:30 AM · Fireside Room, Resurrection Lutheran")
        group.kind = nil
        XCTAssertEqual(GroupPage.kindLine(group), "St. Joseph")
    }

    /// A Coming up row: its date tile, then the day, the time when the group says one, and a place
    /// only when it isn't the group's usual one.
    func testGroupMeetingWords() {
        XCTAssertEqual(GroupPage.meetingLine(.init(what: "Meeting", day: "2026-10-20", time: "18:00")), "Tue, Oct 20 · 6 PM")
        XCTAssertEqual(GroupPage.meetingLine(.init(what: "Book discussion", day: "2026-11-03", time: "09:30")), "Tue, Nov 3 · 9:30 AM")
        XCTAssertEqual(GroupPage.meetingLine(.init(what: "Meeting", day: "2026-11-09")), "Mon, Nov 9", "the Knights give no time")
        XCTAssertEqual(GroupPage.meetingLine(.init(what: "Parish breakfast", day: "2026-11-01", time: "08:30", place: "Heritage Hall")),
                       "Sun, Nov 1 · 8:30 AM · Heritage Hall")
        XCTAssertEqual(GroupPage.meetingLine(.init(what: "Bingo", day: "2026-10-26", time: "12:00")), "Mon, Oct 26 · Noon")
        XCTAssertEqual(GroupPage.tile("2026-10-20").month, "OCT")
        XCTAssertEqual(GroupPage.tile("2026-10-20").day, "20")
    }

    /// Typing finds by name and by kind of place; the Businesses pill takes food too.
    func testTypedSearch() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([
            poi("stjoe-her-hair-studio", "Her Hair Studio", .business, "hair_salon"),
            poi("stjoe-gary", "Gary's Pizza", .food, "pizza_restaurant"),
        ])
        XCTAssertEqual(model.results(for: "hair", in: .all).first?.items.first?.name, "Her Hair Studio")
        XCTAssertEqual(model.results(for: "pizza", in: .businesses).map(\.kind), [.restaurant])
        XCTAssertTrue(model.results(for: "pizza", in: .events).isEmpty)
        XCTAssertTrue(model.results(for: "   ", in: .all).isEmpty)
    }

    // MARK: Best match first (BP app search-helpful 02)

    /// A row found only with a typo shows only when nothing matched without one: "bank" finds the bank, not Band.
    func testTyposOnlyWhenNothingElseMatched() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-bank", "Bank of Saint Joseph", .business, "bank", logo: logo())])
        model.show(schools: [school("apollo", "Apollo", "Apollo High School")],
                   activities: [SchoolActivity(id: "a2", teamId: "apollo", name: "Band")])
        let bank = model.results(for: "bank", in: .all)
        XCTAssertEqual(bank.flatMap(\.items).map(\.name), ["Bank of Saint Joseph"])
        XCTAssertEqual(model.results(for: "bamd", in: .all).flatMap(\.items).map(\.name), ["Band"],
                       "nothing matched without a typo, so the typo shows")
        XCTAssertEqual(model.results(for: "bank", in: .sports).flatMap(\.items).map(\.name), ["Band"],
                       "a pill weighs only its own kinds")
    }

    /// Sections come in the order of their best match, not Schools first; the old order breaks ties.
    func testSectionsInOrderOfTheirBestMatch() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-eagles-nest", "Eagles Nest", .business, "store", logo: logo())])
        model.show(schools: [school("apollo", "Apollo", "Apollo High School", nickname: "Eagles")], activities: [])
        XCTAssertEqual(model.results(for: "eagles nest", in: .all).map(\.kind), [.business])
        XCTAssertEqual(model.results(for: "eagles", in: .all).map(\.kind), [.school, .business], "its other name, typed whole")
        XCTAssertEqual(model.results(for: "eagles n", in: .all).map(\.kind), [.business])
    }

    /// A school's activities count for less than a Place or Event named the same, and show 3 at most when
    /// something else matched too; alone, or on Sports, every one shows.
    func testActivitiesCountForLess() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(schools: [school("apollo", "Apollo", "Apollo High School"),
                             school("kennedy", "Kennedy", "Kennedy Community School")],
                   activities: ["Football", "Football (JV)", "Football 9", "Football 7-8"].enumerated().map {
                       SchoolActivity(id: "a\($0.offset)", teamId: "apollo", name: $0.element)
                   } + [SchoolActivity(id: "k1", teamId: "kennedy", name: "Football 7-8")])
        XCTAssertEqual(model.results(for: "football", in: .all).first?.items.count, 5, "football alone keeps every team")
        _ = model.results(for: "f", in: .all)   // new words: the order is worked out again
        model.show(events: [card("Football Watch Party", time: "7 PM")], now: at(3, 10))
        let all = model.results(for: "football", in: .all)
        XCTAssertEqual(all.map(\.kind), [.event, .school], "the Event's name starts with the words; an activity counts for less")
        XCTAssertEqual(all.last?.items.map(\.name), ["Football", "Football 9", "Football 7-8"], "3 at most, the tighter names first")
        XCTAssertEqual(model.results(for: "football", in: .sports).first?.items.count, 5, "Sports keeps every one")
    }

    /// An Event's host and place, and a Group's place, still find it, but below anything named.
    func testHostAndPlaceFindBelowAName() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        var trivia = card("Trivia Night", time: "7 PM")
        trivia.hostName = "Bad Habit Brewing"
        trivia.location = "Bad Habit taproom"
        model.show(events: [trivia], now: at(3, 10))
        model.show([poi("stjoe-bad-habit", "Bad Habit Brewing", .food, "brewery")])
        var knitting = TownGroup(id: "k", name: "Knitting Circle")
        knitting.location = "Bad Habit taproom"
        model.show([knitting])
        let hits = model.results(for: "bad habit", in: .all)
        XCTAssertEqual(hits.first?.items.map(\.name), ["Bad Habit Brewing"], "the place named first")
        XCTAssertEqual(Set(hits.dropFirst().flatMap(\.items).map(\.name)), ["Trivia Night", "Knitting Circle"])
    }

    // MARK: Words for needs (BP app search-helpful 04)

    /// Plain words find a place by its kind: strongly by its main Google kind, weakly by its other kinds and the
    /// need words its name says.
    func testWordsForNeeds() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("fuel", "Quick Stop", .business, "fuel"),
                    poi("plumb", "Piper's Plumbing", .business, "home_service"),
                    poi("plumber", "Ace Pipes", .business, "plumber"),
                    poi("cafe", "Corner Cafe", .food, "cafe"),
                    poi("coffee", "Caribou Coffee", .food, "coffee_shop"),
                    poi("kids", "Kidstop", .food, "coffee_shop"),
                    poi("flowers", "Flower Bar & Tea", .business, "flowers_and_gifts_store"),
                    poi("tap", "The Tap House", .food, "restaurant", types: ["restaurant", "bar"])])
        let names = { (words: String) in model.matches(for: words, in: .all).map(\.name) }
        XCTAssertEqual(names("gas"), ["Quick Stop"])
        XCTAssertEqual(names("plumber"), ["Ace Pipes", "Piper's Plumbing"], "its own kind before a name that says it")
        XCTAssertTrue(names("breakfast").contains("Corner Cafe"))
        XCTAssertEqual(names("coffee").first, "Caribou Coffee", "a name that says the kind goes first")
        XCTAssertEqual(names("beer"), ["The Tap House"], "never a flower shop called a bar")
        XCTAssertTrue(model.matches(for: "hiking", in: .all).contains { $0.group == "Trails" }, "trails answer to hiking")
    }

    // MARK: Never a dead end (BP app search-helpful 03)

    /// Typed results are one list, best first across kinds; the same score keeps the sections' order.
    func testOneListBestFirst() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([TownGroup(id: "b", name: "Bingo"), TownGroup(id: "l", name: "Bingo Lovers Society Club")])
        model.show(events: [card("Bingo Night", time: "6:30 PM")], now: at(3, 10))
        XCTAssertEqual(model.results(for: "bingo", in: .all).flatMap(\.items).map(\.name),
                       ["Bingo", "Bingo Lovers Society Club", "Bingo Night"], "sections keep their rows together")
        XCTAssertEqual(model.matches(for: "bingo", in: .all).map(\.name),
                       ["Bingo", "Bingo Night", "Bingo Lovers Society Club"], "one list: the Event's closer name comes second")
    }

    /// Rows that load after the words were typed join the one list at its end.
    func testLateRowsJoinTheEnd() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([TownGroup(id: "l", name: "Bingo Lovers Society Club")])
        XCTAssertEqual(model.matches(for: "bingo", in: .all).map(\.name), ["Bingo Lovers Society Club"])
        model.show(events: [card("Bingo", time: "6:30 PM")], now: at(3, 10))
        XCTAssertEqual(model.matches(for: "bingo", in: .all).map(\.name), ["Bingo Lovers Society Club", "Bingo"])
        XCTAssertEqual(model.matches(for: "bing", in: .all).map(\.name), ["Bingo", "Bingo Lovers Society Club"])
    }

    // MARK: Time and filler words (BP app search-helpful 06)

    /// A time word shows only the Events in its hours, soonest first and all-day ones after; with other words, those
    /// words in those hours, else on any day.
    func testTimeWordsPickTheEvents() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-gary", "Gary's Pizza", .food, "pizza_restaurant")])
        model.show(events: [card("Fair", allDay: true), card("Recital", time: "7 PM"), card("Bingo", time: "5:30 PM"),
                            card("Meet", time: "3 PM"), card("Gig: Live Music", day: "2026-11-06", time: "8 PM"),
                            card("Market", day: "2026-11-07", time: "9 AM")], now: at(3, 10))
        let names = { (words: String, chip: SearchChip) in model.matches(for: words, in: chip, now: self.at(3, 10)).map(\.name) }
        XCTAssertEqual(names("tonight", .all), ["Bingo", "Recital", "Fair"])
        XCTAssertEqual(names("today", .all), ["Meet", "Bingo", "Recital", "Fair"])
        XCTAssertEqual(names("friday night", .all), ["Gig: Live Music"])
        XCTAssertEqual(names("this weekend", .events), ["Gig: Live Music", "Market"])
        XCTAssertEqual(names("live music tonight", .all), ["Gig: Live Music"], "none tonight: the next one")
        XCTAssertEqual(names("tonight", .businesses), [], "the Businesses pill has no Events")
        XCTAssertEqual(names("pizza near me", .all), ["Gary's Pizza"])
    }

    /// "open now" shows the places open now, food first, each saying how long.
    func testOpenNow() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        var shop = poi("shop", "Ace Hardware", .business, "hardware_store")
        var deli = poi("deli", "Bo's Deli", .food, "deli")
        var bar = poi("bar", "The Middy", .food, "bar")
        shop.hours = PlaceHours(days: Array(repeating: [8 * 60 ..< 18 * 60], count: 7))
        deli.hours = PlaceHours(days: Array(repeating: [7 * 60 ..< 14 * 60], count: 7))
        bar.hours = PlaceHours(days: Array(repeating: [16 * 60 ..< 24 * 60], count: 7))
        model.show([shop, deli, bar])
        let open = model.matches(for: "open now", in: .all, now: at(3, 10))
        XCTAssertEqual(open.map(\.name), ["Bo's Deli", "Ace Hardware"])
        XCTAssertEqual(model.matches(for: "deli open now", in: .all, now: at(3, 10)).map(\.name), ["Bo's Deli"])
    }

    /// No match offers the Try words that find something on the pill, 3 at most, and this week's Events.
    func testNoMatchOffersWhatThereIs() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-gary", "Gary's Pizza", .food, "pizza_restaurant"),
                    poi("stjoe-blend", "The Local Blend", .food, "coffee_shop")])
        model.show(events: [card("Trivia Night", time: "7 PM"), card("Later", day: "2026-11-20", time: "7 PM")], now: at(3, 10))
        XCTAssertTrue(model.matches(for: "karaoke", in: .all).isEmpty)
        XCTAssertEqual(model.nearby(in: .all, now: at(3, 10)), ["Tonight", "Coffee", "Pizza"])
        XCTAssertEqual(model.nearby(in: .events, now: at(3, 10)), ["Tonight"])
        XCTAssertEqual(model.nearby(in: .events, now: at(5, 10)), [], "nothing tonight, no Tonight")
        XCTAssertEqual(model.trying(now: at(3, 10)), ["Tonight", "Coffee", "Pizza", "Live music", "Kids"], "no Events this weekend")
        XCTAssertEqual(model.trying(now: at(3, 22)), ["Coffee", "Pizza", "Live music", "Kids"], "after the night's last Event")
        XCTAssertEqual(model.thisWeek.map(\.name), ["Trivia Night"])
    }

    /// The section order stays put while the words don't change: a section that loads late joins at the end.
    func testSectionOrderStaysPutWhileTheWordsDo() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(schools: [school("apollo", "Apollo", "Apollo High School")],
                   activities: [SchoolActivity(id: "a1", teamId: "apollo", name: "Bingo Club")])
        XCTAssertEqual(model.results(for: "bingo", in: .all).map(\.kind), [.school])
        model.show(events: [card("Bingo", time: "6:30 PM")], now: at(3, 10))
        XCTAssertEqual(model.results(for: "bingo", in: .all).map(\.kind), [.school, .event], "no jump under the finger")
        XCTAssertEqual(model.results(for: "bing", in: .all).map(\.kind), [.event, .school], "new words, best first")
    }

    // MARK: Schools (BP app school-search 01)

    private func school(_ id: String, _ short: String, _ full: String? = nil, nickname: String? = nil,
                        aliases: [String]? = nil, town: String? = nil) -> LocalSchool {
        LocalSchool(id: id, uuid: "u-\(id)", name: town == nil ? short : full ?? short, schoolName: town == nil ? full : nil,
                    logoUrl: "https://x/\(id).webp", shortName: short, nickname: nickname, aliases: aliases, town: town)
    }

    /// The Schools row: the Town's own Kennedy first, then the mock's order whatever the read's, and the
    /// co-op team left out. Each crest opens its school's page, not a business page.
    func testSchoolsRowLeadsWithKennedy() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        XCTAssertTrue(model.isLoading(.school), "a skeleton row until they're read")
        model.show(schools: [school("saint-johns", "Saint John's"), school("apollo-cathedral", "Apollo-Cathedral"),
                             school("tech", "Tech"), school("apollo", "Apollo"),
                             school("kennedy", "Kennedy", "Kennedy Community School", nickname: "Colts")],
                   activities: [SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8")])
        XCTAssertFalse(model.isLoading(.school))
        let row = model.row(.school)
        XCTAssertEqual(row.map(\.name), ["Kennedy Community School", "Apollo", "Tech", "Saint John's"],
                       "no activity on the row")
        XCTAssertEqual(row[0].team?.id, "u-kennedy", "it opens Kennedy's page")
        XCTAssertEqual(row[0].team?.short, "Kennedy")
        XCTAssertEqual(row[0].team?.nickname, "Colts")
        XCTAssertEqual(row[0].logo?.url.absoluteString, "https://x/kennedy.webp", "its crest, bare as a business logo")
        XCTAssertFalse(row[0].opens, "not the business page")
    }

    /// Typing finds a school by its name, its teams' nickname or another name, and by its activities' names:
    /// the schools named first, then each activity under its school's place in the row, Kennedy's first, in the
    /// school's own order. An activity opens its school's page and its star follows that activity.
    func testTypedSchoolsAndActivities() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(schools: [school("apollo", "Apollo", "Apollo High School", nickname: "Eagles"),
                             school("kennedy", "Kennedy", "Kennedy Community School", nickname: "Colts"),
                             school("saint-johns", "Saint John's", "Saint John's University", aliases: ["SJU"])],
                   activities: [SchoolActivity(id: "a1", teamId: "apollo", name: "Volleyball (girls)"),
                                SchoolActivity(id: "a2", teamId: "apollo", name: "Band"),
                                SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8"),
                                SchoolActivity(id: "k2", teamId: "kennedy", name: "Boys Volleyball 7-8"),
                                SchoolActivity(id: "x1", teamId: "apollo-cathedral", name: "Volleyball")])
        let schools = { (words: String) in model.results(for: words, in: .all).first { $0.kind == .school }?.items ?? [] }
        XCTAssertEqual(schools("kennedy").map(\.name), ["Kennedy Community School"], "its name, not every activity it has")
        XCTAssertEqual(schools("eagles").map(\.name), ["Apollo High School"])
        XCTAssertEqual(schools("sju").map(\.name), ["Saint John's University"])
        let volleyball = schools("volleyball")
        XCTAssertEqual(volleyball.map(\.name), ["Volleyball (girls)", "Girls Volleyball 7-8", "Boys Volleyball 7-8"],
                       "the closest match first, then the row's order, Kennedy's first; a team off the row has none")
        XCTAssertEqual(volleyball.map(\.sub), ["Apollo", "Kennedy", "Kennedy"], "its school's name under it")
        XCTAssertEqual(volleyball[1].team?.id, "u-kennedy", "a tap opens the school's page")
        XCTAssertEqual(volleyball[1].activity, FollowTarget(type: .activity, id: "k1"), "its star follows the activity")
        XCTAssertEqual(schools("girls volleyball").map(\.name), ["Girls Volleyball 7-8", "Volleyball (girls)"],
                       "every word matched, the closer first")
        XCTAssertNil(schools("kennedy")[0].activity, "a school has no star: its page has Follow")
        XCTAssertEqual(schools("apollo band").map(\.name), [], "an activity is found by its own name")
        XCTAssertEqual(model.results(for: "volleyball", in: .all).map(\.kind), [.park, .school],
                       "a park's volleyball court above teams whose names only start with the word (search-helpful 02)")
        XCTAssertTrue(model.results(for: "volleyball", in: .businesses).isEmpty)
    }

    // MARK: Sports (BP app school-search 04)

    /// The Sports chip's discs: every school on the Schools row, the colleges first, then the high schools A to Z,
    /// then Kennedy (K-8) last, whatever order the read comes in; the co-op team stays out. A disc is its school
    /// with no activity, opening the school's page.
    func testSportsListsCollegesThenHighSchoolsThenKennedy() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        XCTAssertTrue(model.chips.contains(.sports), "its chip shows while the schools are read")
        model.show(schools: [school("kennedy", "Kennedy", "Kennedy Community School"), school("tech", "Tech"),
                             school("saint-johns", "Saint John's"), school("sauk-rapids-rice", "Sauk Rapids-Rice"),
                             school("apollo-cathedral", "Apollo-Cathedral"), school("rocori", "ROCORI"),
                             school("saint-benedict", "Saint Ben's", "College of Saint Benedict"),
                             school("sartell", "Sartell"), school("cathedral", "Cathedral"), school("apollo", "Apollo")],
                   activities: [SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8")])
        XCTAssertEqual(model.schoolDiscs.map { $0.team?.short }, ["Saint Ben's", "Saint John's", "Apollo", "Cathedral", "ROCORI",
                                                             "Sartell", "Sauk Rapids-Rice", "Tech", "Kennedy"])
        XCTAssertEqual(model.schoolDiscs.last?.team?.id, "u-kennedy", "a disc opens its school's page")
        XCTAssertEqual(model.schoolDiscs.last?.name, "Kennedy Community School", "its full name for VoiceOver and recents")
        XCTAssertTrue(model.schoolDiscs.allSatisfy { $0.activity == nil }, "no activity on the grid")
        XCTAssertTrue(model.chips.contains(.sports))
    }

    /// The Sports chip (school-search 10): the sports the schools play, this season's first, each with its teams from
    /// high school up A to Z by the name under the disc (Jesse, 2026-11-21), Boys before Girls; Kennedy's teams stay out.
    func testSportsListsSportsThenTheirTeams() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let november = Town.calendar.date(from: DateComponents(year: 2026, month: 11, day: 16))!
        model.show(schools: [school("kennedy", "Kennedy", "Kennedy Community School"), school("rocori", "ROCORI"),
                             school("saint-johns", "Saint John's"), school("apollo", "Apollo")],
                   activities: [SchoolActivity(id: "r1", teamId: "rocori", name: "Basketball - Girls"),
                                SchoolActivity(id: "r2", teamId: "rocori", name: "Basketball - Boys"),
                                SchoolActivity(id: "a1", teamId: "apollo", name: "Volleyball (girls)"),
                                SchoolActivity(id: "a2", teamId: "apollo", name: "Boys Alpine Ski"),
                                SchoolActivity(id: "a3", teamId: "apollo", name: "Band"),
                                SchoolActivity(id: "j1", teamId: "saint-johns", name: "Basketball"),
                                SchoolActivity(id: "j2", teamId: "saint-johns", name: "SJU Club Hockey"),
                                SchoolActivity(id: "k1", teamId: "kennedy", name: "Boys Basketball 6-8"),
                                SchoolActivity(id: "k2", teamId: "kennedy", name: "Girls Soccer 7-8")],
                   now: november)
        XCTAssertEqual(model.sports.map(\.name), ["Basketball", "Hockey", "Skiing", "Volleyball"],
                       "winter first in November; a sport with no team from high school up is left out")
        let basketball = model.sports[0]
        XCTAssertEqual(basketball.symbol, "figure.basketball")
        XCTAssertEqual(basketball.teams.map(\.school), ["ROCORI", "ROCORI", "Saint John's"], "A to Z, the college too")
        XCTAssertEqual(basketball.teams.map(\.variant), ["Boys", "Girls", ""])
        XCTAssertEqual(basketball.teams[0].item.team?.id, "u-rocori", "a team opens its school's page")
        XCTAssertEqual(basketball.teams[0].item.activity, FollowTarget(type: .activity, id: "r2"))
        XCTAssertEqual(model.sports[1].teams.map(\.variant), ["Club"])
        XCTAssertEqual(model.sports[2].teams.map(\.variant), ["Boys Alpine"])
        let may = Town.calendar.date(from: DateComponents(year: 2027, month: 5, day: 1))!
        XCTAssertEqual(LocalSports.ordered(now: may).prefix(2).map(\.name), ["Baseball", "Softball"], "spring first in May")
    }

    /// Town and junior teams (school-search 12) join their sport's page A to Z among the schools, their town where a
    /// school's Boys or Girls go, and open their own page; they stay off the Schools row and the Schools pill, and
    /// typing a team's name finds its sport's row.
    func testTownTeamsJoinTheirSport() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let may = Town.calendar.date(from: DateComponents(year: 2027, month: 5, day: 1))!
        model.show(schools: [school("sartell", "Sartell", "Sartell High School"), school("saint-johns", "Saint John's"),
                             school("st-joseph-joes", "Joes", "St. Joseph Joes", aliases: ["St Joseph Joes"], town: "St. Joseph"),
                             school("sartell-muskies", "Muskies", "Sartell Muskies", town: "Sartell")],
                   activities: [SchoolActivity(id: "s1", teamId: "sartell", name: "Baseball"),
                                SchoolActivity(id: "j1", teamId: "saint-johns", name: "Baseball"),
                                SchoolActivity(id: "t1", teamId: "st-joseph-joes", name: "Baseball"),
                                SchoolActivity(id: "t2", teamId: "sartell-muskies", name: "Baseball")],
                   now: may)
        let baseball = model.sports.first { $0.name == "Baseball" }
        XCTAssertEqual(baseball?.teams.map(\.school), ["Joes", "Muskies", "Saint John's", "Sartell"])
        XCTAssertEqual(baseball?.teams.map(\.variant), ["St. Joseph", "Sartell", "", ""], "the town under a town team")
        XCTAssertEqual(baseball?.teams.first?.town, "St. Joseph")
        XCTAssertEqual(baseball?.teams.first?.item.team?.id, "u-st-joseph-joes", "it opens the team's own page")
        XCTAssertEqual(baseball?.teams.first?.item.team?.name, "St. Joseph Joes", "the page's title")
        XCTAssertEqual(baseball?.teams.map { $0.item.team?.oneSport }, [true, true, false, false],
                       "a town team's page opens with no activities skeleton")
        let followed = Game.Team(followed: FollowRow(targetType: .team, targetId: "u-st-joseph-joes", name: "St. Joseph Joes",
                                                     kind: nil, picture: nil, pictureKind: nil))
        XCTAssertTrue(model.asSearchHasIt(followed).oneSport, "from a game card or the bell too, no skeleton (school-search 13)")
        XCTAssertEqual(model.nextTeams, Town.searchSchools + ["st-joseph-joes", "sartell-muskies"],
                       "a town team's sport shows its next game day too (school-search 13)")
        XCTAssertEqual(model.row(.school).map(\.name), ["Sartell High School", "Saint John's"], "no town team on the row")
        XCTAssertEqual(model.schoolDiscs.map { $0.team?.short }, ["Saint John's", "Sartell"], "nor on the Schools pill")
        let found = model.results(for: "joes", in: .all).first { $0.kind == .school }?.items ?? []
        XCTAssertEqual(found.map(\.name), ["Baseball"])
        XCTAssertEqual(found.first?.sub, "Joes", "its team under it")
        XCTAssertEqual(found.first?.team?.id, "u-st-joseph-joes")
    }

    /// What tells a school's teams of one sport apart, read off the names the schools write.
    func testSportTeamVariants() {
        func variant(_ name: String) -> String? {
            LocalSports.sport(of: name).map { LocalSports.variant(of: name, sport: $0) }
        }
        XCTAssertEqual(variant("Alpine Skiing - Boys"), "Boys Alpine")
        XCTAssertEqual(variant("Swimming & Diving - Girls"), "Girls")
        XCTAssertEqual(variant("Track and Field (boys)"), "Boys")
        XCTAssertEqual(variant("Cross Country (girls)"), "Girls")
        XCTAssertEqual(variant("Adapted Hockey (Adapted Floor Hockey)"), "Adapted Floor")
        XCTAssertEqual(variant("Adapted Sports: Softball"), "Adapted")
        XCTAssertEqual(variant("Softball (Fastpitch)"), "")
        XCTAssertEqual(variant("Girls Flag Football"), "Girls Flag")
        XCTAssertEqual(LocalSports.sport(of: "Nordic Ski Racing - Boys")?.name, "Skiing")
        XCTAssertNil(variant("Band"))
        XCTAssertNil(variant("Spartan Strength Training"))
        XCTAssertNil(LocalSports.sport(of: "Skills USA"), "a sport word counts whole, never a word's start")
    }

    /// Typing on the Sports chip finds what All finds of the schools, by the same match (school-search 01), and
    /// nothing else: a business named alike stays under All.
    func testSearchInsideSportsFindsSchoolsAndActivities() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-eagles-nest", "Eagles Nest", .business, "store", logo: logo())])
        model.show(schools: [school("apollo", "Apollo", "Apollo High School", nickname: "Eagles"),
                             school("kennedy", "Kennedy", "Kennedy Community School", nickname: "Colts")],
                   activities: [SchoolActivity(id: "a1", teamId: "apollo", name: "Volleyball (girls)"),
                                SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8")])
        let sports = { (words: String) in model.results(for: words, in: .sports) }
        XCTAssertEqual(sports("volleyball").map(\.kind), [.school], "one list, no headings")
        XCTAssertEqual(sports("volleyball").first?.items.map(\.name), ["Volleyball (girls)", "Girls Volleyball 7-8"])
        XCTAssertEqual(sports("volleyball").first?.items.last?.activity, FollowTarget(type: .activity, id: "k1"),
                       "its star follows the activity")
        XCTAssertEqual(sports("eagles").first?.items.map(\.name), ["Apollo High School"], "not the Eagles Nest")
        XCTAssertEqual(model.results(for: "eagles", in: .all).map(\.kind), [.school, .business])
    }

    /// A starred activity fills in the school page's star colour, unless that one is too light for Search's paper.
    func testSearchStarTakesTheSchoolsColour() {
        XCTAssertEqual(ActivityStar.onPaper([0x1B2859, 0x1C532F, 0xCDCECF]), 0x1C532F, "Kennedy's green, as the mock")
        XCTAssertEqual(ActivityStar.onPaper([0xFEE291, 0x01447E]), 0x01447E, "Cathedral's gold would vanish on paper")
        XCTAssertEqual(ActivityStar.onPaper([0x135432, 0xFDCD30, 0xA8AFB0]), 0x135432, "so would Sauk Rapids-Rice's")
        XCTAssertEqual(ActivityStar.onPaper([0x1A4EA2]), 0x1A4EA2, "Sartell has one colour")
        XCTAssertNil(ActivityStar.onPaper([]), "none read yet: ink")
    }

    /// On Sports a tap on the empty field shows only the schools and activities opened before: no business, no
    /// words typed for something else. Every other pill shows them all.
    func testSportsRecentsAreSchoolsAndActivities() {
        defaults.set([String](), forKey: SearchModel.recentsKey)
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-krewe", "Krewe", .business, "store", logo: logo())])
        model.show(schools: [school("kennedy", "Kennedy", "Kennedy Community School")],
                   activities: [SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8")])
        for id in ["p:stjoe-krewe", "q:pumpkin", "a:k1", SearchItem.schoolID("u-kennedy")] { model.remember(id) }
        XCTAssertEqual(model.recents(in: .sports).map(\.id), ["s:u-kennedy", "a:k1"])
        XCTAssertEqual(model.recents(in: .all).map(\.id), ["s:u-kennedy", "a:k1", "q:pumpkin", "p:stjoe-krewe"])
    }

    /// Another account never sees the last one's friends Going on the Event calendar (BP app codebase-health-3 23): a
    /// read the last account sent never lands, and the new account's read lands even when its rows match.
    @MainActor
    func testAnAccountChangeVoidsTheCalendarReadInFlight() async {
        final class Gate { var held = false; var open: (() -> Void)?; var empty = false }
        let gate = Gate()
        let rows = #"""
        [{"card":{"id":"e1","title":"Trivia night","event_date":"2026-10-12","start_time":"7 PM","going_count":1,
          "going":false,"created_at":"2026-10-06T16:08:20+00:00","friends_going":[{"name":"Anna","photo":null}]}}]
        """#
        let send = Supabase.Send { @MainActor request in
            // Only the year's read is held: the order's (feed-learns 24) answers at once, and finds no order in it.
            if gate.held && request.url!.lastPathComponent == "get_town_calendar" {
                await withCheckedContinuation { done in gate.open = { done.resume() } }
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data((gate.empty ? "[]" : rows).utf8), response)
        }
        let model = SearchModel(supabase: Supabase(auth: FakeTokenProvider(), send: send), defaults: defaults)
        let friends = { model.calendar?.flatMap { $0.item.friendsGoing.map(\.name) } }

        gate.held = true
        let old = Task { await model.loadCalendar() }
        while gate.open == nil { await Task.yield() }
        model.accountChanged()
        gate.open?()
        await old.value
        XCTAssertNil(model.calendar, "the last account's read never lands")

        gate.held = false
        await model.loadCalendar()
        XCTAssertEqual(friends(), ["Anna"])
        model.accountChanged()
        XCTAssertEqual(friends(), [], "the last account's friends go at once")
        await model.loadCalendar()
        XCTAssertEqual(friends(), ["Anna"], "the same rows, read as the new account, show its friends Going")

        model.accountChanged()
        gate.empty = true
        await model.loadCalendar()
        XCTAssertEqual(model.calendar?.count, 0, "a new account with no Events never keeps the last one's")
    }

    /// The schools' read pages through every activity: Supabase answers at most 1,000 rows a request, and the Town's
    /// schools list 489 already.
    func testTheSchoolsReadPagesThroughEveryActivity() async throws {
        var offsets: [String] = []
        let send = Supabase.Send { @MainActor request in
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let offset = Int(query.first { $0.name == "offset" }?.value ?? "") ?? 0
            let rows = request.url!.lastPathComponent == "team_activities"
                ? (0..<5).dropFirst(offset).prefix(2).map { #"{"id": "a\#($0)", "team_id": "kennedy", "name": "A\#($0)"}"# }
                : []
            if request.url!.lastPathComponent == "team_activities" { offsets.append("\(offset)") }
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data("[\(rows.joined(separator: ","))]".utf8), response)
        }
        let read = try await CommunityAPI(Supabase(auth: FakeTokenProvider(), send: send)).schoolsAndActivities(page: 2)
        XCTAssertEqual(read.activities.map(\.id), ["a0", "a1", "a2", "a3", "a4"])
        XCTAssertEqual(offsets, ["0", "2", "4"], "a short page is the last")
    }

    /// A typed activity says its next day after its school (school-search 06), whichever read lands first, worked
    /// out when drawn: Tonight, Tomorrow, the weekday within the week, else the date; nothing once it's past or with
    /// none coming.
    func testATypedActivitySaysItsNextDay() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(next: [ActivityNext(id: "k1", date: "2026-11-12", time: "6 PM"),
                          ActivityNext(id: "k2", date: "2026-11-20", time: nil)])
        model.show(schools: [school("kennedy", "Kennedy", "Kennedy Community School")],
                   activities: [SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8"),
                                SchoolActivity(id: "k2", teamId: "kennedy", name: "Boys Volleyball 7-8"),
                                SchoolActivity(id: "k3", teamId: "kennedy", name: "Chess Club")])
        let row = { (id: String) in model.schools.first { $0.activity?.id == id }! }
        let wednesday = at(11, 15)
        XCTAssertEqual(row("k1").line(wednesday), "Kennedy · Tomorrow")
        XCTAssertEqual(row("k1").line(at(12, 18)), "Kennedy · Tonight")
        XCTAssertEqual(row("k1").line(at(13, 9)), "Kennedy", "past")
        XCTAssertEqual(row("k2").line(wednesday), "Kennedy · Nov 20")
        XCTAssertEqual(row("k2").line(at(16, 9)), "Kennedy · Fri")
        XCTAssertEqual(row("k3").line(wednesday), "Kennedy", "none coming")
        XCTAssertEqual(model.schools.first { $0.activity == nil }?.line(wednesday), nil, "a school row has no line")
    }

    /// The days that come after the schools land on their rows too.
    func testNextDaysAfterTheSchoolsStillLand() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(schools: [school("kennedy", "Kennedy", "Kennedy Community School")],
                   activities: [SchoolActivity(id: "k1", teamId: "kennedy", name: "Girls Volleyball 7-8")])
        XCTAssertNil(model.schools.first { $0.activity != nil }?.next)
        model.show(next: [ActivityNext(id: "k1", date: "2026-11-12", time: "6 PM")])
        XCTAssertEqual(model.schools.first { $0.activity != nil }?.line(at(11, 15)), "Kennedy · Tomorrow")
    }

    /// Search asks for the next days of the teams it names, signed out too, and reads each one.
    func testTheNextDaysReadAsksForTheTeamsItNames() async throws {
        var asked: [String: Any] = [:]
        let send = Supabase.Send { @MainActor request in
            asked = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (Data(#"[{"id": "k1", "date": "2026-11-12", "time": null}]"#.utf8), response)
        }
        let read = try await CommunityAPI(Supabase(auth: FakeTokenProvider(), send: send)).activitiesNext(teams: ["kennedy", "st-cloud-norsemen"])
        XCTAssertEqual(read, [ActivityNext(id: "k1", date: "2026-11-12", time: nil)])
        XCTAssertEqual(asked["p_teams"] as? [String], ["kennedy", "st-cloud-norsemen"])
    }

    // MARK: Search at rest and its Events (five-tabs 04)

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Town.gregorian.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func card(_ id: String, day: String = "2026-11-03", time: String? = nil, allDay: Bool = false,
                      added: Date? = nil, photo: Bool = true, game: Bool = false, repeats: String? = nil,
                      cancelled: Bool = false) -> FeedCardItem {
        FeedCardItem(id: id, title: id, dateChip: "", metaLine: "",
                     image: photo ? .eventPhoto(URL(string: "https://x/\(id).webp")!) : .fallback, recurrence: repeats,
                     goingCount: 0, goingAvatars: [], likeCount: 0, isLiked: false, isJoined: false,
                     eventDate: day, startTime: time, allDay: allDay, cancelled: cancelled,
                     game: game ? Self.game : nil,
                     createdAt: added)
    }

    private static let game = try? JSONDecoder().decode(
        Game.Lenient.self, from: Data(#"{"sport":"Soccer","teams":[{"name":"CSB"},{"name":"Hamline"}]}"#.utf8)).value

    /// The pills are All, Businesses, Sports, Schools and Events: Groups and people left for Friends, Sports beside
    /// Businesses as the mock draws it (school-search 04), Schools after it (school-search 10), the Event calendar
    /// right after All (BP app five-tabs 10), and no Parks pill (BP app search-titles 01).
    func testSixPills() {
        XCTAssertEqual(SearchChip.allCases.map(\.title),
                       ["All", "Event calendar", "Businesses", "Sports", "Schools", "Events"])
    }

    /// With the Parks pill gone, a park is still found by typing its name under All (search-titles 01).
    func testParksFoundWithoutTheirPill() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        XCTAssertEqual(model.results(for: "centennial", in: .all).first { $0.kind == .park }?.items.first?.name,
                       "Centennial Park")
    }

    /// Every pill wears "BlockParty." and its word over its prompt in a glass field, Sports and Schools dark
    /// (search-titles 02, school-search 10).
    func testEveryPillTitled() {
        let heads = SearchChip.allCases.map { SearchHead.of($0) }
        XCTAssertEqual(heads.map(\.word), ["Search", "Calendar", "Businesses", "Sports", "Schools", "Events"])
        XCTAssertEqual(heads.map(\.prompt),
                       ["Search", "Events", "Businesses", "Sports and teams", "Schools and teams", "Events"])
        XCTAssertEqual(heads.map { $0.chipWordsOn == Hue.paper }, [false, false, false, true, true, false],
                       "Sports and Schools are dark")
    }

    /// Search's Events are the Town feed's: shimmering until it's read, then what's on or still to come
    /// and not called off, soonest first, under Today, This week and Later, each opening its Event page,
    /// found by typing too. No made-up Rocktoberfest.
    func testEventsComeFromTheTownFeed() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        XCTAssertTrue(model.isLoading(.event))
        model.show(events: nil)
        XCTAssertTrue(model.isLoading(.event), "nil is the feed not read yet")
        let now = at(3, 10)
        model.show(events: [card("Later", day: "2026-11-20", time: "7 PM"), card("Over", time: "8 AM"),
                            card("Off", time: "6 PM", cancelled: true), card("Week", day: "2026-11-05", time: "7 PM"),
                            card("Bingo", time: "6:30 PM")], now: now)
        XCTAssertFalse(model.isLoading(.event))
        let row = model.row(.event)
        XCTAssertEqual(row.map(\.name), ["Bingo", "Week", "Later"])
        XCTAssertEqual(row.map(\.group), ["Today", "This week", "Later"])
        XCTAssertEqual(row.map(\.sub), ["6:30 PM", "Thu · 7 PM", "Fri · 7 PM"])
        XCTAssertEqual(row[0].card?.id, "Bingo", "it opens the Event page")
        XCTAssertEqual(row[0].photo, .card(.eventPhoto(URL(string: "https://x/Bingo.webp")!)))
        XCTAssertEqual(model.results(for: "bingo", in: .events).first?.items.first?.id, "e:Bingo")
        XCTAssertFalse(model.items.contains { $0.id == "e:Rocktoberfest" })
    }

    // MARK: Search everything (BP app search-helpful 07)

    /// Typing finds the Event calendar's Events beside the Town feed's: one row per title and host, its soonest date,
    /// and none the Town feed already shows. The Events pill keeps only the Town feed's.
    func testTypingFindsTheEventCalendar() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let now = at(3, 10)
        model.show(events: [card("Bingo Night", time: "6:30 PM")], now: now)
        let calendar = [card("Bingo Night", day: "2026-11-10", time: "6:30 PM"),
                        card("Mamma Mia!", day: "2026-11-07", time: "7 PM"), card("Mamma Mia!", day: "2026-11-06", time: "7 PM"),
                        card("Basketball vs Sartell", day: "2026-12-01", time: "7 PM")]
        model.show(calendar: calendar.compactMap(YouCalendar.event(from:)), now: now)
        XCTAssertEqual(model.matches(for: "mamma", in: .all).map(\.sub), ["Fri · 7 PM"], "one row, its soonest night")
        XCTAssertEqual(model.matches(for: "bingo", in: .all).count, 1, "the Town feed's, once")
        XCTAssertEqual(model.matches(for: "basketball", in: .all).first?.card?.title, "Basketball vs Sartell")
        XCTAssertEqual(model.matches(for: "basketball", in: .calendar).count, 1, "the calendar pill's typing finds it too")
        XCTAssertEqual(model.row(.event).map(\.name), ["Bingo Night"], "the Events pill stays the Town feed's")
        var hosted = card("Bingo Night", time: "6:30 PM")
        hosted.hostName = "Legion"
        model.show(calendar: [hosted].compactMap(YouCalendar.event(from:)), now: now)
        XCTAssertEqual(model.matches(for: "bingo", in: .all).count, 1, "the same Event, its host said only by the calendar")
    }

    /// The Town feed's News is found by its headline and its place, says it is News, and opens as its card does.
    func testTypingFindsNews() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let logo = PlacePicture(url: URL(string: "https://x/sju.webp")!, kind: .logo, hue: 335)
        model.show(news: [TownNews(id: "n1", place: "SJU Athletic Activities", words: "Now 4-0",
                                   post: URL(string: "https://x/post")!, picture: logo, leavesAt: at(20, 0),
                                   title: "Johnnies basketball win")])
        let hit = model.matches(for: "johnnies", in: .all).first
        XCTAssertEqual(hit?.kind, .news)
        XCTAssertEqual(hit?.line(at(3, 10)), "News · SJU Athletic Activities")
        XCTAssertEqual(hit?.news?.id, "n1")
        XCTAssertNotNil(hit?.logo, "its place's logo")
        XCTAssertEqual(model.matches(for: "sju athletic", in: .all).first?.id, "n:n1")
        XCTAssertTrue(model.matches(for: "johnnies", in: .events).isEmpty, "only under All")
    }

    /// The Town's own page and its City's, and the City's boards, each found by name; the City by "city hall" too.
    func testTypingFindsTheTownsPages() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let council = TownPageInfo.Board(id: "cc", name: "City Council", following: false, next: nil)
        model.show(town: TownPageInfo(id: "t", name: "Joetown", kind: "St. Joseph's events", picture: nil, pictureKind: "town",
                                      events: [], boards: []),
                   city: TownPageInfo(id: "c", name: "City of St. Joseph", kind: "City government",
                                      picture: "https://x/city.png", pictureKind: "logo", events: [], boards: [council]))
        model.show([poi("jb", "Joetown Burgers", .food, "restaurant")])
        XCTAssertEqual(model.matches(for: "joetown", in: .all).map(\.name), ["Joetown", "Joetown Burgers"])
        XCTAssertEqual(model.matches(for: "joetown", in: .all).first?.page, .town)
        XCTAssertEqual(model.matches(for: "city hall", in: .all).first?.page, .city)
        XCTAssertNotNil(model.matches(for: "city hall", in: .all).first?.logo, "the City's logo")
        let board = model.matches(for: "city council", in: .all).first
        XCTAssertEqual(board?.board, TownBoardRoute(board: council, city: "City of St. Joseph"))
        XCTAssertEqual(board?.glyph, "building.columns")
        model.remember("b:cc")
        XCTAssertEqual(model.recents.first?.id, "b:cc", "a board opened is a recent")
    }

    /// The first row's name and how long it lasts: morning from 5 to noon, afternoon to 5 PM, then
    /// tonight until 5 the next morning.
    func testPartOfTheDay() {
        XCTAssertEqual(SearchModel.dayPart(at(3, 5)).title, "This morning")
        XCTAssertEqual(SearchModel.dayPart(at(3, 11, 59)).ends, at(3, 12))
        XCTAssertEqual(SearchModel.dayPart(at(3, 12)).title, "This afternoon")
        XCTAssertEqual(SearchModel.dayPart(at(3, 17)).title, "Tonight")
        XCTAssertEqual(SearchModel.dayPart(at(3, 20, 59)).ends, at(4, 5))
        XCTAssertEqual(SearchModel.dayPart(at(3, 21)).title, "Tomorrow", "from 9 PM, tomorrow's (first-look 05)")
        XCTAssertEqual(SearchModel.dayPart(at(3, 23)).ends, at(5, 5))
        XCTAssertEqual(SearchModel.dayPart(at(4, 2)).title, "Tonight")
        XCTAssertEqual(SearchModel.dayPart(at(4, 2)).ends, at(4, 5))
    }

    /// The part of the day's row: today's Events on now first, then those starting before it ends,
    /// all-day ones last; then the places open now with a page and a photo; ten at most.
    func testHappeningNow() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        var open = poi("stjoe-blend", "The Local Blend", .food, "coffee_shop", logo: logo(), entry: "blend")
        open.hours = PlaceHours(days: Array(repeating: [7 * 60 ..< 14 * 60], count: 7))
        var shut = poi("stjoe-bar", "Bad Habit", .food, "brewery", logo: logo(), entry: "bar")
        shut.hours = PlaceHours(days: Array(repeating: [16 * 60 ..< 22 * 60], count: 7))
        var bare = poi("stjoe-nophoto", "No Photo", .food, "restaurant", logo: logo(), entry: "none")
        bare.hours = open.hours
        model.show([open, shut, bare], photos: ["blend": [picture("blend")], "bar": [picture("bar")]])
        model.show(events: [card("Talk", time: "11 AM"), card("Class", time: "9:30 AM"), card("Vote", allDay: true),
                            card("No photo", time: "10:30 AM", photo: false),
                            card("Bingo", time: "6:30 PM"), card("Tomorrow", day: "2026-11-04", time: "9 AM")],
                   now: at(3, 10))
        let row = model.happening(at: at(3, 10))
        XCTAssertEqual(row.map(\.name), ["Class", "Talk", "Vote", "The Local Blend"])
        // The 11 AM talk is an hour off at 10, so it counts down (BP app happening-now 07).
        XCTAssertEqual(row.map(\.sub), ["Now", "In 60 min", "All day", "Open till 2 PM"])
        XCTAssertEqual(row.last?.photo, .saved(picture("blend")))
        XCTAssertEqual(model.happening(at: at(3, 18)).map(\.name), ["Bingo", "Vote", "Bad Habit"],
                       "tonight: the evening's, and what's open then")
        model.show(events: (0..<12).map { card("E\($0)", time: "11 AM") }, now: at(3, 10))
        XCTAssertEqual(model.happening(at: at(3, 10)).count, SearchModel.restRowMax)
    }

    /// From 9 PM the first row is tomorrow's Events, timed first in the Town feed's order, each its time alone; an
    /// exhibit on for weeks and tonight's leave it. Anywhere else, an exhibit begun before today says "Until Thu",
    /// never its first day's "2 PM" (first-look 05).
    func testAfterNinePMTheRowIsTomorrows() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        var exhibit = card("Exhibit", day: "2026-11-01", time: "2 PM")
        exhibit.endAt = at(20, 17)
        exhibit.liveKind = false   // an exhibit, as live: not "Now" all day
        var festival = card("Festival", time: "9 AM")
        festival.endAt = at(5, 18)
        model.show(events: [exhibit, festival, card("Bingo", time: "6:30 PM"), card("Fair", day: "2026-11-04", allDay: true),
                            card("Jazz", day: "2026-11-04", time: "7:30 PM"), card("Choir", day: "2026-11-04", time: "5:30 PM"),
                            card("Late", day: "2026-11-05", time: "1 AM"), card("Friday", day: "2026-11-06", time: "9 AM")],
                   now: at(3, 21, 30))
        let row = model.happening(at: at(3, 21, 30)).filter { $0.kind == .event }
        XCTAssertEqual(row.map(\.name), ["Jazz", "Choir", "Late", "Fair"])
        XCTAssertEqual(row.map { $0.line(at(3, 21, 30)) }, ["7:30 PM", "5:30 PM", "1 AM", "All day"])
        XCTAssertEqual(model.happening(at: at(3, 10)).first { $0.name == "Exhibit" }?.line(at(3, 10)), "Until Nov 20",
                       "the exhibit, in the morning, says how long it runs")
    }

    /// New in St. Joseph: the Events with a photo added in the last week, newest first, without games,
    /// a repeating series or what the part of the day's row shows, ten on the row and all on its page.
    func testNewThisWeek() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        let now = at(3, 10)
        model.show(events: [card("Old", day: "2026-11-20", added: at(1, 9) - 7 * 24 * 3600),
                            card("Concert", day: "2026-11-20", added: at(2, 9)),
                            card("Market", day: "2026-11-21", added: at(3, 8)),
                            card("Game", day: "2026-11-20", added: at(3, 8), game: true),
                            card("Yoga", day: "2026-11-20", added: at(3, 8), repeats: "Every Tuesday"),
                            card("Bare", day: "2026-11-20", added: at(3, 9), photo: false),
                            card("Unknown", day: "2026-11-20")], now: now)
        XCTAssertEqual(model.fresh(at: now).map(\.name), ["Market", "Concert"], "a row of photos")
        XCTAssertEqual(model.fresh(at: now, without: model.row(.event).filter { $0.name == "Market" }).map(\.name),
                       ["Concert"], "not what the row above shows")
        model.show(events: (0..<14).map { card("E\($0)", day: "2026-11-20", added: at(3, 9) - Double($0) * 60) }, now: now)
        XCTAssertEqual(model.fresh(at: now).map(\.name), (0..<10).map { "E\($0)" })
        XCTAssertEqual(model.fresh(at: now, all: true).count, 14)
    }

    /// Around town: every Event with a photo and every place with a page, by its cover, whole blocks
    /// of five; the same seed deals the same grid (back from an Event page), another seed reshuffles.
    func testAroundTown() {
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show([poi("stjoe-blend", "The Local Blend", .food, "coffee_shop", logo: logo(), entry: "blend"),
                    poi("stjoe-shop", "Lee's Ace", .business, "hardware_store", logo: logo(), entry: "shop"),
                    poi("stjoe-nophoto", "No Photo Place", .food, "restaurant", entry: "nophoto")],
                   photos: ["blend": [picture("blend")], "shop": [picture("shop"), picture("shop2")]])
        // Eight Events and two places: exactly two blocks, so no shuffle can cut the one looked for below.
        model.show(events: (0..<8).map { card("E\($0)", day: "2026-11-20") } + [card("No photo", day: "2026-11-20", photo: false)],
                   now: at(3, 10))
        let grid = model.aroundTown(seed: 7)
        XCTAssertEqual(grid.count, 10, "8 Events and 2 places with a page")
        XCTAssertFalse(grid.contains { $0.name == "No photo" || $0.name == "No Photo Place" }, "never a tile with nothing to show")
        XCTAssertEqual(grid.first { $0.name == "Lee's Ace" }.map(\.photo) ?? nil, .saved(picture("shop")), "a business by its cover")
        XCTAssertEqual(model.aroundTown(seed: 7).map(\.id), grid.map(\.id))
        XCTAssertNotEqual(model.aroundTown(seed: 8).map(\.id), grid.map(\.id))
        // One more leaves a block short: only whole blocks show.
        model.show(events: (0..<9).map { card("E\($0)", day: "2026-11-20") }, now: at(3, 10))
        XCTAssertEqual(model.aroundTown(seed: 7).count, 10, "11 to deal, two whole blocks")
    }

    /// A Thin place taken out (BP app thin-places 03): `places.thin_at` as Postgres sends it reads without failing the
    /// places; the place leaves the rows, the pills, the part of the day's row, Around town and Follow's circles, and
    /// typing still finds it, here and in Follow's search box.
    func testAThinPlaceTakenOutIsFoundOnlyByTyping() throws {
        let json = """
        [{"id": "a", "place_id": "stjoe-mini-storage", "name": "St Joe Mini-Storage", "lat": 45.5, "lon": -94.3,
          "family": "business", "primary_type": "storage", "types": ["storage"], "address": null, "logo_url": null,
          "entry_id": "st-joe-mini-storage", "thin_at": "2026-12-10T14:09:34.123456+00:00",
          "search_logo": {"url": "https://x.supabase.co/a.webp", "hue": 80, "chroma": true}},
         {"id": "b", "place_id": "stjoe-bruno-press", "name": "Bruno Press", "lat": 45.5, "lon": -94.3,
          "family": "food", "primary_type": "cafe", "types": [], "address": null, "logo_url": null, "thin_at": null}]
        """
        var pois = try Supabase.decode(Data(json.utf8), as: [POI].self)
        XCTAssertEqual(pois.map(\.name), ["St Joe Mini-Storage", "Bruno Press"], "the date never costs the places")
        XCTAssertNotNil(pois[0].thinAt)
        XCTAssertNil(pois[1].thinAt)
        pois[0].hours = PlaceHours(days: Array(repeating: [8 * 60 ..< 18 * 60], count: 7))
        let model = SearchModel(supabase: supabase, defaults: defaults)
        model.show(pois, photos: ["st-joe-mini-storage": [picture("storage")]])
        XCTAssertTrue(model.row(.business).isEmpty, "off the logo wall")
        XCTAssertFalse(model.chips.contains(.businesses), "no pill with only it behind it")
        XCTAssertFalse(model.happening(at: at(3, 10)).contains { $0.name == "St Joe Mini-Storage" }, "open, but not shown")
        model.show(events: (0..<9).map { card("E\($0)", day: "2026-11-20") }, now: at(3, 10))
        XCTAssertEqual(model.aroundTown(seed: 7).count, 5, "9 Events and no place: one whole block")
        XCTAssertEqual(model.matches(for: "mini storage", in: .all).first?.name, "St Joe Mini-Storage", "typing finds it")
        XCTAssertEqual(model.matches(for: "storage", in: .businesses).first?.placeID, "a", "its page opens from the row")

        let follow = FollowSuggestions.ordered(FollowSuggestions.build(places: pois, schools: [], pages: [], events: []),
                                               picked: [])
        XCTAssertEqual(FollowSuggestions.circles(follow).map(\.name), ["Bruno Press"])
        XCTAssertEqual(FollowSuggestions.search(follow, "storage").map(\.name), ["St Joe Mini-Storage"])
    }

    /// Newest first, no repeats, eight at most, and kept between launches.
    func testRecents() {
        defaults.set([String](), forKey: SearchModel.recentsKey)
        let model = SearchModel(supabase: supabase, defaults: defaults)
        for i in 0..<10 { model.remember("q:\(i)") }
        model.remember("q:3")
        XCTAssertEqual(model.recentIDs.count, SearchModel.recentsMax)
        XCTAssertEqual(model.recentIDs.first, "q:3")
        XCTAssertEqual(model.recentIDs.filter { $0 == "q:3" }.count, 1)
        model.forget("q:3")
        XCTAssertFalse(model.recentIDs.contains("q:3"))
        XCTAssertEqual(SearchModel(supabase: supabase, defaults: defaults).recentIDs, model.recentIDs)
        XCTAssertEqual(SearchModel.queryID("  Pumpkin "), "q:pumpkin")
    }

    /// CSS's hsl(), which the backdrops and cast shadows are written in.
    func testHSL() {
        func near(_ a: (Double, Double, Double), _ b: (Double, Double, Double)) {
            XCTAssertEqual(a.0, b.0, accuracy: 0.002)
            XCTAssertEqual(a.1, b.1, accuracy: 0.002)
            XCTAssertEqual(a.2, b.2, accuracy: 0.002)
        }
        near(Hue.hslToRGB(0, 100, 50), (1, 0, 0))
        near(Hue.hslToRGB(120, 100, 25), (0, 0.5, 0))
        near(Hue.hslToRGB(240, 100, 50), (0, 0, 1))
        near(Hue.hslToRGB(34, 0, 94), (0.94, 0.94, 0.94))
        // The studio backdrop's top, hsl(34 9% 94%): #F1F0EE.
        near(Hue.hslToRGB(34, 9, 94), (0.9454, 0.9407, 0.9346))
    }

    /// A logo pops in a wave from the top left, 44 ms apart, no more than ten deep, once per
    /// app open; a logo that comes on screen later starts a wave of its own.
    func testLogoPopStaggersFromTopLeftOncePerLogo() {
        let reveal = LogoReveal(), start = Date()
        let urls = (0..<12).map { URL(string: "https://example.com/logo-\($0).webp")! }
        // Asked right to left, as a sideways row does: the left one still goes first.
        let row = urls.enumerated().map { ($0.element, CGPoint(x: 400 - Double($0.offset) * 30, y: 100)) }
        let delays = reveal.delays(for: row, now: start)
        XCTAssertEqual(delays[11], 0)
        XCTAssertEqual(delays[10]!, 0.044, accuracy: 1e-9)
        XCTAssertEqual(delays[0]!, 0.44, accuracy: 1e-9)
        XCTAssertEqual(reveal.delays(for: [(urls[0], .zero)], now: start + 1), [nil])
        XCTAssertEqual(reveal.delays(for: [(URL(string: "https://example.com/late.webp")!, .zero)], now: start + 2), [0])
    }

    /// The elastic swings past its spot, back, and has settled by the pop's end.
    func testElasticSwingsAndSettles() {
        XCTAssertEqual(elasticOffset(0, from: -24, response: 0.7, damping: 0.42), -24, accuracy: 1e-9)
        let swing = stride(from: 0.0, to: 1.2, by: 0.01).map { elasticOffset($0, from: -24, response: 0.7, damping: 0.42) }
        XCTAssertGreaterThan(swing.max()!, 5)
        XCTAssertLessThan(abs(elasticOffset(1.2, from: -24, response: 0.7, damping: 0.42)), 0.5)
        XCTAssertLessThan(abs(elasticOffset(1.2, from: -0.5, response: 0.61, damping: 0.5)), 0.005)
    }
}
