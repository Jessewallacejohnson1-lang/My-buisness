//
//  PrivacyManifestTests.swift
//  Apple can refuse an upload without a privacy manifest (BP app launch-ready 22).
//

import XCTest
@testable import BlockParty

final class PrivacyManifestTests: XCTestCase {
    func testTheAppCarriesItsPrivacyManifest() throws {
        let app = Bundle(for: AppSession.self)
        let url = try XCTUnwrap(app.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
                                "PrivacyInfo.xcprivacy isn't in the app")
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
                                  as? [String: Any])
        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        let apis = plist["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []
        XCTAssertTrue(apis.contains { $0["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults" },
                      "the app reads UserDefaults, so the manifest gives its reason")
    }
}
