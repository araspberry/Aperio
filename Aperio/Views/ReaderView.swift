import SwiftUI

struct ReaderView: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picker = false
    @State private var editPassage: Passage?
    @State private var focus = false
    @State private var studyFraction: CGFloat?
    @ScaledMetric(relativeTo:.caption) private var verseNumberWidth: CGFloat = 28
    private var passage: Passage { navigation.passage }
    private var journey: Journey? { library.home.journeys.first { $0.id == personal.data.activeJourney } }
    var body: some View {
        VStack(spacing:0) {
            Button { picker = true } label: {
                HStack(spacing:12) {
                    Text(library.name(passage,verse:true)).font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Text("BSB").font(.caption2.weight(.medium)).tracking(1).foregroundStyle(Theme.muted)
                    Image(systemName:"chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                }.padding(.horizontal,20).frame(minHeight:48)
                    .foregroundStyle(Theme.ink).background(Theme.paper,in:Capsule())
                    .overlay { Capsule().strokeBorder(Theme.line.opacity(0.7),lineWidth:0.75) }
                    .shadow(color:Theme.graphite.opacity(0.05),radius:8,y:2)
            }.buttonStyle(.plain).padding(.horizontal,20).padding(.vertical,10)
                .accessibilityLabel("Choose passage, \(library.name(passage,verse:true))")
                .accessibilityHint("Choose a book, chapter, and verse")
                .accessibilityIdentifier("reader.passagePicker")
            GeometryReader { geometry in
            let halfFraction = min(1,(geometry.frame(in:.global).maxY + geometry.safeAreaInsets.bottom)/2/max(1,geometry.size.height))
            ZStack(alignment:.bottomTrailing) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment:.leading,spacing:22) {
                            if passage.chapter == 0 { introduction.id(0) }
                            else {
                                HStack { Eyebrow(text:"Berean Standard Bible"); Spacer(); Button { focus.toggle() } label:{ Image(systemName:focus ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right").frame(width:44,height:44) }.accessibilityLabel("Toggle focus") }
                                Text(library.books[passage.book].name).font(Theme.serif(39)).tracking(-1)
                                Text("Chapter \(passage.chapter)").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                                ForEach(library.verses(passage)) { verse in
                                    let p = Passage(book:passage.book,chapter:passage.chapter,verse:verse.v)
                                    let annotation = personal.annotation(p)
                                    Button {
                                        if navigation.study { navigation.selectedVerse = verse.v }
                                        else { editPassage = p }
                                    } label: {
                                        HStack(alignment:.firstTextBaseline,spacing:12) {
                                            Text("\(verse.v)").font(.caption).monospacedDigit().foregroundStyle(Theme.olive)
                                                .lineLimit(1).fixedSize(horizontal:true,vertical:false).frame(minWidth:verseNumberWidth,alignment:.trailing).layoutPriority(1)
                                                .accessibilityIdentifier("verse.number.\(verse.v)")
                                            Text(verse.t).font(Theme.serif(personal.data.fontSize)).lineSpacing(9).frame(maxWidth:.infinity,alignment:.leading)
                                            if !annotation.note.isEmpty { Image(systemName:"note.text").font(.caption).foregroundStyle(Theme.olive) }
                                        }.padding(.vertical,8).padding(.horizontal,6).background(highlight(annotation.color),in:RoundedRectangle(cornerRadius:8))
                                    }.buttonStyle(.plain).id(verse.v).accessibilityIdentifier("verse.\(verse.v)")
                                        .contextMenu {
                                            Button("Study verse",systemImage:"books.vertical") { navigation.selectedVerse = verse.v; navigation.study = true }
                                            Button("Highlight & note",systemImage:"highlighter") { editPassage = p }
                                            ShareLink(item:"\(verse.t)\n\(library.name(p,verse:true)) · BSB\nhttps://aperiobible.com/#\(library.books[p.book].name.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? "")/\(p.chapter)/\(p.verse)")
                                        }
                                }
                                if let journey { journeyControl(journey) }
                                else {
                                    HStack {
                                        Button { previous() } label:{ Label("Previous",systemImage:"chevron.left") }.disabled(passage.chapter == 1 && passage.book == 0)
                                        Spacer()
                                        Button { next() } label:{ Label("Next",systemImage:"chevron.right") }.disabled(passage.book == 65 && passage.chapter == library.books[65].chapters.count)
                                    }.font(.subheadline.weight(.semibold)).padding(.top,28)
                                }
                                Text("Berean Standard Bible · Public domain").font(.caption2).foregroundStyle(Theme.muted).padding(.top,16)
                            }
                        }.padding(.horizontal,23).padding(.bottom,journey == nil ? 120 : 220)
                    }.onChange(of:passage) { _,new in proxy.scrollTo(new.chapter == 0 ? 0 : new.verse,anchor:.top) }.onAppear { proxy.scrollTo(passage.chapter == 0 ? 0 : passage.verse,anchor:.top) }
                }.allowsHitTesting(!navigation.study || (studyFraction ?? halfFraction) < 0.98).accessibilityHidden(navigation.study && (studyFraction ?? halfFraction) >= 0.98)
                if passage.chapter > 0 && !focus && !navigation.study {
                    Button { navigation.study = true } label: {
                        HStack(spacing:12) {
                            ZStack {
                                Image(systemName:"book.pages.fill").font(.system(size:25,weight:.light)).foregroundStyle(Theme.olive)
                                Rectangle().fill(Theme.ribbon).frame(width:3,height:10).offset(x:6,y:15)
                            }.frame(width:32,height:38)
                            Text("Study Center").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Image(systemName:"chevron.up").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                        }.padding(.horizontal,18).frame(height:54).background(Theme.paper,in:Capsule())
                            .overlay { Capsule().strokeBorder(Theme.line,lineWidth:0.75) }
                            .shadow(color:Theme.graphite.opacity(0.12),radius:12,y:4)
                    }.buttonStyle(.plain).frame(maxWidth:.infinity,alignment:.center).padding(.trailing,64).padding(.bottom,13)
                        .accessibilityLabel("Open Study Center").accessibilityIdentifier("reader.study")
                }
                if let journey, !navigation.study, passage.chapter > 0 {
                    journeyControl(journey).padding(14).background(Theme.graphite,in:RoundedRectangle(cornerRadius:16)).foregroundStyle(Theme.paper).padding(.horizontal,20).padding(.bottom,88)
                }
                if navigation.study {
                    ResizableStudyCenter(library:library,availableHeight:geometry.size.height,halfFraction:halfFraction,fraction:Binding(get:{ studyFraction ?? halfFraction },set:{ studyFraction = $0 }))
                        .transition(.move(edge:.bottom)).zIndex(2)
                }
            }.frame(width:geometry.size.width,height:geometry.size.height)
            }
        }.animation(reduceMotion ? nil : .easeInOut(duration:0.32),value:navigation.study)
            .onChange(of:navigation.study) { _,open in if !open { studyFraction = nil } }
            .sheet(isPresented:$picker) {
                PassagePicker(library:library,passage:passage).environmentObject(navigation)
                    .presentationDetents([.large]).presentationDragIndicator(.visible).presentationCornerRadius(28)
            }
            .sheet(item:$editPassage) { p in AnnotationEditor(passage:p,library:library).environmentObject(navigation) }
    }
    @ViewBuilder private var introduction: some View {
        if let intro = try? library.introduction(passage.book) {
            Eyebrow(text:"An introduction to \(library.books[passage.book].name)")
            Text(intro.title).font(Theme.serif(36)).tracking(-0.8)
            Text(intro.subtitle).font(.title3).foregroundStyle(Theme.muted)
            VStack(alignment:.leading,spacing:10) { Eyebrow(text:"In the biblical story"); Text(intro.timeline.dateLabel).font(Theme.serif(22)); Text(intro.timeline.context).font(.subheadline); Text(intro.timeline.note).font(.caption).foregroundStyle(Theme.muted) }.padding(20).background(Theme.sage.opacity(0.25),in:RoundedRectangle(cornerRadius:16))
            ForEach(intro.sections.indices,id:\.self) { i in Text(intro.sections[i].title).font(Theme.serif(25)); ForEach(intro.sections[i].paragraphs,id:\.self) { ReadingText(text:$0) } }
            Text("The shape of the book").font(Theme.serif(26))
            ForEach(intro.outline.indices,id:\.self) { i in
                Button { navigation.read(Passage(book:passage.book,chapter:intro.outline[i].startChapter)) } label: { VStack(alignment:.leading,spacing:8) { Text(intro.outline[i].label).font(.headline); Text("Chapters \(intro.outline[i].startChapter)–\(intro.outline[i].endChapter)").font(.caption); Text(intro.outline[i].description).font(.subheadline).foregroundStyle(Theme.muted) }.frame(maxWidth:.infinity,alignment:.leading).padding(18).background(.white,in:RoundedRectangle(cornerRadius:12)) }.buttonStyle(.plain)
            }
            Button("Begin chapter one") { navigation.read(Passage(book:passage.book,chapter:1)) }.buttonStyle(AperioButton())
        } else { EmptyState(title:"Introduction unavailable",detail:"You can still begin reading this book.",icon:"book"); Button("Begin chapter one") { navigation.read(Passage(book:passage.book,chapter:1)) }.buttonStyle(AperioButton()) }
    }
    func journeyControl(_ journey:Journey) -> some View {
        let index = min(personal.data.journeyProgress[journey.id] ?? 0,journey.steps.count-1)
        return HStack(spacing:12) {
            VStack(alignment:.leading,spacing:3) { Text(journey.title).font(.caption.weight(.bold)).lineLimit(1); Text("Reading \(index+1) of \(journey.steps.count)").font(.caption2).opacity(0.75) }
            Spacer()
            Button(index+1 == journey.steps.count ? "Finish thread" : "Read & continue") {
                personal.update { $0.journeyProgress[journey.id] = index+1 }
                if index+1 < journey.steps.count { let step = journey.steps[index+1]; if let p = library.passage(book:step.book,chapter:step.chapter,verse:step.verse) { navigation.read(p) } }
                else { personal.update { $0.activeJourney = nil }; navigation.tab = 0 }
            }.font(.caption.weight(.bold)).padding(12).background(Theme.sage,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(Theme.graphite)
            Button { personal.update { $0.activeJourney = nil } } label:{ Image(systemName:"xmark").frame(width:30,height:44) }.accessibilityLabel("Leave thread")
        }
    }
    func next() { if passage.chapter < library.books[passage.book].chapters.count { navigation.read(Passage(book:passage.book,chapter:passage.chapter+1)) } else if passage.book < 65 { navigation.read(Passage(book:passage.book+1,chapter:0)) } }
    func previous() { if passage.chapter > 1 { navigation.read(Passage(book:passage.book,chapter:passage.chapter-1)) } else if passage.book > 0 { navigation.read(Passage(book:passage.book-1,chapter:library.books[passage.book-1].chapters.count)) } }
}
func highlight(_ color: String?) -> Color {
    switch color { case "olive":Theme.sage.opacity(0.65); case "gold":Color(hex:0xF2DB91).opacity(0.55); case "rose":Color(hex:0xEABFBE).opacity(0.55); case "blue":Color(hex:0xB8D6E3).opacity(0.55); default:.clear }
}
/// A staged selection: browsing never changes the reader until Read is tapped.
struct PassagePicker: View {
    private enum Section: String { case books, chapters, verses }
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var section: Section = .books
    @State private var book: Int
    @State private var chapter: Int
    @State private var verse: Int
    init(library:ContentLibrary,passage:Passage) {
        self.library = library
        _book = State(initialValue:passage.book)
        _chapter = State(initialValue:passage.chapter)
        _verse = State(initialValue:passage.verse)
    }
    private var selection: Passage { Passage(book:book,chapter:chapter,verse:verse) }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("Find a passage.").font(Theme.serif(27))
                Spacer()
                Button { dismiss() } label: { Image(systemName:"xmark").frame(width:44,height:44) }
                    .accessibilityLabel("Close passage picker").accessibilityIdentifier("picker.close")
            }.padding(.horizontal,22).padding(.top,24).padding(.bottom,12)
            HStack(spacing:8) {
                control("Book",value:library.books[book].name,target:.books).frame(maxWidth:.infinity)
                control("Chapter",value:chapter == 0 ? "Intro" : "\(chapter)",target:.chapters).frame(maxWidth:.infinity)
                control("Verse",value:chapter == 0 ? "—" : "\(verse)",target:.verses).frame(maxWidth:.infinity)
                    .disabled(chapter == 0).opacity(chapter == 0 ? 0.45 : 1)
            }.padding(.horizontal,22).padding(.bottom,18)
            Divider().overlay(Theme.line)
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    switch section {
                    case .books: books
                    case .chapters: chapters
                    case .verses: verses
                    }
                }.padding(22).frame(maxWidth:.infinity,alignment:.leading)
            }.id(section).accessibilityIdentifier("picker.content").scrollDismissesKeyboard(.interactively)
            VStack(spacing:0) {
                Divider().overlay(Theme.line)
                Button { open() } label: {
                    HStack {
                        Text("Read \(library.name(selection,verse:true))").lineLimit(1).minimumScaleFactor(0.7)
                        Spacer(minLength:8)
                        Image(systemName:"arrow.right")
                    }.frame(maxWidth:.infinity)
                }.buttonStyle(AperioButton()).padding(18).accessibilityIdentifier("picker.read")
            }.background(Theme.paper)
        }.background(Theme.paper).foregroundStyle(Theme.ink).tint(Theme.olive)
    }
    private func control(_ title:String,value:String,target:Section) -> some View {
        Button { section = target } label: {
            VStack(alignment:.leading,spacing:6) {
                Text(title.uppercased()).font(.system(size:10,weight:.semibold)).tracking(1.2).foregroundStyle(Theme.muted)
                HStack(spacing:4) {
                    Text(value).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.65)
                    Spacer(minLength:0)
                    Image(systemName:"chevron.down").font(.system(size:9,weight:.semibold))
                }.foregroundStyle(Theme.olive)
            }.padding(12).frame(maxWidth:.infinity,minHeight:70,alignment:.leading)
                .background(section == target ? Theme.sage.opacity(0.32) : Theme.paper,in:RoundedRectangle(cornerRadius:13))
                .overlay { RoundedRectangle(cornerRadius:13).strokeBorder(section == target ? Theme.olive.opacity(0.45) : Theme.line,lineWidth:0.75) }
        }.buttonStyle(.plain).accessibilityLabel("\(title), \(value)")
            .accessibilityIdentifier("picker.\(target.rawValue)").accessibilityAddTraits(section == target ? .isSelected : [])
    }
    private var books: some View {
        VStack(alignment:.leading,spacing:20) {
            HStack { Image(systemName:"magnifyingglass").foregroundStyle(Theme.muted); TextField("Find a book",text:$query).autocorrectionDisabled().accessibilityIdentifier("picker.bookSearch") }
                .padding(14).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:12))
                .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(Theme.line,lineWidth:0.75) }
            ForEach([0,39],id:\.self) { start in
                let matches = (start..<(start == 0 ? 39 : 66)).filter { query.isEmpty || library.books[$0].name.localizedCaseInsensitiveContains(query) }
                if !matches.isEmpty {
                    Eyebrow(text:start == 0 ? "Old Testament" : "New Testament")
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:130),spacing:10)],spacing:10) {
                        ForEach(matches,id:\.self) { index in
                            tile(library.books[index].name,selected:book == index,id:"picker.book.\(index)") {
                                if book != index { book = index; chapter = 0; verse = 1 }
                                query = ""; section = .chapters
                            }
                        }
                    }
                }
            }
            if !query.isEmpty && !library.books.contains(where:{$0.name.localizedCaseInsensitiveContains(query)}) {
                Text("No books match that name.").foregroundStyle(Theme.muted)
            }
        }
    }
    private var chapters: some View {
        VStack(alignment:.leading,spacing:18) {
            Text(library.books[book].name).font(Theme.serif(25))
            Button { chapter = 0; verse = 1 } label: {
                HStack { Image(systemName:"text.book.closed"); Text("Introduction to \(library.books[book].name)"); Spacer(); if chapter == 0 { Image(systemName:"checkmark") } }.frame(minHeight:48)
            }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("picker.introduction")
            Eyebrow(text:"Choose a chapter")
            LazyVGrid(columns:[GridItem(.adaptive(minimum:52),spacing:10)],spacing:10) {
                ForEach(1...library.books[book].chapters.count,id:\.self) { value in
                    tile("\(value)",selected:chapter == value,id:"picker.chapter.\(value)") {
                        if chapter != value { chapter = value; verse = library.verses(selection).first?.v ?? 1 }
                        section = .verses
                    }.accessibilityLabel("Chapter \(value)")
                }
            }
        }
    }
    private var verses: some View {
        VStack(alignment:.leading,spacing:18) {
            Text("\(library.books[book].name) \(chapter)").font(Theme.serif(25))
            Eyebrow(text:"Choose a verse")
            LazyVGrid(columns:[GridItem(.adaptive(minimum:52),spacing:10)],spacing:10) {
                ForEach(library.verses(selection)) { value in
                    tile("\(value.v)",selected:verse == value.v,id:"picker.verse.\(value.v)") { verse = value.v }
                        .accessibilityLabel("Verse \(value.v)")
                }
            }
        }
    }
    private func tile(_ title:String,selected:Bool,id:String,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.subheadline.weight(selected ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.65)
                .frame(maxWidth:.infinity,minHeight:48).padding(.horizontal,6)
                .foregroundStyle(selected ? Theme.olive : Theme.ink)
                .background(selected ? Theme.sage.opacity(0.45) : .white.opacity(0.55),in:RoundedRectangle(cornerRadius:10))
                .overlay { RoundedRectangle(cornerRadius:10).strokeBorder(selected ? Theme.olive.opacity(0.5) : Theme.line.opacity(0.7),lineWidth:0.75) }
        }.buttonStyle(.plain).accessibilityIdentifier(id).accessibilityAddTraits(selected ? .isSelected : [])
    }
    private func open() {
        personal.update { $0.activeJourney = nil }
        navigation.read(selection)
        dismiss()
    }
}
