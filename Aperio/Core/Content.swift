import Foundation

struct Verse: Codable, Identifiable, Sendable {
    let v: Int; let t: String
    var end: Int? = nil
    var headings: [String]? = nil
    var notes: [String]? = nil
    var omitted: Bool? = nil
    var id: Int { v }
    var number: String { end.map { "\(v)–\($0)" } ?? "\(v)" }
    var displayText: String { omitted == true ? "This verse number is not in the NLT’s main text. See the notes on the surrounding verses." : t }
    func contains(_ number:Int) -> Bool { (v...(end ?? v)).contains(number) }
}
struct BibleBook: Codable, Sendable { let name: String; let chapters: [[Verse]] }
struct Passage: Codable, Hashable, Identifiable, Sendable {
    var book: Int; var chapter: Int; var verse: Int = 1
    var id: String { "\(book):\(chapter):\(verse)" }
}
struct Source: Codable, Identifiable { let id: String; let label: String; let url: String }
struct EssaySection: Codable { let title: String; let paragraphs: [String]; let start: Int?; let end: Int? }
struct StudyMode: Codable { let title: String; let overview: [String]; let sections: [EssaySection] }
struct Commentary: Codable { let title: String; let status: String; let sources: [Source]; let modes: [String:StudyMode] }
struct CommentaryIndex: Codable {
    struct Entry: Codable { let bookIndex: Int; let chapter: Int; let file: String }
    let chapters: [Entry]
}
struct BookIntroduction: Codable {
    struct Outline: Codable { let label: String; let startChapter: Int; let endChapter: Int; let description: String }
    struct Timeline: Codable { let era: String; let dateLabel: String; let context: String; let note: String }
    struct Period: Codable { let start: Int; let end: Int; let era: String; let label: String; let dateLabel: String; let note: String }
    let title: String; let subtitle: String; let atAGlance: [String:String]; let sections: [EssaySection]
    let outline: [Outline]; let timeline: Timeline; let chapterPeriods: [Period]; let sources: [Source]
}
struct StudyWord: Codable, Identifiable {
    let g: String; let o: String; let tr: String; let grammar: String; let lang: String; let ids: [String]
    let start: Int?; let end: Int?
    var id: String { "\(g):\(o):\(start ?? -1)" }
}
struct Lexeme: Codable {
    let lemma: String; let xlit: String?; let translit: String?; let strongs_def: String?; let kjv_def: String?
    let derivation: String?; let pron: String?
}
/// Saved editorial explanations supplement, rather than rewrite, the dictionary.
/// Context notes are keyed to an exact passage; other uses never inherit them.
struct WordStudyDetail: Codable {
    struct Sense: Codable { let title: String; let explanation: String; let example: Passage }
    let summary: String
    let senses: [Sense]
    let contexts: [String:String]
    let caution: String
    let sources: [Source]
}
struct CrossReference: Codable, Identifiable {
    let book: String; let chapter: Int; let start: Int; let end: Int; let label: String; let note: String; let sourceVerse: Int
    var id: String { "\(sourceVerse):\(book):\(chapter):\(start):\(end)" }
}
struct QuizQuestion: Codable { let prompt: String; let options: [String]; let answer: Int; let explanation: String; let verseStart: Int?; let verseEnd: Int? }
struct DailyReading: Codable, Identifiable {
    let id: String; let theme: String; let book: String; let bookIndex: Int; let chapter: Int; let verse: Int
    let reference: String; let reflection: String; let prayerPrompt: String; let questions: [QuizQuestion]
    var passage: Passage { Passage(book: bookIndex, chapter: chapter, verse: verse) }
}
struct Journey: Codable, Identifiable {
    struct Step: Codable { let book: String; let chapter: Int; let verse: Int; let title: String }
    let id: String; let title: String; let description: String; let tag: String; let poster: String; let video: String; let steps: [Step]
}
struct HomeContent: Codable { let days: [DailyReading]; let journeys: [Journey] }
struct SearchResult: Identifiable, Sendable { let passage: Passage; let text: String; let reference: String; var match: String = "Reference"; var id: String { passage.id } }

