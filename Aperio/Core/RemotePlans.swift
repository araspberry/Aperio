import Foundation

// Reading plans as data the app can download, so plans can change without an
// App Store update. The app always ships with its built-in plans; a downloaded
// catalog replaces them only after it passes every check below.

/// The plan file as it sits online (github.com/araspberry/aperio-plans; see PlanCatalog/HOW-TO-UPDATE-PLANS.md).
struct PlanCatalogDocument: Codable, Sendable {
    static let currentSchema = 1
    var schemaVersion: Int
    /// Any label that changes with each edit, e.g. "2026.12.04".
    var version: String
    var updatedAt: String?
    /// Shown in this order. Featured plans are also suggested on Today.
    var plans: [Entry]

    struct Season: Codable, Equatable, Sendable { var from: String; var to: String }
    struct Day: Codable, Sendable { var title: String; var readings: [String]; var intro: String; var prompt: String }
    struct Entry: Codable, Sendable {
        /// Never change an id once people have started the plan: progress is saved by id.
        var id: String
        var title: String
        var subtitle: String
        var about: String
        var needs: [String]
        var minutes: Int
        /// "images/plans/peace.jpg" (built into the app) or an https:// link.
        var cover: String
        var photoCredit: String?
        var featured: Bool?
        /// Only listed between these dates (yyyy-MM-dd), e.g. Advent.
        var season: Season?
        /// Hidden from the list; people who started it can still finish it.
        var retired: Bool?
        var days: [Day]
    }
}

/// Why one reading like "John 3:99" can't be used.
struct ReadingProblem: Error, CustomStringConvertible, Sendable {
    let description: String
    init(_ description: String) { self.description = description }
}

/// Something wrong in a plan file, in words a person can act on.
struct PlanCatalogProblem: Equatable, CustomStringConvertible, Sendable {
    var plan: String?
    var message: String
    var description: String { plan.map { "Plan “\($0)”: \(message)" } ?? message }
}

enum PlanCatalogError: Error, CustomStringConvertible {
    case unreadable(String)
    case invalid([PlanCatalogProblem])
    var description: String {
        switch self {
        case .unreadable(let reason): "The plan file couldn’t be read: \(reason)"
        case .invalid(let problems): problems.map(\.description).joined(separator:"\n")
        }
    }
}

enum PlanCatalogReader {
    static let dayFormat: DateFormatter = {
        let format = DateFormatter()
        format.calendar = Calendar(identifier:.gregorian); format.locale = Locale(identifier:"en_US_POSIX")
        format.timeZone = .current; format.dateFormat = "yyyy-MM-dd"
        return format
    }()

    /// Reads and checks a plan file. Throws unless every plan, day and reading is sound.
    static func decode(_ data: Data, books: [BibleBook]) throws -> (PlanCatalogDocument, [ReadingPlan]) {
        let document: PlanCatalogDocument
        do { document = try JSONDecoder().decode(PlanCatalogDocument.self,from:data) }
        catch { throw PlanCatalogError.unreadable(describe(error)) }
        let problems = validate(document,books:books)
        guard problems.isEmpty else { throw PlanCatalogError.invalid(problems) }
        return (document,plans(from:document,books:books))
    }

