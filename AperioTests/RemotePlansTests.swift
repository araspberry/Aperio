import XCTest
@testable import AperioCore

final class RemotePlansTests: XCTestCase {
    static let content = try! ContentLibrary(root:URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Aperio/Content"))
    static let repo = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
    var books: [BibleBook] { Self.content.books }

    private func entry(_ id: String, readings: [String] = ["John 3:16"]) -> PlanCatalogDocument.Entry {
        .init(id:id,title:"A plan",subtitle:"Short",about:"About it",needs:["Hope"],minutes:5,cover:"images/plans/hope.jpg",
              photoCredit:nil,featured:nil,season:nil,retired:nil,days:[.init(title:"Day one",readings:readings,intro:"Intro",prompt:"Prompt")])
    }
    private func document(_ entries: [PlanCatalogDocument.Entry]) -> PlanCatalogDocument {
        PlanCatalogDocument(schemaVersion:1,version:"test",updatedAt:nil,plans:entries)
    }

    // MARK: The master file

    /// The file to upload must say exactly what the app's built-in plans say.
    func testMasterCatalogMatchesTheBuiltInPlans() throws {
        let data = try Data(contentsOf:Self.repo.appendingPathComponent("PlanCatalog/catalog.json"))
        let (document,plans) = try PlanCatalogReader.decode(data,books:books)
        XCTAssertTrue(PlanCatalogReader.warnings(document).isEmpty)
        let builtIn = PlanCatalog.plans(books:books)
        XCTAssertEqual(plans.map(\.id),builtIn.map(\.id))
        for (a,b) in zip(plans,builtIn) {
            XCTAssertEqual([a.title,a.subtitle,a.about,a.cover],[b.title,b.subtitle,b.about,b.cover],a.id)
            XCTAssertEqual(a.needs,b.needs,a.id); XCTAssertEqual(a.minutes,b.minutes,a.id)
            XCTAssertEqual(a.photoCredit,b.photoCredit,a.id)
            XCTAssertEqual(a.days.count,b.days.count,a.id)
            for (x,y) in zip(a.days,b.days) {
                XCTAssertEqual([x.title,x.intro,x.prompt],[y.title,y.intro,y.prompt],a.id)
                XCTAssertEqual(x.readings,y.readings,a.id)
            }
        }
        XCTAssertEqual(plans.filter(\.featured).map(\.id),PlanCatalog.featured.filter { id in plans.contains { $0.id == id } }.sorted { a,b in
            plans.firstIndex { $0.id == a }! < plans.firstIndex { $0.id == b }! })
    }

    /// The sample file with an Advent plan used to try updates before going live.
    func testDemoCatalogIsValid() throws {
        let data = try Data(contentsOf:Self.repo.appendingPathComponent("PlanCatalog/demo/catalog.json"))
        let (_,plans) = try PlanCatalogReader.decode(data,books:books)
        XCTAssertTrue(plans.contains { $0.id == "advent" })
    }

    /// `PLAN_CATALOG=path swift test --filter testCheckAPlanFile` checks any file
    /// (Tools/check-plans.sh does this). PLAN_CHECK_PHOTOS=1 also tries each photo link.
    func testCheckAPlanFile() async throws {
        guard let path = ProcessInfo.processInfo.environment["PLAN_CATALOG"] else { throw XCTSkip("Set PLAN_CATALOG to a file to check it.") }
        let data = try Data(contentsOf:URL(fileURLWithPath:path))
        do {
            let (document,plans) = try PlanCatalogReader.decode(data,books:books)
            for warning in PlanCatalogReader.warnings(document) { print("⚠️ ",warning) }
            if ProcessInfo.processInfo.environment["PLAN_CHECK_PHOTOS"] == "1" {
                for plan in plans where plan.cover.hasPrefix("https://") {
                    var request = URLRequest(url:URL(string:plan.cover)!); request.httpMethod = "HEAD"
                    let status = ((try? await URLSession.shared.data(for:request))?.1 as? HTTPURLResponse)?.statusCode ?? 0
                    XCTAssertTrue((200..<400).contains(status),"Plan “\(plan.id)”: the cover photo link doesn’t open (\(status)).")
                }
            }
            print("✅ \(plans.count) plans look good (version \(document.version)).")
        } catch { XCTFail("\n\(error)") }
    }

    /// `EXPORT_PLAN_CATALOG=path swift test --filter testExportBuiltInPlans` rewrites the master file.
    func testExportBuiltInPlans() throws {
        guard let path = ProcessInfo.processInfo.environment["EXPORT_PLAN_CATALOG"] else { throw XCTSkip("Set EXPORT_PLAN_CATALOG to write the file.") }
        let document = PlanCatalogReader.document(from:PlanCatalog.plans(books:books),featured:PlanCatalog.featured,version:"2026.12.04",updatedAt:"2026-12-04")
        try PlanCatalogReader.encode(document).write(to:URL(fileURLWithPath:path))
    }

    /// `EXPORT_VERSE_COUNTS=path swift test --filter testExportVerseCounts` writes the
    /// last verse of every chapter, for the checker that runs on the plans website.
    func testExportVerseCounts() throws {
        guard let path = ProcessInfo.processInfo.environment["EXPORT_VERSE_COUNTS"] else { throw XCTSkip("Set EXPORT_VERSE_COUNTS to write the file.") }
        let counts = books.map { book in ["name":book.name,"verses":book.chapters.map { chapter in chapter.map { $0.end ?? $0.v }.max() ?? 0 }] as [String:Any] }
        let data = try JSONSerialization.data(withJSONObject:["books":counts],options:[.withoutEscapingSlashes])
        try data.write(to:URL(fileURLWithPath:path))
    }

    // MARK: Checks

    func testReadingsAreReadLikePeopleWriteThem() {
        let ok = ["Psalm 23","John 3:16","Philippians 4:4-9","Philippians 4:4–9","1 Corinthians 13","Song of Solomon 2:1-4","jude 1:3"]
        for text in ok { XCTAssertNoThrow(try PlanCatalogReader.parse(text,books:books).get(),text) }
        XCTAssertEqual(try PlanCatalogReader.parse("Philippians 4:4-9",books:books).get(),PlanReading(book:"Philippians",chapter:4,start:4,end:9))
    }

    func testMistakesAreCaughtWithHelpfulWords() {
        func problems(_ entries: [PlanCatalogDocument.Entry]) -> String { PlanCatalogReader.validate(document(entries),books:books).map(\.description).joined(separator:"\n") }
        XCTAssertTrue(problems([entry("a",readings:["Phillipians 4"])]).contains("Did you mean “Philippians”?"))
        XCTAssertTrue(problems([entry("a",readings:["Jude 2"])]).contains("1 chapter"))
        XCTAssertTrue(problems([entry("a",readings:["John 3:99"])]).contains("no verse 99"))
        XCTAssertTrue(problems([entry("a",readings:["John 3:9-2"])]).contains("ends before it starts"))
        XCTAssertTrue(problems([entry("a",readings:["Romans"])]).contains("should look like"))
        XCTAssertTrue(problems([entry("a"),entry("a")]).contains("used twice"))
        XCTAssertTrue(problems([entry("Big Plan")]).contains("lowercase"))
        var bad = entry("b"); bad.days = []; bad.title = ""; bad.cover = "http://x.example/a.jpg"
        let text = problems([bad])
        XCTAssertTrue(text.contains("no days")); XCTAssertTrue(text.contains("title is empty")); XCTAssertTrue(text.contains("https://"))
        var wrongSchema = document([entry("c")]); wrongSchema.schemaVersion = 2
        XCTAssertFalse(PlanCatalogReader.validate(wrongSchema,books:books).isEmpty)
        XCTAssertTrue(problems([entry("ok")]).isEmpty)
    }

    func testBrokenFilesAreRefusedWholesale() {
        XCTAssertThrowsError(try PlanCatalogReader.decode(Data("{\"plans\":[".utf8),books:books))
        XCTAssertThrowsError(try PlanCatalogReader.decode(Data(#"{"schemaVersion":1,"version":"x","plans":[{"id":"a"}]}"#.utf8),books:books)) { error in
            XCTAssertTrue("\(error)".contains("missing"))
        }
    }

    // MARK: Using a file

    func testSeasonsRetiredPlansAndProgressAreKept() throws {
        let library = try ContentLibrary(root:Self.repo.appendingPathComponent("Aperio/Content"))
        var advent = entry("advent"); advent.season = .init(from:"2026-11-29",to:"2026-12-24"); advent.featured = true
        var retired = entry("peace"); retired.retired = true
        let doc = document([advent,retired,entry("new-one")])
        let plans = PlanCatalogReader.plans(from:doc,books:books)
        let december = PlanCatalogReader.dayFormat.date(from:"2026-12-10")!
        library.usePlanCatalog(doc,plans:plans,covers:nil,today:december)
        XCTAssertEqual(library.plans.map(\.id),["advent","new-one"])
        XCTAssertEqual(library.featuredPlanIDs,["advent"])
        XCTAssertEqual(library.plan("peace")?.retired,true,"A retired plan can still be finished")
        XCTAssertNotNil(library.plan("john"),"A built-in plan left out of the file keeps its progress")
        let january = PlanCatalogReader.dayFormat.date(from:"2027-01-05")!
        library.usePlanCatalog(doc,plans:plans,covers:nil,today:january)
        XCTAssertEqual(library.plans.map(\.id),["new-one"],"Advent is only listed in its season")
        XCTAssertNotNil(library.plan("advent"))
    }

    // MARK: Downloading

    private func stubSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return URLSession(configuration:configuration)
    }
    private func temporaryCache() -> PlanCatalogCache {
        PlanCatalogCache(directory:FileManager.default.temporaryDirectory.appendingPathComponent("plans-\(UUID().uuidString)"))
    }

    func testDownloadSavesCheckedFileAndCovers() async throws {
        let cache = temporaryCache(); defer { cache.clear() }
        var withPhoto = entry("photo"); withPhoto.cover = "https://plans.example/covers/photo.jpg"
        let body = try PlanCatalogReader.encode(document([withPhoto]))
        StubServer.handler = { request in
            if request.url!.path.hasSuffix(".jpg") { return (200,[:],Data(repeating:7,count:500)) }
            if request.value(forHTTPHeaderField:"If-None-Match") == "\"v1\"" { return (304,[:],Data()) }
            return (200,["ETag":"\"v1\""],body)
        }
        let url = URL(string:"https://plans.example/catalog.json")!
        let first = await PlanCatalogUpdater.refresh(from:url,books:books,cache:cache,session:stubSession())
        XCTAssertEqual(first,.updated(version:"test"))
        XCTAssertNotNil(cache.load(books:books))
        XCTAssertTrue(FileManager.default.fileExists(atPath:cache.coverFile(for:withPhoto.cover).path),"Cover saved on the phone")
        let second = await PlanCatalogUpdater.refresh(from:url,books:books,cache:cache,session:stubSession())
        XCTAssertEqual(second,.unchanged,"Unchanged files aren't downloaded again (ETag)")
    }

    func testABadFileNeverReplacesTheLastGoodOne() async throws {
        let cache = temporaryCache(); defer { cache.clear() }
        let good = try PlanCatalogReader.encode(document([entry("good")]))
        let bad = try PlanCatalogReader.encode(document([entry("bad",readings:["Hezekiah 1"])]))
        let url = URL(string:"https://plans.example/catalog.json")!
        StubServer.handler = { _ in (200,[:],good) }
        _ = await PlanCatalogUpdater.refresh(from:url,books:books,cache:cache,session:stubSession())
        StubServer.handler = { _ in (200,[:],bad) }
        let outcome = await PlanCatalogUpdater.refresh(from:url,books:books,cache:cache,session:stubSession())
        guard case .rejected(let problems) = outcome else { return XCTFail("\(outcome)") }
        XCTAssertTrue(problems.first?.description.contains("Hezekiah") ?? false)
        XCTAssertEqual(cache.load(books:books)?.1.map(\.id),["good"])
        StubServer.handler = { _ in (500,[:],Data()) }
        let down = await PlanCatalogUpdater.refresh(from:url,books:books,cache:cache,session:stubSession())
        guard case .failed = down else { return XCTFail("\(down)") }
        XCTAssertEqual(cache.load(books:books)?.1.map(\.id),["good"])
    }
}

/// A pretend web server for the download tests.
final class StubServer: URLProtocol {
    nonisolated(unsafe) static var handler: (URLRequest) -> (Int,[String:String],Data) = { _ in (404,[:],Data()) }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let (status,headers,data) = Self.handler(request)
        let response = HTTPURLResponse(url:request.url!,statusCode:status,httpVersion:"HTTP/1.1",headerFields:headers)!
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:data)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
