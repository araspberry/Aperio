import XCTest
@testable import AperioCore

private final class ScriptureProtocol: URLProtocol {
    static var handler: ((URLRequest) throws -> (Int,Data,Double))?
    override class func canInit(with request:URLRequest) -> Bool { true }
    override class func canonicalRequest(for request:URLRequest) -> URLRequest { request }
    override func startLoading() {
        do {
            let (status,data,delay) = try Self.handler!(request)
            DispatchQueue.global().asyncAfter(deadline:.now()+delay) { [self] in
                client?.urlProtocol(self,didReceive:HTTPURLResponse(url:request.url!,statusCode:status,httpVersion:nil,headerFields:["Content-Type":"application/json"])!,cacheStoragePolicy:.notAllowed)
                client?.urlProtocol(self,didLoad:data); client?.urlProtocolDidFinishLoading(self)
            }
        } catch { client?.urlProtocol(self,didFailWithError:error) }
    }
    override func stopLoading() {}
}
final class ReaderScriptureTests: XCTestCase {
    func library() throws -> ContentLibrary { try ContentLibrary(root:URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Aperio/Content")) }
    func payload(book:Int = 18,chapter:Int = 23) -> Data { Data("{\"translation\":\"NLT\",\"book\":\(book),\"chapter\":\(chapter),\"verses\":[{\"v\":1,\"t\":\"Sample text.\",\"notes\":[\"A note.\"]}],\"copyright\":\"Publisher attribution\"}".utf8) }
    @MainActor func fixture(_ directory:URL) -> ReaderScriptureStore {
        let config = URLSessionConfiguration.ephemeral; config.protocolClasses = [ScriptureProtocol.self]
        return ReaderScriptureStore(directory:directory,baseURL:URL(string:"https://aperio.example.test")!,session:URLSession(configuration:config))
    }
    @MainActor func testOnlineSelectionAndPersistenceNeverStoreTextOrKey() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory); ScriptureProtocol.handler = nil }
        let library = try library(), store = fixture(directory), passage = Passage(book:18,chapter:23)
        var calls = 0
        ScriptureProtocol.handler = { [self] request in
            calls += 1
            XCTAssertEqual(request.url?.host,"aperio.example.test")
            XCTAssertEqual(request.url?.path,"/api/scripture/chapter")
            XCTAssertEqual(URLComponents(url:request.url!,resolvingAgainstBaseURL:false)?.queryItems?.map(\.name),["translation","book","chapter"])
            XCTAssertNil(request.value(forHTTPHeaderField:"Authorization"))
            return (200,payload(),0)
        }
        XCTAssertEqual(store.translation,.bsb)
        await store.load(passage); XCTAssertEqual(calls,0); XCTAssertEqual(store.verses(passage,library:library).count,6)
        store.select(.nlt); await store.load(passage)
        XCTAssertEqual(store.verses(passage,library:library).first?.t,"Sample text."); XCTAssertNil(store.error)
        await store.load(Passage(book:18,chapter:23,verse:4)); XCTAssertEqual(calls,1,"Changing verse in the same chapter should not call Tyndale again")
        let reopened = fixture(directory); XCTAssertEqual(reopened.translation,.nlt); XCTAssertNil(reopened.chapter)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath:directory.path),["translation.json"])
        XCTAssertEqual(try String(contentsOf:directory.appendingPathComponent("translation.json"),encoding:.utf8),"\"NLT\"")
        let share=store.share(Verse(v:1,t:"Sample text."),passage:passage,library:library)
        XCTAssertTrue(share.contains("Psalm 23:1 · NLT")); XCTAssertTrue(share.contains("Tyndale")); XCTAssertFalse(share.contains("· BSB"))
    }
    @MainActor func testOfflineErrorAndWrongChapterCannotMasqueradeAsNLT() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory); ScriptureProtocol.handler = nil }
        let library = try library(),store = fixture(directory),passage = Passage(book:18,chapter:23)
        store.select(.nlt)
        ScriptureProtocol.handler = { _ in throw URLError(.notConnectedToInternet) }
        await store.load(passage); XCTAssertNotNil(store.error); XCTAssertFalse(store.loading); XCTAssertTrue(store.verses(passage,library:library).isEmpty)
        ScriptureProtocol.handler = { [self] _ in (200,payload(chapter:24),0) }
        await store.load(passage); XCTAssertNotNil(store.error); XCTAssertNil(store.chapter)
        ScriptureProtocol.handler = { _ in (429,Data(),0) }; await store.load(passage); XCTAssertTrue(store.error?.contains("request limit") == true)
        store.select(.bsb); XCTAssertNil(store.error); XCTAssertEqual(store.verses(passage,library:library).count,6)
    }
    @MainActor func testSlowRequestCannotOverwriteNewerChapterOrBSB() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory); ScriptureProtocol.handler = nil }
        let store = fixture(directory); store.select(.nlt)
        ScriptureProtocol.handler = { [self] request in
            let chapter = Int(URLComponents(url:request.url!,resolvingAgainstBaseURL:false)!.queryItems!.first { $0.name == "chapter" }!.value!)!
            return (200,payload(chapter:chapter),chapter == 23 ? 0.1 : 0)
        }
        let old = Task { await store.load(Passage(book:18,chapter:23)) }
        try await Task.sleep(for:.milliseconds(20))
        await store.load(Passage(book:18,chapter:24)); await old.value
        XCTAssertEqual(store.chapter?.chapter,24)
        let next = Task { await store.load(Passage(book:18,chapter:23)) }
        try await Task.sleep(for:.milliseconds(20)); store.select(.bsb); await next.value
        XCTAssertEqual(store.translation,.bsb); XCTAssertNil(store.chapter); XCTAssertFalse(store.loading)
    }
    func testOmittedMarkersAndVerseBridgesAreValidated() throws {
        let good=Data(#"{"translation":"NLT","book":0,"chapter":1,"copyright":"Attribution","verses":[{"v":1,"t":"Combined.","end":2},{"v":3,"t":"","omitted":true}]}"#.utf8)
        let result=try JSONDecoder().decode(ScriptureChapter.self,from:good)
        try result.validate(for:Passage(book:0,chapter:1))
        XCTAssertTrue(result.verses[0].contains(2)); XCTAssertEqual(result.verses[0].number,"1–2")
        XCTAssertTrue(result.verses[1].displayText.contains("not in the NLT"))
        let bad=Data(#"{"translation":"NLT","book":0,"chapter":1,"copyright":"Attribution","verses":[{"v":1,"t":""}]}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(ScriptureChapter.self,from:bad).validate(for:Passage(book:0,chapter:1)))
    }
}
