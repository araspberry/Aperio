import SwiftUI

// MARK: Reading memory

extension PersonalStore {
    private static func key(_ book: Int, _ chapter: Int) -> String { "\(book):\(chapter)" }
    /// Remembers the chapters opened most recently, newest first.
    func recordRecent(_ passage: Passage) {
        guard passage.chapter > 0 else { return }
        update { data in
            var recent = (data.recentPassages ?? []).filter { !($0.book == passage.book && $0.chapter == passage.chapter) }
            recent.insert(Passage(book:passage.book,chapter:passage.chapter,verse:passage.verse),at:0)
            data.recentPassages = Array(recent.prefix(8))
        }
    }
    /// A chapter counts as read once the reader reaches its end, or finishes it in a plan.
    func markRead(_ book: Int, _ chapter: Int) {
        guard chapter > 0, !(data.chaptersRead ?? []).contains(Self.key(book,chapter)) else { return }
        update { data in data.chaptersRead = (data.chaptersRead ?? []) + [Self.key(book,chapter)] }
    }
    var readChapters: Set<String> { Set(data.chaptersRead ?? []) }
    /// Chapters holding a note, highlight or bookmark.
    var markedChapters: Set<String> {
        Set(data.annotations.filter { !$0.note.isEmpty || $0.color != nil || $0.bookmarked }.map { Self.key($0.passage.book,$0.passage.chapter) })
    }
}

// MARK: Picker

/// Go to a passage: type anything, or tap a book and then a chapter.
struct PassagePicker: View {
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var scripture: ReaderScriptureStore
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("picker.alphabetical") private var alphabetical = false
    @State private var query = ""
    @State private var expanded: Int?
    @State private var chooseVerse = false
    @State private var verseChapter: Int?
    @FocusState private var searching: Bool
    private let current: Passage

    init(library: ContentLibrary, passage: Passage, translation: ScriptureTranslation = .bsb) {
        self.library = library
        current = passage
        _expanded = State(initialValue:passage.book)
    }

