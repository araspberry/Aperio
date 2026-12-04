import Foundation

/// The shape of the canon used by the passage picker: short names for the
/// book grid, the traditional sections, and the ways people type book names.
enum BibleCanon {
    /// Short names for compact tiles, in canonical order (66 books).
    static let shortNames = [
        "Gen","Exod","Lev","Num","Deut","Josh","Judg","Ruth","1 Sam","2 Sam","1 Kgs","2 Kgs","1 Chr","2 Chr","Ezra","Neh","Esth",
        "Job","Ps","Prov","Eccl","Song",
        "Isa","Jer","Lam","Ezek","Dan","Hos","Joel","Amos","Obad","Jonah","Mic","Nah","Hab","Zeph","Hag","Zech","Mal",
        "Matt","Mark","Luke","John","Acts",
        "Rom","1 Cor","2 Cor","Gal","Eph","Phil","Col","1 Thess","2 Thess","1 Tim","2 Tim","Titus","Phlm","Heb","Jas","1 Pet","2 Pet","1 John","2 John","3 John","Jude",
        "Rev"
    ]

    struct Section: Identifiable, Hashable, Sendable {
        let id: String; let title: String; let books: ClosedRange<Int>
    }
    static let sections = [
        Section(id:"law",title:"Law",books:0...4),
        Section(id:"history",title:"History",books:5...16),
        Section(id:"wisdom",title:"Poetry & Wisdom",books:17...21),
        Section(id:"prophets",title:"Prophets",books:22...38),
        Section(id:"gospels",title:"Gospels & Acts",books:39...43),
        Section(id:"letters",title:"Letters",books:44...64),
        Section(id:"revelation",title:"Revelation",books:65...65)
    ]
    static func section(of book: Int) -> Section { sections.first { $0.books.contains(book) } ?? sections[0] }

    /// Other spellings and abbreviations, beyond the full name and short name.
    static let aliases: [Int:[String]] = [
        0:["gn","ge"], 1:["ex","exo"], 2:["lv","le"], 3:["nu","nm"], 4:["dt","deu"], 5:["jos"], 6:["jdg","jg"], 7:["ru","rth"],
        8:["1 sa","1 sm"], 9:["2 sa","2 sm"], 10:["1 ki","1 kings"], 11:["2 ki","2 kings"], 12:["1 ch","1 chron"], 13:["2 ch","2 chron"],
        15:["ne"], 16:["est","es"], 17:["jb"], 18:["psalms","psa","psm","pss","pslm"], 19:["pr","prv","pro"], 20:["ecc","ec","qoh"],
        21:["song of songs","sos","so","canticles"], 22:["is"], 23:["je"], 24:["la"], 25:["eze","ezk"], 26:["da","dn"], 27:["ho"],
        28:["jl"], 29:["am"], 30:["ob"], 31:["jon","jnh"], 32:["mi"], 33:["na"], 34:["hb"], 35:["zep","zp"], 36:["hg"], 37:["zec","zc"], 38:["ml"],
        39:["mt","mat"], 40:["mk","mrk","mr"], 41:["lk","luk"], 42:["jn","jhn","joh"], 43:["ac"], 44:["ro","rm"],
        45:["1 co"], 46:["2 co"], 47:["ga"], 48:["ephes"], 49:["php","pp","philip"], 50:["co"], 51:["1 th","1 thes"], 52:["2 th","2 thes"],
        53:["1 ti","1 tm"], 54:["2 ti","2 tm"], 55:["ti","tit"], 56:["philem","phm","pm"], 57:["he"], 58:["jm","ja"],
        59:["1 pe","1 pt"], 60:["2 pe","2 pt"], 61:["1 jn","1 jo","1 jhn"], 62:["2 jn","2 jo","2 jhn"], 63:["3 jn","3 jo","3 jhn"], 64:["jud","jd"],
        65:["re","rv","revelations","apocalypse"]
    ]
    /// Books people look for most often win a tie ("jo" means John before Job).
    static let popular: Set<Int> = [0,1,18,19,22,39,40,41,42,43,44,45,47,48,49,57,58,65]
}

/// A place in Scripture a typed query could mean. Chapter and verse are nil
/// when the query named only a book.
struct PassageMatch: Hashable, Sendable {
    let book: Int; let chapter: Int?; let verse: Int?
    var passage: Passage { Passage(book:book,chapter:chapter ?? 1,verse:verse ?? 1) }
}

