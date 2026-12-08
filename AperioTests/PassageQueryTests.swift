import XCTest
@testable import AperioCore

final class PassageQueryTests: XCTestCase {
    static let content = try! ContentLibrary(root:URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Aperio/Content"))
    private func best(_ query: String) -> PassageMatch? { PassageQuery.matches(query,books:Self.content.books).first }
    private func name(_ match: PassageMatch?) -> String {
        guard let match else { return "nothing" }
        let book = Self.content.books[match.book].name
        return [book,match.chapter.map { String($0) }].compactMap { $0 }.joined(separator:" ") + (match.verse.map { ":\($0)" } ?? "")
    }

    func testCommonWaysOfTypingAReference() {
        let expected = [
            "jn 3 16":"John 3:16", "john 3:16":"John 3:16", "John3:16":"John 3:16", "rom 8":"Romans 8", "ps 23":"Psalm 23",
            "psalms 23":"Psalm 23", "1 cor 13":"1 Corinthians 13", "1cor13":"1 Corinthians 13", "first corinthians 13:4":"1 Corinthians 13:4",
            "II Kings 2":"2 Kings 2", "gen 1":"Genesis 1", "matt 5.3":"Matthew 5:3", "song 2":"Song of Solomon 2", "rev 21:4":"Revelation 21:4",
            "phil 4:6":"Philippians 4:6", "phlm 1":"Philemon 1", "jude 3":"Jude 1:3", "1 jn 4":"1 John 4", "eph":"Ephesians", "Jas 1:5":"James 1:5"
        ]
        for (query,answer) in expected { XCTAssertEqual(name(best(query)),answer,query) }
    }

    func testSmallTyposStillFindTheBook() {
        XCTAssertEqual(name(best("genisis 1")),"Genesis 1")
        XCTAssertEqual(name(best("revelations 3")),"Revelation 3")
        XCTAssertEqual(name(best("phillipians 4")),"Philippians 4")
        XCTAssertEqual(name(best("ecclesiates 3")),"Ecclesiastes 3")
        XCTAssertEqual(name(best("mathew 6")),"Matthew 6")
    }

    func testNumbersStayHonest() {
        XCTAssertNil(best("2 cor 14"),"2 Corinthians has 13 chapters")
        XCTAssertEqual(name(best("john 3:99")),"John 3","A verse that doesn't exist falls back to the chapter")
        XCTAssertFalse(PassageQuery.matches("1 cor",books:Self.content.books).contains { $0.book == 46 },"A leading 1 never means 2 Corinthians")
        XCTAssertTrue(PassageQuery.matches("love is patient",books:Self.content.books).isEmpty,"Words that aren't a book suggest a search instead")
    }

    func testCanonGroupsEveryBookOnce() {
        XCTAssertEqual(BibleCanon.shortNames.count,66)
        XCTAssertEqual(BibleCanon.sections.flatMap { Array($0.books) },Array(0...65))
    }
}