    /// Every problem in the file; empty means it's safe to use.
    static func validate(_ document: PlanCatalogDocument, books: [BibleBook]) -> [PlanCatalogProblem] {
        var problems = [PlanCatalogProblem]()
        if document.schemaVersion != PlanCatalogDocument.currentSchema {
            problems.append(.init(message:"schemaVersion is \(document.schemaVersion); this app reads version \(PlanCatalogDocument.currentSchema)."))
        }
        if document.version.trimmingCharacters(in:.whitespaces).isEmpty { problems.append(.init(message:"version is empty.")) }
        if document.plans.filter({ $0.retired != true }).isEmpty { problems.append(.init(message:"There are no plans to show.")) }
        var seen = Set<String>()
        for entry in document.plans {
            let name = entry.id.isEmpty ? entry.title : entry.id
            func problem(_ text: String) { problems.append(.init(plan:name,message:text)) }
            if entry.id.isEmpty { problem("id is empty.") }
            else if entry.id.range(of:#"^[a-z0-9][a-z0-9-]*$"#,options:.regularExpression) == nil {
                problem("id “\(entry.id)” should be lowercase letters, numbers and dashes.")
            }
            if !seen.insert(entry.id).inserted { problem("the id “\(entry.id)” is used twice.") }
            for (field,value) in [("title",entry.title),("subtitle",entry.subtitle),("about",entry.about),("cover",entry.cover)]
                where value.trimmingCharacters(in:.whitespaces).isEmpty { problem("\(field) is empty.") }
            if !(1...120).contains(entry.minutes) { problem("minutes should be between 1 and 120.") }
            if entry.needs.isEmpty { problem("needs is empty; add at least one, e.g. \"Hope\".") }
            if entry.cover.hasPrefix("http://") { problem("the cover link must start with https://.") }
            if let season = entry.season {
                if let from = dayFormat.date(from:season.from), let to = dayFormat.date(from:season.to) {
                    if to < from { problem("the season ends before it starts.") }
                } else { problem("season dates should look like 2026-11-29.") }
            }
            if entry.days.isEmpty { problem("there are no days.") }
            for (index,day) in entry.days.enumerated() {
                let label = "day \(index + 1)"
                if day.readings.isEmpty { problem("\(label) has no readings.") }
                for reading in day.readings {
                    if case .failure(let reason) = parse(reading,books:books) { problem("\(label): \(reason.description)") }
                }
            }
        }
        return problems
    }

    /// Needs the filters don't know yet. Not an error: the plan still shows under “All”.
    static func warnings(_ document: PlanCatalogDocument) -> [PlanCatalogProblem] {
        document.plans.flatMap { entry in
            entry.needs.filter { !PlanCatalog.needs.contains($0) }
                .map { PlanCatalogProblem(plan:entry.id,message:"“\($0)” isn’t one of the app’s filters (\(PlanCatalog.needs.joined(separator:", "))).") }
        }
    }

    /// "Psalm 23", "John 3:16", "Philippians 4:4-9" (or 4:4–9).
    private static func fail(_ reason: String) -> Result<PlanReading,ReadingProblem> { .failure(ReadingProblem(reason)) }
    static func parse(_ text: String, books: [BibleBook]) -> Result<PlanReading,ReadingProblem> {
        let trimmed = text.trimmingCharacters(in:.whitespaces)
        let pattern = #"^(.+?)\s+(\d+)(?::(\d+)(?:\s*[-–]\s*(\d+))?)?$"#
        guard let match = trimmed.range(of:pattern,options:.regularExpression) else {
            return fail("“\(text)” should look like “John 3”, “John 3:16” or “John 3:1-21”.")
        }
        let regex = try! NSRegularExpression(pattern:pattern)
        let ns = trimmed as NSString
        guard let result = regex.firstMatch(in:trimmed,range:NSRange(match,in:trimmed)) else { return fail("“\(text)” couldn’t be read.") }
        func group(_ i: Int) -> String? { result.range(at:i).location == NSNotFound ? nil : ns.substring(with:result.range(at:i)) }
        let bookName = group(1) ?? ""
        guard let index = books.firstIndex(where: { $0.name.caseInsensitiveCompare(bookName) == .orderedSame }) else {
            let guess = PassageQuery.matches(bookName,books:books).first.map { " Did you mean “\(books[$0.book].name)”?" } ?? ""
            return fail("“\(bookName)” isn’t a book name the app knows.\(guess)")
        }
        let book = books[index]
        let chapter = Int(group(2) ?? "") ?? 0
        guard (1...book.chapters.count).contains(chapter) else {
            return fail("\(book.name) has \(book.chapters.count) chapter\(book.chapters.count == 1 ? "" : "s"), so “\(text)” doesn’t exist.")
        }
        let start = group(3).flatMap(Int.init), end = group(4).flatMap(Int.init)
        let verses = book.chapters[chapter-1]
        for verse in [start,end].compactMap({ $0 }) where !verses.contains(where: { $0.contains(verse) }) {
            return fail("\(book.name) \(chapter) has no verse \(verse) (“\(text)”).")
        }
        if let start, let end, end < start { return fail("“\(text)” ends before it starts.") }
        return .success(PlanReading(book:book.name,chapter:chapter,start:start,end:end))
    }