final class ContentLibrary: @unchecked Sendable {
    let root: URL
    let books: [BibleBook]
    let home: HomeContent
    private let commentaryPaths: [String:String]
    /// Reading plans to list, in order: the built-in ones, or a downloaded plan file's.
    private(set) lazy var plans: [ReadingPlan] = PlanCatalog.plans(books:books)
    /// Every plan someone might have started, including retired ones and built-in
    /// plans a downloaded file left out, so saved progress always has its plan.
    private(set) lazy var allPlans: [ReadingPlan] = plans
    /// Plans suggested first on Today.
    private(set) var featuredPlanIDs = PlanCatalog.featured
    /// The downloaded plan file in use, or nil for the built-in plans.
    private(set) var planCatalogVersion: String?
    private var planCovers: PlanCatalogCache?
    func plan(_ id: String?) -> ReadingPlan? { allPlans.first { $0.id == id } }
    /// Switches to a checked plan file. Call before the screens first appear.
    func usePlanCatalog(_ document: PlanCatalogDocument, plans downloaded: [ReadingPlan], covers: PlanCatalogCache?, today: Date = Date()) {
        let builtIn = PlanCatalog.plans(books:books)
        let ids = Set(downloaded.map(\.id))
        plans = downloaded.filter { $0.listed(on:today) }
        allPlans = downloaded + builtIn.filter { !ids.contains($0.id) }
        featuredPlanIDs = plans.filter(\.featured).map(\.id)
        planCatalogVersion = document.version
        planCovers = covers
    }
    /// The cover photo on disk: built into the app, or downloaded with the plan file.
    func coverURL(_ plan: ReadingPlan) -> URL {
        if PlanCatalogUpdater.isLink(plan.cover) {
            if plan.cover.hasPrefix("file://"), planCovers == nil, let url = URL(string:plan.cover) { return url }
            return planCovers?.coverFile(for:plan.cover) ?? root.appendingPathComponent("images/plans/missing.jpg")
        }
        return root.appendingPathComponent(plan.cover)
    }
    /// A plan reading as a passage, starting at its first verse.
    func passage(_ reading: PlanReading) -> Passage? { passage(book:reading.book,chapter:reading.chapter,verse:reading.start ?? 1) }
    /// The verses a plan reading covers.
    func verses(_ reading: PlanReading) -> [Verse] {
        guard let p = passage(reading) else { return [] }
        let all = verses(p)
        guard let start = reading.start else { return all }
        let end = reading.end ?? start
        return all.filter { ($0.end ?? $0.v) >= start && $0.v <= end }
    }
    private let searchLock = NSLock()
    private var searchIndex: ScriptureSearchIndex?
    init(root: URL = Bundle.main.resourceURL!.appendingPathComponent("Content")) throws {
        self.root = root
        func read<T:Decodable>(_ file: String) throws -> T { try JSONDecoder().decode(T.self, from: Data(contentsOf: root.appendingPathComponent(file))) }
        books = try read("data/bible.json")
        home = try read("home-content.json")
        let index: CommentaryIndex = try read("data/commentary/index.json")
        commentaryPaths = Dictionary(uniqueKeysWithValues: index.chapters.map { ("\($0.bookIndex):\($0.chapter)", $0.file) })
    }
    func load<T:Decodable>(_ path: String) throws -> T { try JSONDecoder().decode(T.self, from: Data(contentsOf: root.appendingPathComponent(path))) }
    func valid(_ p: Passage) -> Bool { books.indices.contains(p.book) && p.chapter >= 0 && p.chapter <= books[p.book].chapters.count }
    func name(_ p: Passage, verse: Bool = false) -> String {
        guard valid(p) else { return "Scripture" }
        return books[p.book].name + (p.chapter == 0 ? " · Introduction" : " \(p.chapter)" + (verse ? ":\(p.verse)" : ""))
    }
    func verses(_ p: Passage) -> [Verse] { valid(p) && p.chapter > 0 ? books[p.book].chapters[p.chapter-1] : [] }
    func introduction(_ book: Int) throws -> BookIntroduction { try load("data/introductions/\(book).json") }
    func commentary(_ p: Passage) throws -> Commentary {
        guard let path = commentaryPaths["\(p.book):\(p.chapter)"] else { throw CocoaError(.fileNoSuchFile) }
        return try load("data/" + path)
    }
    func words(_ p: Passage) throws -> [String:[StudyWord]] { try load("data/study/\(p.book)/\(p.chapter).json") }
    func references(_ p: Passage) throws -> [CrossReference] { try load("data/crossrefs/\(p.book)/\(p.chapter).json") }
    func lexemes(_ language: String) throws -> [String:Lexeme] { try load("data/\(language == "Greek" ? "greek" : "hebrew").json") }
    func wordStudyDetails() throws -> [String:WordStudyDetail] { try load("data/word-study-details.json") }
    func occurrences(_ strongs: String) throws -> [[Int]] { try load("data/occurrences/\(strongs).json") }
    func passage(book: String, chapter: Int, verse: Int = 1) -> Passage? {
        guard let b = books.firstIndex(where: { $0.name.caseInsensitiveCompare(book) == .orderedSame || (book == "Psalms" && $0.name == "Psalm") }) else { return nil }
        let p = Passage(book: b, chapter: chapter, verse: verse)
        return valid(p) ? p : nil
    }
    func daily(on date: Date = Date(), calendar cal: Calendar = Calendar(identifier: .gregorian)) -> DailyReading {
        let components = cal.dateComponents([.year,.month,.day], from: date)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = Int(utc.date(from: components)!.timeIntervalSince1970 / 86400)
        return home.days[((day % home.days.count) + home.days.count) % home.days.count]
    }
    func search(_ query: String) -> [SearchResult] {
        guard query.trimmingCharacters(in:.whitespacesAndNewlines).count >= 2 else { return [] }
        searchLock.lock()
        if searchIndex == nil { searchIndex = ScriptureSearchIndex(books:books) }
        let index = searchIndex!
        searchLock.unlock()
        return index.search(query)
    }
}