/// Reads what people type into the passage picker: "jn 3 16", "john 3:16",
/// "rom 8", "ps 23", "1 cor 13", "1cor13", "first corinthians 13", "genisis 1".
enum PassageQuery {
    static func matches(_ input: String, books: [BibleBook], limit: Int = 4) -> [PassageMatch] {
        let text = normalize(input)
        guard !text.isEmpty else { return [] }
        let (bookText, numbers) = split(text)
        guard !bookText.isEmpty else { return [] }
        var scored = [(book:Int,score:Int)]()
        for index in books.indices {
            let score = Self.score(bookText,index,books[index].name)
            if score > 0 { scored.append((index,score + (BibleCanon.popular.contains(index) ? 3 : 0))) }
        }
        scored.sort { $0.score != $1.score ? $0.score > $1.score : $0.book < $1.book }
        var results = [PassageMatch]()
        for candidate in scored {
            let chapters = books[candidate.book].chapters
            var chapter = numbers.first, verse = numbers.count > 1 ? numbers[1] : nil
            // One-chapter books read "Jude 3" as verse 3.
            if chapters.count == 1, let only = chapter, verse == nil, only > 1 { verse = only; chapter = 1 }
            if let c = chapter {
                guard c >= 1, c <= chapters.count else { continue }
                if let v = verse, !chapters[c-1].contains(where: { $0.v == v }) { verse = nil }
            }
            results.append(PassageMatch(book:candidate.book,chapter:chapter,verse:chapter == nil ? nil : verse))
            if results.count == limit { break }
        }
        return results
    }

    /// Lowercase, no accents or dots, numbers split from letters, ordinals as digits.
    static func normalize(_ input: String) -> String {
        var text = input.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX"))
            .lowercased()
        for (from,to) in [(".", " "),("–","-"),("—","-"),(",", " ")] { text = text.replacingOccurrences(of:from,with:to) }
        text = text.trimmingCharacters(in:.whitespacesAndNewlines)
        for (word,digit) in [("first ","1 "),("second ","2 "),("third ","3 "),("1st ","1 "),("2nd ","2 "),("3rd ","3 "),("iii ","3 "),("ii ","2 "),("i ","1 ")] where text.hasPrefix(word) {
            text = digit + text.dropFirst(word.count); break
        }
        // "1cor13" → "1 cor 13"; "john3:16" → "john 3:16"
        var spaced = ""
        var previous: Character?
        for character in text {
            if let p = previous, (p.isNumber && character.isLetter) || (p.isLetter && character.isNumber) { spaced.append(" ") }
            spaced.append(character); previous = character
        }
        return spaced.split(whereSeparator:\.isWhitespace).joined(separator:" ")
    }

    /// Splits "1 cor 13 4" into ("1 cor", [13, 4]); a leading 1–3 belongs to the book.
    static func split(_ text: String) -> (String, [Int]) {
        var tokens = text.split(separator:" ").map(String.init)
        var book = [String]()
        if let first = tokens.first, ["1","2","3"].contains(first), tokens.count > 1, tokens[1].first?.isLetter == true {
            book.append(first); tokens.removeFirst()
        }
        while let token = tokens.first, token.first?.isLetter == true { book.append(token); tokens.removeFirst() }
        let numbers = tokens.joined(separator:" ")
            .split { !$0.isNumber }.prefix(2).compactMap { Int($0) }
        return (book.joined(separator:" "), numbers)
    }

    private static func keys(_ index: Int, _ name: String) -> [String] {
        let full = normalize(name)
        var keys = [full, normalize(BibleCanon.shortNames[index])] + (BibleCanon.aliases[index] ?? []).map(normalize)
        keys += keys.map { $0.replacingOccurrences(of:" ",with:"") }
        return Array(Set(keys))
    }

    /// 100 exact, 70–90 prefix, 50 one typo away; 0 no match.
    private static func score(_ typed: String, _ index: Int, _ name: String) -> Int {
        let compact = typed.replacingOccurrences(of:" ",with:"")
        // The leading number must agree: "1 cor" never means 2 Corinthians.
        let typedNumber = typed.first.flatMap { $0.isNumber ? $0 : nil }
        let nameNumber = name.first.flatMap { $0.isNumber ? $0 : nil }
        if typedNumber != nameNumber { return 0 }
        var best = 0
        for key in keys(index,name) {
            let k = key.replacingOccurrences(of:" ",with:"")
            if k == compact { return 100 }
            let letters = compact.drop { $0.isNumber }.count
            if letters >= 1 && k.hasPrefix(compact) && (letters >= 2 || nameNumber != nil) { best = max(best,90 - min(20,k.count - compact.count)) }
            if letters >= 4 && k.count >= 4 {
                if oneEdit(compact,k) { best = max(best,60) }
                else if k.count > compact.count, oneEdit(compact,String(k.prefix(compact.count))) { best = max(best,50) }
                else if letters >= 7, editDistance(compact,k) <= 2 { best = max(best,45) }
            }
        }
        return best
    }

    static func oneEdit(_ a: String, _ b: String) -> Bool { a != b && editDistance(a,b) <= 1 }

    /// Optimal string alignment distance (a swap of neighbours counts once).
    static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }; if y.isEmpty { return x.count }
        var d = Array(repeating:Array(repeating:0,count:y.count+1),count:x.count+1)
        for i in 0...x.count { d[i][0] = i }; for j in 0...y.count { d[0][j] = j }
        for i in 1...x.count {
            for j in 1...y.count {
                let cost = x[i-1] == y[j-1] ? 0 : 1
                d[i][j] = min(d[i-1][j]+1,d[i][j-1]+1,d[i-1][j-1]+cost)
                if i > 1, j > 1, x[i-1] == y[j-2], x[i-2] == y[j-1] { d[i][j] = min(d[i][j],d[i-2][j-2]+1) }
            }
        }
        return d[x.count][y.count]
    }
}