    /// Plans from a file that has already passed `validate`.
    static func plans(from document: PlanCatalogDocument, books: [BibleBook]) -> [ReadingPlan] {
        document.plans.map { entry in
            var plan = ReadingPlan(id:entry.id,title:entry.title,subtitle:entry.subtitle,about:entry.about,needs:entry.needs,
                                   minutes:entry.minutes,cover:entry.cover,days:entry.days.map { day in
                PlanDay(title:day.title,readings:day.readings.compactMap { try? parse($0,books:books).get() },intro:day.intro,prompt:day.prompt)
            })
            plan.credit = entry.photoCredit
            plan.featured = entry.featured ?? false
            plan.retired = entry.retired ?? false
            if let season = entry.season, let from = dayFormat.date(from:season.from), let to = dayFormat.date(from:season.to) {
                plan.season = DateInterval(start:from,end:Calendar.current.date(byAdding:.day,value:1,to:to) ?? to)
            }
            return plan
        }
    }

    /// Writes plans out as a file, e.g. the app's built-in plans as a starting point.
    static func document(from plans: [ReadingPlan], featured: [String], version: String, updatedAt: String? = nil) -> PlanCatalogDocument {
        PlanCatalogDocument(schemaVersion:PlanCatalogDocument.currentSchema,version:version,updatedAt:updatedAt,plans:plans.map { plan in
            PlanCatalogDocument.Entry(id:plan.id,title:plan.title,subtitle:plan.subtitle,about:plan.about,needs:plan.needs,minutes:plan.minutes,
                                      cover:plan.cover,photoCredit:plan.photoCredit,featured:featured.contains(plan.id) ? true : nil,
                                      season:nil,retired:nil,days:plan.days.map { day in
                PlanCatalogDocument.Day(title:day.title,readings:day.readings.map(\.label),intro:day.intro,prompt:day.prompt)
            })
        })
    }

    static func encode(_ document: PlanCatalogDocument) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted,.withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    private static func describe(_ error: Error) -> String {
        switch error as? DecodingError {
        case .keyNotFound(let key,let context)?: "“\(key.stringValue)” is missing\(where_(context))."
        case .typeMismatch(_,let context)?, .valueNotFound(_,let context)?: "a value has the wrong type\(where_(context))."
        case .dataCorrupted(let context)?: context.debugDescription
        default: error.localizedDescription
        }
    }
    private static func where_(_ context: DecodingError.Context) -> String {
        let path = context.codingPath.map { $0.intValue.map { "[\($0)]" } ?? ".\($0.stringValue)" }.joined()
        return path.isEmpty ? "" : " at \(path)"
    }
}

// MARK: Saved copy on the phone

/// The last good plan file and its cover photos, kept on the phone.
final class PlanCatalogCache: @unchecked Sendable {
    struct Meta: Codable { var url: String; var etag: String?; var lastModified: String?; var version: String }
    let directory: URL
    init(directory: URL) { self.directory = directory }

