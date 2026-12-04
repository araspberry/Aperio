import XCTest
@testable import AperioCore

final class WordStudyAlignmentTests: XCTestCase {
    func testExpandedMeaningsLinkOnlyToPassagesWithThatStrongNumber() throws {
        let library = try library()
        let details = try library.wordStudyDetails()
        XCTAssertEqual(Set(details.keys),Set(["G4172","G4128","G818","H7462"]))
        for (id,detail) in details {
            XCTAssertNotNil(try library.lexemes(id.hasPrefix("G") ? "Greek" : "Hebrew")[id])
            XCTAssertFalse(detail.summary.isEmpty)
            XCTAssertFalse(detail.sources.isEmpty)
            XCTAssertEqual(Set(detail.sources.map(\.id)).count,detail.sources.count)
            for source in detail.sources { XCTAssertEqual(URL(string:source.url)?.scheme,"https") }
            let contextualPassages = detail.contexts.keys.compactMap { key -> Passage? in
                let parts = key.split(separator:":").compactMap { Int($0) }
                guard parts.count == 3 else { return nil }
                return Passage(book:parts[0],chapter:parts[1],verse:parts[2])
            }
            XCTAssertEqual(contextualPassages.count,detail.contexts.count)
            for passage in detail.senses.map(\.example) + contextualPassages {
                XCTAssertTrue(library.verses(passage).contains { $0.v == passage.verse })
                let words = try library.words(passage)[String(passage.verse)] ?? []
                XCTAssertTrue(words.contains { $0.ids.contains(id) },"\(id): \(passage.id)")
            }
        }
        // An Acts-specific explanation cannot silently become a gloss in John.
        XCTAssertNil(details["G4128"]?.contexts[Passage(book:42,chapter:21,verse:6).id])
        XCTAssertTrue(try XCTUnwrap(library.lexemes("Greek")["G4172"]?.derivation).contains("perhaps"))
        XCTAssertNil(details["G3588"],"Unexpanded entries must continue using the supplied dictionary.")
    }

    private func word(_ gloss: String, start: Int?, end: Int?, ids: [String] = ["G818"]) -> StudyWord {
        StudyWord(g: gloss, o: "ἀτιμάζω", tr: "atimazō", grammar: "Verb", lang: "Greek", ids: ids, start: start, end: end)
    }

