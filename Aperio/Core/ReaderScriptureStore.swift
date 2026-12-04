import Foundation
import Combine

enum ScriptureTranslation: String, Codable, CaseIterable, Identifiable {
    case bsb = "BSB", nlt = "NLT"
    var id: String { rawValue }
    var title: String { self == .bsb ? "Berean Standard Bible" : "New Living Translation" }
    var availability: String { self == .bsb ? "Available offline" : "Internet connection required" }
    var copyright: String {
        self == .bsb ? "Berean Standard Bible · Public domain" : "Scripture quotations marked NLT are taken from the Holy Bible, New Living Translation, copyright © 1996, 2004, 2015 by Tyndale House Foundation. Used by permission of Tyndale House Publishers, Carol Stream, Illinois 60188. All rights reserved."
    }
}

struct ScriptureChapter: Decodable {
    let translation: ScriptureTranslation
    let book: Int; let chapter: Int; let verses: [Verse]; let copyright: String
    func validate(for passage:Passage) throws {
        guard translation == .nlt, book == passage.book, chapter == passage.chapter,
              verses.first?.v == 1, verses.contains(where:{!$0.t.isEmpty}), !copyright.isEmpty else { throw URLError(.cannotParseResponse) }
        var last = 0
        for verse in verses {
            guard verse.v > last, (verse.end ?? verse.v) >= verse.v, (verse.end ?? verse.v) <= 176,
                  (verse.omitted == true ? verse.t.isEmpty : !verse.t.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) else { throw URLError(.cannotParseResponse) }
            last = verse.end ?? verse.v
        }
    }
}

/// One online chapter in memory. No publisher credential or downloaded NLT text
/// is stored on disk or included in a personal-data backup.
@MainActor final class ReaderScriptureStore: ObservableObject {
    @Published private(set) var translation: ScriptureTranslation
    @Published private(set) var chapter: ScriptureChapter?
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    private let preferenceURL: URL
    private let baseURL: URL
    private let session: URLSession
    private var requestID = UUID()
    init(directory:URL? = nil, baseURL:URL = URL(string:"https://aperiobible.com")!, session:URLSession? = nil) {
        let directory = directory ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Aperio")
        preferenceURL = directory.appendingPathComponent("translation.json")
        translation = (try? JSONDecoder().decode(ScriptureTranslation.self,from:Data(contentsOf:preferenceURL))) ?? .bsb
        self.baseURL = baseURL
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil; configuration.httpCookieStorage = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 25
        self.session = session ?? URLSession(configuration:configuration)
    }
    func select(_ value:ScriptureTranslation) {
        guard value != translation else { return }
        requestID = UUID(); chapter = nil; loading = false; error = nil
        translation = value
        do {
            try FileManager.default.createDirectory(at:preferenceURL.deletingLastPathComponent(),withIntermediateDirectories:true)
            try JSONEncoder().encode(value).write(to:preferenceURL,options:.atomic)
        } catch { /* A preference-write failure must not block reading. */ }
    }
    func key(_ passage:Passage) -> String { "\(translation.rawValue):\(passage.book):\(passage.chapter)" }
    func verses(_ passage:Passage,library:ContentLibrary) -> [Verse] {
        if translation == .bsb { return library.verses(passage) }
        guard chapter?.book == passage.book, chapter?.chapter == passage.chapter else { return [] }
        return chapter?.verses ?? []
    }
    func load(_ passage:Passage,force:Bool = false) async {
        let id = UUID(); requestID = id
        guard translation == .nlt, passage.chapter > 0 else { chapter = nil; error = nil; loading = false; return }
        if !force, chapter?.book == passage.book, chapter?.chapter == passage.chapter { return }
        chapter = nil; error = nil; loading = true
        var components = URLComponents(url:baseURL.appendingPathComponent("api/scripture/chapter"),resolvingAgainstBaseURL:false)!
        components.queryItems = [URLQueryItem(name:"translation",value:"NLT"),URLQueryItem(name:"book",value:String(passage.book)),URLQueryItem(name:"chapter",value:String(passage.chapter))]
        var request = URLRequest(url:components.url!); request.setValue("application/json",forHTTPHeaderField:"Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data,response) = try await session.data(for:request)
            guard requestID == id, !Task.isCancelled else { return }
            guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
            if response.statusCode == 429 {
                error = "NLT has reached its request limit. Please try later, or choose BSB to read offline."; loading = false; return
            }
            guard response.statusCode == 200, data.count < 500_000 else { throw URLError(.badServerResponse) }
            let result = try JSONDecoder().decode(ScriptureChapter.self,from:data)
            try result.validate(for:passage)
            chapter = result; loading = false
        } catch {
            guard requestID == id else { return }
            loading = false
            if Task.isCancelled { return }
            self.error = "NLT couldn’t be loaded. Check your connection and try again, or choose BSB to read offline."
        }
    }
    func share(_ verse:Verse,passage:Passage,library:ContentLibrary) -> String {
        let book = library.books[passage.book].name.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? ""
        let link = translation == .nlt ? "https://www.biblegateway.com/passage/?search=\(book)%20\(passage.chapter)%3A\(verse.number)&version=NLT" : "https://aperiobible.com/#\(book)/\(passage.chapter)/\(verse.v)"
        return "\(verse.t)\n\(library.name(Passage(book:passage.book,chapter:passage.chapter))):\(verse.number) · \(translation.rawValue)\n\(link)\n\(translation.copyright)"
    }
}
