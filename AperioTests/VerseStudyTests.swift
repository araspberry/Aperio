import XCTest
@testable import AperioCore

final class VerseStudyTests: XCTestCase {
    func testEveryBundledCloseReadingChapterHasCompleteCoverage() throws {
        let root = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let library = try ContentLibrary(root:root.appendingPathComponent("Aperio/Content"))
        let directory = root.appendingPathComponent("Aperio/Content/data/verse-study")
        let enumerator = try XCTUnwrap(FileManager.default.enumerator(at:directory,includingPropertiesForKeys:nil))
        let files = enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "json" && $0.lastPathComponent != "index.json" }
        XCTAssertGreaterThanOrEqual(files.count,2)
        for file in files {
            let data = try Data(contentsOf:file)
            let saved = try JSONDecoder().decode(VerseStudy.self,from:data)
            let passage = Passage(book:saved.bookIndex,chapter:saved.chapter)
            let count = library.verses(passage).count
            try saved.validate(for:passage,verseCount:count)
            XCTAssertEqual(saved.status,"editorial-draft")
            XCTAssertEqual(saved.sections.flatMap { Array($0.start...$0.end) },Array(1...count))
            let rows = library.verses(passage)
            let layout = VerseStudyLayout.groups(verses:rows,verseCount:count,sections:saved.sections)
            XCTAssertEqual(layout.flatMap(\.verses).map(\.v),Array(1...count))
            XCTAssertEqual(layout.flatMap(\.sections).count,saved.sections.count)
        }
    }
    private func note(_ start: Int, _ end: Int) -> VerseStudySection {
        VerseStudySection(start:start,end:end,title:"A connected thought",paragraphs:["Read this passage in its setting."])
    }
    private func study(_ sections: [VerseStudySection], book: Int = 44, chapter: Int = 1) -> VerseStudy {
        VerseStudy(bookIndex:book,chapter:chapter,title:"Romans 1",status:"editorial-draft",sections:sections,
                   sources:[Source(id:"text",label:"Scripture",url:"https://berean.bible")])
    }
    private func verses(_ count: Int) -> [Verse] { (1...count).map { Verse(v:$0,t:"Verse \($0)") } }

    func testDetailedNotesRequireTheCorrectChapterAndCompleteCoverage() throws {
        let passage = Passage(book:44,chapter:1)
        XCTAssertNoThrow(try study([note(1,2),note(3,5)]).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,2),note(4,5)]).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,3),note(3,5)]).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,4)]).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,6)]).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,5)],chapter:2).validate(for:passage,verseCount:5))
        XCTAssertThrowsError(try study([note(1,5)],book:45).validate(for:passage,verseCount:5))
    }

    func testEmptyDetailedNoteCannotPretendCoverageIsComplete() {
        let blank = VerseStudySection(start:1,end:5,title:"Prepared",paragraphs:["  \n"])
        XCTAssertThrowsError(try study([blank]).validate(for:Passage(book:44,chapter:1),verseCount:5))
        XCTAssertThrowsError(try study([]).validate(for:Passage(book:44,chapter:1),verseCount:5))
    }

    func testPassageNotesAndScriptureAppearOnceWithUncoveredVersesPreserved() {
        let groups = VerseStudyLayout.groups(verses:verses(6),verseCount:6,sections:[note(2,4)])
        XCTAssertEqual(groups.map(\.start),[1,2,5,6])
        XCTAssertEqual(groups.map(\.end),[1,4,5,6])
        XCTAssertEqual(groups.flatMap(\.verses).map(\.v),Array(1...6))
        XCTAssertEqual(groups.flatMap(\.sections).map(\.start),[2])
        XCTAssertTrue(groups[0].sections.isEmpty)
        XCTAssertTrue(groups[2].sections.isEmpty)
        XCTAssertEqual(groups.first(where:{$0.contains(3)})?.id,2)
    }

    func testCombinedTranslationRowsJoinNotesWithoutRepeatingEither() {
        let rows = [Verse(v:1,t:"One"),Verse(v:2,t:"Two through four",end:4),Verse(v:5,t:"Five"),Verse(v:6,t:"Six")]
        let groups = VerseStudyLayout.groups(verses:rows,verseCount:6,sections:[note(1,2),note(3,3),note(4,5),note(6,6)])
        XCTAssertEqual(groups.map(\.start),[1,6])
        XCTAssertEqual(groups.map(\.end),[5,6])
        XCTAssertEqual(groups.flatMap(\.verses).map(\.v),[1,2,5,6])
        XCTAssertEqual(groups.flatMap(\.sections).map(\.start),[1,3,4,6])
        XCTAssertEqual(groups.first?.verses[1].number,"2–4")
        XCTAssertEqual(groups.first(where:{$0.contains(4)})?.id,1)
    }

    func testCombinedRowsAndOmittedMarkersRemainIntactWithoutDetailedNotes() {
        let rows = [Verse(v:1,t:"One through two",end:2),Verse(v:3,t:"",omitted:true),Verse(v:4,t:"Four")]
        let groups = VerseStudyLayout.groups(verses:rows,verseCount:4,sections:[])
        XCTAssertEqual(groups.map(\.start),[1,3,4])
        XCTAssertEqual(groups.flatMap(\.verses).map(\.v),[1,3,4])
        XCTAssertTrue(groups[1].verses[0].omitted == true)
        XCTAssertFalse(groups[1].verses[0].displayText.isEmpty)
        XCTAssertTrue(groups.allSatisfy(\.sections.isEmpty))
    }

    func testUnrangedChapterEssayIsNeverUsedAsVerseSpecificNotes() {
        let overview = EssaySection(title:"Chapter overview",paragraphs:["A whole chapter essay."],start:nil,end:nil)
        XCTAssertNil(VerseStudySection(overview))
        let ranged = EssaySection(title:"Connected passage",paragraphs:["A passage explanation."],start:2,end:4)
        XCTAssertEqual(VerseStudySection(ranged)?.label,"Verses 2–4")
    }

    func testMalformedFallbackRangesDoNotDuplicateOrDropScripture() {
        let groups = VerseStudyLayout.groups(verses:verses(6),verseCount:6,
            sections:[note(-1,1),note(1,3),note(2,4),note(5,9)])
        XCTAssertEqual(groups.flatMap(\.verses).map(\.v),Array(1...6))
        XCTAssertEqual(groups.flatMap(\.sections).map(\.start),[1])
        XCTAssertEqual(groups.flatMap { Array($0.start...$0.end) },Array(1...6))
    }
}