    private func library() throws -> ContentLibrary {
        try ContentLibrary(root: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Aperio/Content"))
    }

    func testRomansDishonorUsesTheSuppliedGreekPhrase() throws {
        let library = try library()
        let passage = Passage(book: 44, chapter: 1, verse: 24)
        let verse = try XCTUnwrap(library.verses(passage).first { $0.v == 24 })
        let words = try XCTUnwrap(library.words(passage)["24"])
        let spans = WordStudyAlignment.spans(in: verse.t, words: words, translation: .bsb)
        let dishonor = try XCTUnwrap(spans.first { $0.word.ids.contains("G818") })
        XCTAssertTrue(dishonor.text.contains("dishonor"))
        XCTAssertEqual((verse.t as NSString).substring(with: dishonor.range), dishonor.text)
        XCTAssertEqual(WordStudyAlignment.span(atUTF16: dishonor.range.location, in: spans)?.id, dishonor.id)
        XCTAssertEqual(try library.lexemes("Greek")["G818"]?.lemma, "ἀτιμάζω")
    }

    func testHebrewPhraseCanIncludeSeveralEnglishWords() throws {
        let library = try library()
        let passage = Passage(book: 18, chapter: 23, verse: 1)
        let verse = try XCTUnwrap(library.verses(passage).first)
        let spans = WordStudyAlignment.spans(in: verse.t, words: try library.words(passage)["1"] ?? [], translation: .bsb)
        let shepherd = try XCTUnwrap(spans.first { $0.word.ids.contains("H7462") })
        XCTAssertEqual(shepherd.text, "is my shepherd")
        for offset in shepherd.range.location..<NSMaxRange(shepherd.range) {
            XCTAssertEqual(WordStudyAlignment.span(atUTF16: offset, in: spans)?.id, shepherd.id)
        }
    }

    func testUnicodeScalarOffsetsBecomeUTF16WithoutChangingText() throws {
        let text = "🌿 cafe\u{301} peace"
        let words = [word("cafe\u{301}", start: 2, end: 7), word("peace", start: 8, end: 13)]
        let spans = WordStudyAlignment.spans(in: text, words: words, translation: .bsb)
        XCTAssertEqual(spans.map(\.range), [NSRange(location: 3, length: 5), NSRange(location: 9, length: 5)])
        XCTAssertEqual(spans.map { (text as NSString).substring(with: $0.range) }, ["cafe\u{301}", "peace"])
        XCTAssertNil(WordStudyAlignment.span(atUTF16: 8, in: spans))
        XCTAssertNil(WordStudyAlignment.span(atUTF16: -1, in: spans))
        XCTAssertNil(WordStudyAlignment.span(atUTF16: 14, in: spans))
        // Even a matching substring may not split a composed character.
        XCTAssertTrue(WordStudyAlignment.spans(in: "e\u{301}", words: [word("e", start: 0, end: 1)], translation: .bsb).isEmpty)
    }

    func testRejectsNLTAndNeverGuessesAMissingOrStaleRange() {
        let text = "peace and peace"
        let words = [
            word("peace", start: 10, end: 15),
            word("peace", start: nil, end: nil),
            word("peace", start: 6, end: 11),
            word("peace", start: -1, end: 4),
            word("peace", start: 100, end: 105),
            word("peace", start: 0, end: 5, ids: [])
        ]
        let spans = WordStudyAlignment.spans(in: text, words: words, translation: .bsb)
        XCTAssertEqual(spans.count, 1)
        XCTAssertEqual(spans.first?.range, NSRange(location: 10, length: 5))
        XCTAssertNil(WordStudyAlignment.span(atUTF16: 0, in: spans))
        XCTAssertTrue(WordStudyAlignment.spans(in: text, words: words, translation: .nlt).isEmpty)
    }

    func testSuppressesEveryConflictingSpanButKeepsIndependentOnes() {
        let text = "peace and joy today"
        let words = [word("joy", start: 10, end: 13), word("peace", start: 0, end: 5),
                     word("peace and", start: 0, end: 9), word("and joy", start: 6, end: 13),
                     word("today", start: 14, end: 19)]
        let spans = WordStudyAlignment.spans(in: text, words: words, translation: .bsb)
        XCTAssertEqual(spans.map(\.text), ["today"])
        XCTAssertEqual(spans.map(\.id), [4])
    }

    func testEveryBundledBSBStrongPhraseHasAnExactRangeAndDictionaryEntry() throws {
        let library = try library()
        let hebrew = try library.lexemes("Hebrew"), greek = try library.lexemes("Greek")
        var linkedCount = 0
        var linkedVerses = 0
        for (book, value) in library.books.enumerated() {
            for chapter in 1...value.chapters.count {
                let passage = Passage(book: book, chapter: chapter)
                let words = try library.words(passage)
                for verse in library.verses(passage) {
                    let supplied = words[String(verse.v)] ?? []
                    let spans = WordStudyAlignment.spans(in: verse.t, words: supplied, translation: .bsb)
                    XCTAssertEqual(spans.count, supplied.filter { !$0.ids.isEmpty }.count, "\(value.name) \(chapter):\(verse.v)")
                    linkedCount += spans.count
                    if !spans.isEmpty { linkedVerses += 1 }
                    var previousEnd = 0
                    for span in spans {
                        XCTAssertGreaterThanOrEqual(span.range.location, previousEnd)
                        XCTAssertEqual((verse.t as NSString).substring(with: span.range), span.word.g)
                        for id in span.word.ids { XCTAssertNotNil((id.hasPrefix("G") ? greek : hebrew)[id], id) }
                        previousEnd = NSMaxRange(span.range)
                    }
                }
            }
        }
        XCTAssertEqual(linkedCount, 380_416)
        XCTAssertEqual(linkedVerses, 31_085)
    }
}
