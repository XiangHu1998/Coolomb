import XCTest

final class LocalizationTests: XCTestCase {
    private let resources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "Resources")

    private func strings(_ language: String) throws -> [String: String] {
        let file = resources.appending(path: "\(language).lproj/Localizable.strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
        return try XCTUnwrap(plist as? [String: String])
    }

    func testEveryLanguageTranslatesEveryString() throws {
        let english = try strings("en")
        XCTAssertFalse(english.isEmpty)
        for language in ["zh-Hans", "zh-Hant", "es"] {
            let translated = try strings(language)
            XCTAssertEqual(Set(translated.keys), Set(english.keys), language)
            for (key, value) in translated {
                XCTAssertFalse(value.isEmpty, "\(language): \(key)")
                XCTAssertEqual(
                    value.components(separatedBy: "%@").count,
                    key.components(separatedBy: "%@").count,
                    "\(language): \(key)"
                )
            }
        }
    }
}
