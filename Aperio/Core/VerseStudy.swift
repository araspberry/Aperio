import Foundation

/// Saved close-reading notes are distinct from the chapter's three-perspective essays.
struct VerseStudy: Codable {
    let bookIndex: Int
    let chapter: Int
    let title: String
    let status: String
    let sections: [VerseStudySection]
    let sources: [Source]

    func validate(for passage: Passage, verseCount: Int) throws {
        guard bookIndex == passage.book, chapter == passage.chapter, verseCount > 0,
              !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !status.isEmpty, !sources.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        var next = 1
        for section in sections {
            guard section.start == next, section.end >= section.start, section.end <= verseCount,
                  !section.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !section.paragraphs.isEmpty,
                  section.paragraphs.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
            else { throw CocoaError(.fileReadCorruptFile) }
            next = section.end + 1
        }
        guard next == verseCount + 1 else { throw CocoaError(.fileReadCorruptFile) }
    }
}

struct VerseStudySection: Codable, Identifiable {
    let start: Int
    let end: Int
    let title: String
    let paragraphs: [String]
    var id: Int { start }
    var label: String { start == end ? "Verse \(start)" : "Verses \(start)–\(end)" }

    init(start: Int, end: Int, title: String, paragraphs: [String]) {
        self.start = start; self.end = end; self.title = title; self.paragraphs = paragraphs
    }

    init?(_ essay: EssaySection) {
        guard let start = essay.start, let end = essay.end, start > 0, end >= start,
              !essay.paragraphs.isEmpty else { return nil }
        self.init(start: start, end: end, title: essay.title, paragraphs: essay.paragraphs)
    }
}

struct VerseStudyGroup: Identifiable {
    let start: Int
    let end: Int
    let verses: [Verse]
    let sections: [VerseStudySection]
    var id: Int { start }
    var label: String { start == end ? "Verse \(start)" : "Verses \(start)–\(end)" }
    func contains(_ verse: Int) -> Bool { (start...end).contains(verse) }
}

enum VerseStudyLayout {
    /// Each canonical verse, quotation, and note appears exactly once. Combined
    /// translation rows can join adjacent note units, without splitting the text
    /// or repeating a quotation under each individual verse heading.
    static func groups(verses: [Verse], verseCount: Int, sections: [VerseStudySection]) -> [VerseStudyGroup] {
        guard verseCount > 0 else { return [] }
        var accepted: [VerseStudySection] = []
        var previousEnd = 0
        for section in sections.sorted(by: { $0.start < $1.start }) {
            guard section.start > previousEnd, section.end >= section.start, section.end <= verseCount else { continue }
            accepted.append(section)
            previousEnd = section.end
        }
        let rows = verses.filter { $0.v > 0 && $0.v <= verseCount && ($0.end ?? $0.v) >= $0.v && ($0.end ?? $0.v) <= verseCount }
        var groups: [VerseStudyGroup] = []
        var start = 1
        while start <= verseCount {
            var end = accepted.first(where: { $0.start == start })?.end ?? start
            // Expand to whole note units and whole translation rows until stable.
            // A combined row can bridge several neighboring units.
            var previous = 0
            while previous != end {
                previous = end
                for section in accepted where section.start <= end && section.end >= start { end = max(end, section.end) }
                for verse in rows where verse.v <= end && (verse.end ?? verse.v) >= start { end = max(end, verse.end ?? verse.v) }
            }
            groups.append(VerseStudyGroup(start: start, end: end,
                verses: rows.filter { $0.v >= start && $0.v <= end },
                sections: accepted.filter { $0.start >= start && $0.end <= end }))
            start = end + 1
        }
        return groups
    }
}

extension ContentLibrary {
    func verseStudy(_ passage: Passage) throws -> VerseStudy {
        let study: VerseStudy = try load("data/verse-study/\(passage.book)/\(passage.chapter).json")
        try study.validate(for: passage, verseCount: verses(passage).last?.v ?? 0)
        return study
    }
}