    static var standard: PlanCatalogCache {
        let base = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask).first ?? FileManager.default.temporaryDirectory
        return PlanCatalogCache(directory:base.appendingPathComponent("PlanCatalog",isDirectory:true))
    }

    var catalogFile: URL { directory.appendingPathComponent("catalog.json") }
    private var metaFile: URL { directory.appendingPathComponent("meta.json") }
    var coversDirectory: URL { directory.appendingPathComponent("covers",isDirectory:true) }

    var meta: Meta? { (try? Data(contentsOf:metaFile)).flatMap { try? JSONDecoder().decode(Meta.self,from:$0) } }

    /// The saved file, checked again in case the app's Bible text changed since.
    func load(books: [BibleBook]) -> (PlanCatalogDocument,[ReadingPlan])? {
        guard let data = try? Data(contentsOf:catalogFile) else { return nil }
        return try? PlanCatalogReader.decode(data,books:books)
    }

    func save(_ data: Data, meta: Meta) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        try data.write(to:catalogFile,options:.atomic)
        try JSONEncoder().encode(meta).write(to:metaFile,options:.atomic)
    }

    func clear() { try? FileManager.default.removeItem(at:directory) }

    /// Where a downloaded cover photo is kept.
    func coverFile(for link: String) -> URL {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in link.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        let ext = URL(string:link)?.pathExtension.lowercased()
        return coversDirectory.appendingPathComponent(String(hash,radix:16) + "." + (["jpg","jpeg","png","webp","heic"].contains(ext ?? "") ? ext! : "jpg"))
    }
}

// MARK: Checking for a new file

enum PlanCatalogUpdater {
    enum Outcome: Equatable {
        case updated(version: String)
        case unchanged
        case rejected([PlanCatalogProblem])
        case failed(String)
    }

    /// Asks for the file (politely: only downloads it when it changed), checks it,
    /// fetches new cover photos, and only then replaces the saved copy.
    static func refresh(from url: URL, books: [BibleBook], cache: PlanCatalogCache, session: URLSession = .shared) async -> Outcome {
        var request = URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:20)
        let previous = cache.meta
        if let previous, previous.url == url.absoluteString, FileManager.default.fileExists(atPath:cache.catalogFile.path) {
            if let etag = previous.etag { request.setValue(etag,forHTTPHeaderField:"If-None-Match") }
            if let modified = previous.lastModified { request.setValue(modified,forHTTPHeaderField:"If-Modified-Since") }
        }
        let data: Data, response: URLResponse
        do { (data,response) = try await session.data(for:request) }
        catch { return .failed(error.localizedDescription) }
        let http = response as? HTTPURLResponse
        if http?.statusCode == 304 { return .unchanged }
        if let status = http?.statusCode, !(200..<300).contains(status) { return .failed("The server answered \(status).") }

        let document: PlanCatalogDocument, plans: [ReadingPlan]
        do { (document,plans) = try PlanCatalogReader.decode(data,books:books) }
        catch let error as PlanCatalogError {
            if case .invalid(let problems) = error { return .rejected(problems) }
            return .rejected([PlanCatalogProblem(message:error.description)])
        } catch { return .rejected([PlanCatalogProblem(message:error.localizedDescription)]) }

        if previous?.url == url.absoluteString, previous?.version == document.version,
           (try? Data(contentsOf:cache.catalogFile)) == data { return .unchanged }

        await downloadCovers(plans.map(\.cover),relativeTo:url,cache:cache,session:session)
        do {
            try cache.save(data,meta:.init(url:url.absoluteString,etag:http?.value(forHTTPHeaderField:"ETag"),
                                           lastModified:http?.value(forHTTPHeaderField:"Last-Modified"),version:document.version))
        } catch { return .failed(error.localizedDescription) }
        return .updated(version:document.version)
    }

    /// Covers that are links get saved on the phone; a missing one just shows the plain cover.
    static func downloadCovers(_ covers: [String], relativeTo base: URL, cache: PlanCatalogCache, session: URLSession) async {
        try? FileManager.default.createDirectory(at:cache.coversDirectory,withIntermediateDirectories:true)
        for cover in Set(covers) where isLink(cover) {
            let file = cache.coverFile(for:cover)
            guard !FileManager.default.fileExists(atPath:file.path), let url = URL(string:cover) else { continue }
            guard let (data,response) = try? await session.data(from:url) else { continue }
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) { continue }
            guard data.count > 100 else { continue }
            try? data.write(to:file,options:.atomic)
        }
    }

    static func isLink(_ cover: String) -> Bool { cover.hasPrefix("https://") || cover.hasPrefix("file://") }
}