    var body: some View {
        VStack(spacing:0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment:.leading,spacing:22) {
                        searchField
                        if query.trimmingCharacters(in:.whitespaces).isEmpty {
                            continueRow
                            booksHeader
                            if alphabetical { alphabeticalGrid } else { sectionedGrid }
                        } else {
                            searchResults
                        }
                    }.padding(.horizontal,20).padding(.top,6).padding(.bottom,40)
                }.scrollDismissesKeyboard(.interactively).accessibilityIdentifier("picker.content")
                    .onChange(of:expanded) { _,book in
                        guard let book else { return }
                        DispatchQueue.main.asyncAfter(deadline:.now()+0.05) {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration:0.25)) { proxy.scrollTo("book.\(book)",anchor:.top) }
                        }
                    }
            }
        }.background(Theme.paper.ignoresSafeArea()).foregroundStyle(Theme.ink).tint(Theme.olive)
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment:.center,spacing:12) {
            Text("Go to").font(Theme.serif(28)).accessibilityAddTraits(.isHeader)
            Spacer()
            translationSwitch
            Button { dismiss() } label: {
                Image(systemName:"xmark").font(.subheadline.weight(.semibold)).frame(width:40,height:40)
                    .background(Theme.card.opacity(0.8),in:Circle())
            }.buttonStyle(.plain).foregroundStyle(Theme.muted)
                .accessibilityLabel("Close passage picker").accessibilityIdentifier("picker.close")
        }.padding(.horizontal,20).padding(.top,22).padding(.bottom,10)
    }

    /// BSB / NLT, small, in the corner. The change applies right away.
    private var translationSwitch: some View {
        HStack(spacing:2) {
            ForEach(ScriptureTranslation.allCases) { option in
                let on = scripture.translation == option
                Button { scripture.select(option) } label: {
                    Text(option.rawValue).font(.caption.weight(.bold)).tracking(0.6)
                        .padding(.horizontal,11).frame(minHeight:32)
                        .foregroundStyle(on ? (Theme.isNight ? Theme.paper : Color.white) : Theme.muted)
                        .background { if on { Capsule().fill(Theme.olive) } }
                        .contentShape(Capsule())
                }.buttonStyle(.plain)
                    .accessibilityLabel(option.title).accessibilityHint(option.availability)
                    .accessibilityAddTraits(on ? [.isSelected,.isButton] : .isButton)
                    .accessibilityIdentifier("picker.translation.\(option.rawValue)")
            }
        }.padding(3).background(Theme.card.opacity(0.8),in:Capsule())
            .overlay { Capsule().strokeBorder(Theme.line,lineWidth:0.5) }
            .accessibilityElement(children:.contain).accessibilityIdentifier("picker.translation")
    }

    // MARK: Type anything

    private var searchField: some View {
        HStack(spacing:10) {
            Image(systemName:"magnifyingglass").foregroundStyle(Theme.muted)
            TextField("",text:$query,prompt:Text("Try “jn 3 16”, “ps 23” or “1 cor 13”").foregroundStyle(Theme.muted))
                .focused($searching).autocorrectionDisabled().textInputAutocapitalization(.never)
                .submitLabel(.go).onSubmit { if let first = matches.first { open(first) } }
                .accessibilityLabel("Type a book or reference").accessibilityIdentifier("picker.search")
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName:"xmark.circle.fill").foregroundStyle(Theme.muted) }
                    .buttonStyle(.plain).accessibilityLabel("Clear")
            }
        }.padding(.horizontal,16).frame(minHeight:52)
            .background(Theme.card.opacity(0.9),in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(searching ? Theme.olive.opacity(0.5) : Theme.line,lineWidth:searching ? 1.2 : 0.75) }
    }

    private var matches: [PassageMatch] { PassageQuery.matches(query,books:library.books) }

    @ViewBuilder private var searchResults: some View {
        let found = matches
        if let best = found.first {
            Button { open(best) } label: {
                HStack(alignment:.center,spacing:14) {
                    VStack(alignment:.leading,spacing:6) {
                        Eyebrow(text:best.chapter == nil ? "Book" : "Go to")
                        Text(label(best)).font(Theme.serif(30)).tracking(-0.6).foregroundStyle(Theme.ink)
                        if let preview = preview(best) {
                            Text(preview).font(Theme.serif(16)).foregroundStyle(Theme.muted).lineLimit(2)
                        }
                    }
                    Spacer(minLength:8)
                    Image(systemName:best.chapter == nil ? "square.grid.2x2" : "arrow.right").font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.isNight ? Theme.paper : Color.white)
                        .frame(width:48,height:48).background(Theme.olive,in:Circle())
                }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Theme.sage.opacity(Theme.isNight ? 0.16 : 0.22),in:RoundedRectangle(cornerRadius:20))
                    .overlay { RoundedRectangle(cornerRadius:20).strokeBorder(Theme.olive.opacity(0.25),lineWidth:0.75) }
            }.buttonStyle(.plain)
                .accessibilityLabel("Go to \(label(best))").accessibilityIdentifier("picker.best")
            if found.count > 1 {
                VStack(alignment:.leading,spacing:8) {
                    Eyebrow(text:"Or")
                    ForEach(found.dropFirst(),id:\.self) { match in
                        Button { open(match) } label: {
                            HStack { Text(label(match)).font(.body.weight(.semibold)); Spacer(); Image(systemName:"chevron.right").font(.caption).foregroundStyle(Theme.muted) }
                                .frame(minHeight:48).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("picker.match.\(match.book)")
                        Divider().overlay(Theme.line)
                    }
                }
            }
        } else {
            VStack(alignment:.leading,spacing:12) {
                Text("No book by that name.").font(Theme.serif(22))
                Text("Looking for words or a topic instead?").font(.subheadline).foregroundStyle(Theme.muted)
                Button { searchScripture(query) } label: {
                    Label("Search Scripture for “\(query)”",systemImage:"text.magnifyingglass").font(.body.weight(.semibold))
                        .frame(maxWidth:.infinity,minHeight:50,alignment:.leading).padding(.horizontal,16)
                        .background(Theme.card.opacity(0.9),in:RoundedRectangle(cornerRadius:14))
                }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("picker.searchScripture")
                ForEach(["Peace when anxious","Love is patient","Works tested by fire"],id:\.self) { topic in
                    Button { searchScripture(topic) } label: {
                        Label(topic,systemImage:"sparkle.magnifyingglass").font(.subheadline).frame(minHeight:44,alignment:.leading)
                    }.buttonStyle(.plain).foregroundStyle(Theme.olive)
                }
            }
        }
    }

    // MARK: Pick up where you left off

    private struct Shortcut: Identifiable { let id: String; let title: String; let detail: String; let icon: String; let passage: Passage }
    private var shortcuts: [Shortcut] {
        var items = [Shortcut]()
        if let plan = personal.activePlans(library).first ?? personal.data.activePlan.flatMap({ library.plan($0) }) {
            let status = personal.status(plan)
            if let next = status.next, let reading = plan.days[next].readings.first, let passage = library.passage(reading) {
                items.append(Shortcut(id:"plan",title:plan.days[next].reference,detail:"Today’s plan",icon:"leaf",passage:passage))
            }
        }
        for passage in personal.data.recentPassages ?? [] where items.count < 5 {
            guard library.valid(passage), !items.contains(where: { $0.passage.book == passage.book && $0.passage.chapter == passage.chapter }) else { continue }
            items.append(Shortcut(id:"recent.\(items.count)",title:library.name(Passage(book:passage.book,chapter:passage.chapter)),
                                  detail:passage.book == current.book && passage.chapter == current.chapter ? "Reading now" : "Recent",
                                  icon:"clock.arrow.circlepath",passage:passage))
        }
        return items
    }

    @ViewBuilder private var continueRow: some View {
        let items = shortcuts
        if !items.isEmpty {
            VStack(alignment:.leading,spacing:10) {
                Eyebrow(text:"Pick up where you left off")
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:10) {
                        ForEach(items) { item in
                            Button { open(item.passage) } label: {
                                HStack(spacing:9) {
                                    Image(systemName:item.icon).font(.subheadline).foregroundStyle(Theme.olive)
                                    VStack(alignment:.leading,spacing:1) {
                                        Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                        Text(item.detail).font(.caption2).foregroundStyle(Theme.muted)
                                    }
                                }.padding(.horizontal,14).frame(minHeight:50)
                                    .background(item.id == "plan" ? Theme.sage.opacity(Theme.isNight ? 0.18 : 0.28) : Theme.card.opacity(0.9),in:Capsule())
                                    .overlay { Capsule().strokeBorder(Theme.line,lineWidth:0.5) }
                            }.buttonStyle(.plain)
                                .accessibilityLabel("\(item.detail), \(item.title)").accessibilityIdentifier("picker.\(item.id)")
                        }
                    }.padding(.vertical,1)
                }.scrollClipDisabled()
            }
        }
    }

    // MARK: Books

    private var booksHeader: some View {
        HStack {
            Eyebrow(text:"Books")
            Spacer()
            Picker("Order",selection:$alphabetical) {
                Text("Bible order").tag(false)
                Text("A–Z").tag(true)
            }.pickerStyle(.segmented).fixedSize().accessibilityIdentifier("picker.order")
        }
    }

    private var columns: Int {
        typeSize.isAccessibilitySize ? 2 : typeSize >= .xxLarge ? 3 : 4
    }

    private var sectionedGrid: some View {
        VStack(alignment:.leading,spacing:20) {
            ForEach(BibleCanon.sections) { section in
                VStack(alignment:.leading,spacing:10) {
                    HStack(spacing:8) {
                        Circle().fill(tint(section)).frame(width:8,height:8)
                        Text(section.title).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                        if section.books.lowerBound == 39 || section.books.lowerBound == 0 {
                            Text(section.books.lowerBound == 0 ? "· Old Testament" : "· New Testament").font(.caption).foregroundStyle(Theme.muted.opacity(0.7))
                        }
                    }.accessibilityElement(children:.combine).accessibilityAddTraits(.isHeader)
                    grid(Array(section.books))
                }
            }
        }
    }

    private var alphabeticalGrid: some View {
        grid(library.books.indices.sorted { library.books[$0].name.replacingOccurrences(of:#"^\d "#,with:"",options:.regularExpression)
            .localizedCompare(library.books[$1].name.replacingOccurrences(of:#"^\d "#,with:"",options:.regularExpression)) == .orderedAscending })
    }

    /// Rows of book tiles; the open book's chapters unfold right under its row.
    private func grid(_ books: [Int]) -> some View {
        let rows = stride(from:0,to:books.count,by:columns).map { Array(books[$0..<min($0+columns,books.count)]) }
        return VStack(spacing:8) {
            ForEach(rows,id:\.self) { row in
                HStack(spacing:8) {
                    ForEach(row,id:\.self) { book in bookTile(book) }
                    ForEach(0..<(columns-row.count),id:\.self) { _ in Color.clear.frame(maxWidth:.infinity,minHeight:1) }
                }
                if let open = expanded, row.contains(open) {
                    chapterPanel(open).transition(.opacity.combined(with:.move(edge:.top)))
                }
            }
        }
    }

    private func bookTile(_ book: Int) -> some View {
        let total = library.books[book].chapters.count
        let read = (1...total).filter { personal.readChapters.contains("\(book):\($0)") }.count
        let open = expanded == book
        let section = BibleCanon.section(of:book)
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.86)) {
                expanded = open ? nil : book; verseChapter = nil
            }
        } label: {
            VStack(spacing:3) {
                Text(BibleCanon.shortNames[book]).font(.subheadline.weight(open ? .bold : .semibold)).lineLimit(1).minimumScaleFactor(0.7)
                ZStack {
                    if read == total { Image(systemName:"checkmark").font(.system(size:9,weight:.bold)).foregroundStyle(Theme.olive) }
                    else if read > 0 {
                        Capsule().fill(Theme.line).frame(width:22,height:3)
                            .overlay(alignment:.leading) { Capsule().fill(Theme.olive.opacity(0.7)).frame(width:max(3,22*Double(read)/Double(total)),height:3) }
                    } else { Color.clear.frame(height:3) }
                }.frame(height:10)
            }.frame(maxWidth:.infinity,minHeight:54)
                .foregroundStyle(open ? (Theme.isNight ? Theme.paper : Color.white) : Theme.ink)
                .background(open ? AnyShapeStyle(Theme.olive) : AnyShapeStyle(tint(section)),in:RoundedRectangle(cornerRadius:12))
                .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(book == current.book && !open ? Theme.olive.opacity(0.55) : Theme.line.opacity(0.6),lineWidth:book == current.book && !open ? 1.2 : 0.5) }
                .contentShape(RoundedRectangle(cornerRadius:12))
        }.buttonStyle(.plain).id("book.\(book)")
            .accessibilityLabel(library.books[book].name)
            .accessibilityValue("\(total) \(total == 1 ? "chapter" : "chapters")" + (read == total ? ", all read" : read > 0 ? ", \(read) read" : ""))
            .accessibilityHint(open ? "Hides chapters" : "Shows chapters")
            .accessibilityAddTraits(open ? [.isSelected,.isButton] : .isButton)
            .accessibilityIdentifier("picker.book.\(book)")
    }

    // MARK: Chapters

    private func chapterPanel(_ book: Int) -> some View {
        let total = library.books[book].chapters.count
        let read = personal.readChapters, marked = personal.markedChapters
        return VStack(alignment:.leading,spacing:14) {
            HStack(alignment:.center) {
                Text(library.books[book].name).font(Theme.serif(24)).accessibilityAddTraits(.isHeader)
                Spacer()
                Toggle(isOn:$chooseVerse.animation(reduceMotion ? nil : .easeInOut(duration:0.2))) {
                    Text("Pick a verse").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                }.toggleStyle(.switch).controlSize(.mini).fixedSize().tint(Theme.olive)
                    .accessibilityIdentifier("picker.verseToggle")
            }
            if let chapter = verseChapter, chooseVerse {
                verseGrid(book,chapter)
            } else {
                LazyVGrid(columns:[GridItem(.adaptive(minimum:typeSize.isAccessibilitySize ? 76 : 50),spacing:8)],spacing:8) {
                    ForEach(1...total,id:\.self) { chapter in
                        let key = "\(book):\(chapter)"
                        let isRead = read.contains(key), here = book == current.book && chapter == current.chapter
                        Button {
                            if chooseVerse { withAnimation(reduceMotion ? nil : .easeInOut(duration:0.2)) { verseChapter = chapter } }
                            else { open(Passage(book:book,chapter:chapter)) }
                        } label: {
                            Text("\(chapter)").font(.subheadline.weight(here ? .bold : .regular)).monospacedDigit()
                                .frame(maxWidth:.infinity,minHeight:46)
                                .foregroundStyle(here ? (Theme.isNight ? Theme.paper : Color.white) : Theme.ink)
                                .background(here ? AnyShapeStyle(Theme.olive) : isRead ? AnyShapeStyle(Theme.sage.opacity(Theme.isNight ? 0.24 : 0.38)) : AnyShapeStyle(Theme.paper),
                                            in:RoundedRectangle(cornerRadius:10))
                                .overlay { RoundedRectangle(cornerRadius:10).strokeBorder(Theme.line.opacity(isRead || here ? 0 : 0.8),lineWidth:0.5) }
                                .overlay(alignment:.topTrailing) {
                                    if marked.contains(key) { Circle().fill(here ? Color.white : Theme.olive).frame(width:5,height:5).padding(6) }
                                }
                        }.buttonStyle(.plain)
                            .accessibilityLabel("Chapter \(chapter)")
                            .accessibilityValue([here ? "reading now" : nil,isRead ? "read" : nil,marked.contains(key) ? "has notes or highlights" : nil].compactMap { $0 }.joined(separator:", "))
                            .accessibilityIdentifier("picker.chapter.\(chapter)")
                    }
                }
                Button { open(Passage(book:book,chapter:0)) } label: {
                    Label("Introduction to \(library.books[book].name)",systemImage:"text.book.closed").font(.subheadline.weight(.semibold))
                        .frame(minHeight:44)
                }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("picker.introduction")
            }
        }.padding(16)
            .background(Theme.card.opacity(Theme.isNight ? 0.6 : 0.85),in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:0.5) }
            .padding(.vertical,4)
    }

    private func verseGrid(_ book: Int, _ chapter: Int) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Button { withAnimation(reduceMotion ? nil : .easeInOut(duration:0.2)) { verseChapter = nil } } label: {
                Label("Chapter \(chapter)",systemImage:"chevron.left").font(.subheadline.weight(.semibold)).frame(minHeight:40)
            }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityLabel("Back to chapters")
            LazyVGrid(columns:[GridItem(.adaptive(minimum:typeSize.isAccessibilitySize ? 76 : 50),spacing:8)],spacing:8) {
                ForEach(library.verses(Passage(book:book,chapter:chapter))) { verse in
                    Button { open(Passage(book:book,chapter:chapter,verse:verse.v)) } label: {
                        Text("\(verse.v)").font(.subheadline).monospacedDigit().frame(maxWidth:.infinity,minHeight:46)
                            .background(Theme.paper,in:RoundedRectangle(cornerRadius:10))
                            .overlay { RoundedRectangle(cornerRadius:10).strokeBorder(Theme.line.opacity(0.8),lineWidth:0.5) }
                    }.buttonStyle(.plain).accessibilityLabel("Verse \(verse.v)").accessibilityIdentifier("picker.verse.\(verse.v)")
                }
            }
        }
    }

    // MARK: Helpers

    private func tint(_ section: BibleCanon.Section) -> Color {
        let hex: UInt32 = switch section.id {
        case "law": 0xC9A66B; case "history": 0xB98A6E; case "wisdom": 0x8FA37A; case "prophets": 0x7F93A8
        case "gospels": 0x7E9B62; case "letters": 0x8E8AA6; default: 0xA77F8F
        }
        return Color(hex:hex).opacity(Theme.isNight ? 0.22 : 0.28)
    }
    private func label(_ match: PassageMatch) -> String {
        let name = library.books[match.book].name
        guard let chapter = match.chapter else { return name }
        return "\(name) \(chapter)" + (match.verse.map { ":\($0)" } ?? "")
    }
    private func preview(_ match: PassageMatch) -> String? {
        guard match.chapter != nil else { return "\(library.books[match.book].chapters.count) chapters" }
        let verses = library.verses(match.passage)
        return (verses.first { $0.v == (match.verse ?? 1) } ?? verses.first)?.t
    }
    private func open(_ match: PassageMatch) {
        if match.chapter == nil {
            query = ""; searching = false
            withAnimation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.86)) { expanded = match.book }
        } else { open(match.passage) }
    }
    private func open(_ passage: Passage) {
        personal.update { $0.activeJourney = nil }
        navigation.read(passage)
        dismiss()
    }
    private func searchScripture(_ text: String) {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline:.now()+0.45) { navigation.searchRequest = text }
    }
}
