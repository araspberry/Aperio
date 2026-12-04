import SwiftUI
import UIKit

struct ReaderView: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var scripture: ReaderScriptureStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picker = false
    @State private var editPassage: Passage?
    @State private var focus = false
    @State private var wordStudyEnabled = true
    @State private var studyWords = [String:[StudyWord]]()
    @State private var wordDataKey = ""
    @State private var studyFraction: CGFloat?
    @AppStorage("reader.studySidebarWidth") private var savedSidebarWidth = 420.0
    @GestureState private var sidebarDrag: CGFloat = 0
    @ScaledMetric(relativeTo:.caption) private var verseNumberWidth: CGFloat = 28
    private var passage: Passage { navigation.passage }
    private var journey: Journey? { library.home.journeys.first { $0.id == personal.data.activeJourney } }
    var body: some View {
        GeometryReader { layout in
        // Use the available window, so narrow iPad multitasking keeps the drawer.
        let sidebar = UIDevice.current.userInterfaceIdiom == .pad && layout.size.width >= 900 && layout.size.width > layout.size.height
        let panelWidth = boundedSidebarWidth(boundedSidebarWidth(CGFloat(savedSidebarWidth),in:layout.size.width)-sidebarDrag,in:layout.size.width)
        let readerWidth = layout.size.width - (sidebar && navigation.study ? panelWidth : 0)
        let drawerHeight = max(1,layout.size.height-68)
        let halfFraction = min(1,(layout.frame(in:.global).maxY + layout.safeAreaInsets.bottom)/2/drawerHeight)
        ZStack(alignment:.bottomTrailing) {
        VStack(spacing:0) {
            HStack(spacing:8) {
            Spacer(minLength:0)
            Button { picker = true } label: {
                HStack(spacing:12) {
                    Text(library.name(passage,verse:true)).font(.subheadline.weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Text(scripture.translation.rawValue).font(.caption2.weight(.medium)).tracking(1).foregroundStyle(Theme.muted)
                    Image(systemName:"chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                }.padding(.horizontal,20).frame(minHeight:48)
                    .foregroundStyle(Theme.ink).background(Theme.paper,in:Capsule())
                    .overlay { Capsule().strokeBorder(Theme.line.opacity(0.7),lineWidth:0.75) }
                    .shadow(color:Theme.graphite.opacity(0.05),radius:8,y:2)
            }.buttonStyle(.plain)
                .accessibilityLabel("Choose passage, \(library.name(passage,verse:true)), \(scripture.translation.rawValue)")
                .accessibilityHint("Choose a translation, book, chapter, and verse")
                .accessibilityIdentifier("reader.passagePicker")
            Spacer(minLength:0)
            }.padding(.horizontal,20).padding(.vertical,10)
            GeometryReader { geometry in
            ZStack(alignment:.bottomTrailing) {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(alignment:.leading,spacing:22) {
                            if passage.chapter == 0 { introduction.id(0) }
                            else {
                                HStack { Eyebrow(text:scripture.translation.title); Spacer(); Button { focus.toggle() } label:{ Image(systemName:focus ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right").frame(width:44,height:44) }.accessibilityLabel("Toggle focus") }
                                Text(library.books[passage.book].name).font(Theme.serif(39)).tracking(-1)
                                Text("Chapter \(passage.chapter)").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                                if scripture.translation == .bsb {
                                    VStack(alignment:.leading,spacing:8) {
                                        Toggle("Word study",isOn:$wordStudyEnabled).tint(Theme.olive)
                                            .font(.subheadline.weight(.semibold)).accessibilityIdentifier("reader.wordStudy")
                                        Text(wordStudyEnabled ? "Tap a linked word or phrase for its Hebrew or Greek meaning. Tap a verse number to highlight or add a note." : "Tap a verse to highlight or add a note.")
                                            .font(.caption).foregroundStyle(Theme.muted).lineSpacing(3)
                                    }
                                }
                                if scripture.translation == .nlt {
                                    if scripture.loading { ProgressView("Loading NLT…").accessibilityIdentifier("reader.loading") }
                                    if let error = scripture.error {
                                        Text(error).font(.subheadline).foregroundStyle(Theme.muted).accessibilityIdentifier("reader.error")
                                        HStack {
                                            Button("Try again") { Task { await scripture.load(passage,force:true) } }
                                            Spacer()
                                            Button("Read BSB offline") { scripture.select(.bsb) }
                                        }.font(.subheadline.weight(.semibold)).padding(.vertical,12)
                                    }
                                }
                                ForEach(scripture.verses(passage,library:library)) { verse in
                                    ForEach(Array((verse.headings ?? []).enumerated()),id:\.offset) { _,heading in
                                        Text(heading).font(Theme.serif(24)).foregroundStyle(Theme.olive).padding(.top,8)
                                    }
                                    verseRow(verse).id(verse.v)
                                    if let notes = verse.notes, !notes.isEmpty {
                                        DisclosureGroup("Verse \(verse.number) notes") {
                                            ForEach(Array(notes.enumerated()),id:\.offset) { _,note in
                                                Text(note).font(.subheadline).foregroundStyle(Theme.muted).padding(.vertical,6)
                                            }
                                        }.font(.caption).tint(Theme.olive)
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
                                Text(scripture.translation.copyright).font(.caption2).foregroundStyle(Theme.muted).padding(.top,16)
                            }
                        }.padding(.horizontal,23).padding(.bottom,journey == nil ? 120 : 220)
                            .frame(maxWidth:sidebar ? 880 : .infinity)
                            .frame(width:geometry.size.width,alignment:.center)
                            .background(ReaderVerticalScrollGuard())
                            .accessibilityElement(children:.contain)
                            .accessibilityHidden(!sidebar && navigation.study && (studyFraction ?? halfFraction) >= 0.98)
                    }.scrollBounceBehavior(.basedOnSize,axes:.horizontal)
                     .accessibilityIdentifier("reader.scroll")
                     .accessibilityHidden(!sidebar && navigation.study && (studyFraction ?? halfFraction) >= 0.98)
                     .onChange(of:wordDataKey) { _,_ in
                         // Linking the text can change its layout after the first
                         // frame. Anchor the requested verse after that layout.
                         DispatchQueue.main.async { scrollToPassage(proxy) }
                     }
                     .onChange(of:scripture.chapter?.chapter) { _,_ in scrollToPassage(proxy) }
                     .onChange(of:scripture.chapter?.book) { _,_ in scrollToPassage(proxy) }
                     .onChange(of:passage) { _,new in proxy.scrollTo(new.chapter == 0 ? 0 : new.verse,anchor:.top) }.onAppear { proxy.scrollTo(passage.chapter == 0 ? 0 : passage.verse,anchor:.top) }
                }.allowsHitTesting(sidebar || !navigation.study || (studyFraction ?? halfFraction) < 0.98)
                if passage.chapter > 0 && !focus && !navigation.study {
                    Button { navigation.study = true } label: {
                        HStack(spacing:12) {
                            Text("Study Center").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Image(systemName:sidebar ? "chevron.left" : "chevron.up").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                        }.padding(.horizontal,18).frame(height:54).background(Theme.paper,in:Capsule())
                            .overlay { Capsule().strokeBorder(Theme.line,lineWidth:0.75) }
                            .shadow(color:Theme.graphite.opacity(0.12),radius:12,y:4)
                    }.buttonStyle(.plain).frame(maxWidth:.infinity,alignment:.center).padding(.bottom,13)
                        .accessibilityLabel("Open Study Center").accessibilityIdentifier("reader.study")
                }
                if let journey, !navigation.study, passage.chapter > 0 {
                    journeyControl(journey).padding(14).background(Theme.graphite,in:RoundedRectangle(cornerRadius:16)).foregroundStyle(Theme.paper).padding(.horizontal,20).padding(.bottom,88)
                }
            }.frame(width:geometry.size.width,height:geometry.size.height)
            }
        }.frame(width:readerWidth).frame(maxWidth:.infinity,alignment:.leading)
        if navigation.study {
            ResizableStudyCenter(library:library,availableHeight:sidebar ? layout.size.height : drawerHeight,
                halfFraction:halfFraction,fraction:Binding(get:{ studyFraction ?? halfFraction },set:{ studyFraction = $0 }),sidebar:sidebar)
                .frame(width:sidebar ? panelWidth : layout.size.width)
                .overlay(alignment:.leading) {
                    if sidebar { sidebarResizeHandle(availableWidth:layout.size.width,panelWidth:panelWidth) }
                }
                .transition(.move(edge:sidebar ? .trailing : .bottom)).zIndex(2)
        }
        }
        }.animation(reduceMotion ? nil : .easeInOut(duration:0.32),value:navigation.study)
            .task(id:scripture.key(passage)) { await scripture.load(passage) }
            .task(id:"\(passage.book):\(passage.chapter)") {
                studyWords = (try? library.words(passage)) ?? [:]
                wordDataKey = "\(passage.book):\(passage.chapter)"
            }
            .onChange(of:navigation.study) { _,open in if !open { studyFraction = nil } }
            .sheet(isPresented:$picker) {
                PassagePicker(library:library,passage:passage,translation:scripture.translation).environmentObject(navigation)
                    .presentationDetents([.large]).presentationDragIndicator(.visible).presentationCornerRadius(28)
            }
            .sheet(item:$editPassage) { p in AnnotationEditor(passage:p,library:library).environmentObject(navigation) }
    }
    private func boundedSidebarWidth(_ width:CGFloat,in availableWidth:CGFloat) -> CGFloat {
        let maximum = max(320,min(640,min(availableWidth*0.52,availableWidth-420)))
        return min(maximum,max(320,width))
    }
    private func sidebarResizeHandle(availableWidth:CGFloat,panelWidth:CGFloat) -> some View {
        Capsule().fill(Theme.sage.opacity(0.8)).frame(width:4,height:48)
            .frame(width:24).frame(maxHeight:.infinity).contentShape(Rectangle())
            .background(alignment:.center) { Rectangle().fill(Theme.sage.opacity(0.3)).frame(width:1) }
            .offset(x:-12)
            .gesture(DragGesture(minimumDistance:2,coordinateSpace:.global)
                .updating($sidebarDrag) { value,state,_ in state = value.translation.width }
                .onEnded { value in
                    savedSidebarWidth = Double(boundedSidebarWidth(boundedSidebarWidth(CGFloat(savedSidebarWidth),in:availableWidth)-value.translation.width,in:availableWidth))
                })
            .onTapGesture(count:2) { savedSidebarWidth = Double(boundedSidebarWidth(420,in:availableWidth)) }
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("Study Center width")
            .accessibilityValue("\(Int(panelWidth)) points")
            .accessibilityHint("Drag left to widen or right to narrow. Double-tap to restore the default width.")
            .accessibilityAdjustableAction { direction in
                savedSidebarWidth = Double(boundedSidebarWidth(panelWidth+(direction == .increment ? 40 : -40),in:availableWidth))
            }
            .accessibilityIdentifier("study.sidebarResize")
    }
    @ViewBuilder private func verseRow(_ verse:Verse) -> some View {
        let p = Passage(book:passage.book,chapter:passage.chapter,verse:verse.v)
        let annotation = personal.annotation(p)
        let spans = WordStudyAlignment.spans(in:verse.t,words:studyWords[String(verse.v)] ?? [],translation:scripture.translation)
        Group {
            if wordStudyEnabled && !spans.isEmpty {
                HStack(alignment:.firstTextBaseline,spacing:12) {
                    Button { selectVerse(p) } label: { verseNumber(verse).frame(minHeight:44) }
                        .buttonStyle(.plain).accessibilityLabel(navigation.study ? "Study verse \(verse.number)" : "Verse \(verse.number), highlight or add a note")
                        .accessibilityIdentifier("verse.annotate.\(verse.v)")
                    WordLinkedScripture(text:verse.t,spans:spans,size:personal.data.fontSize,highlightColor:annotation.color) { word in
                        navigation.wordSelection = ReaderWordSelection(passage:p,word:word)
                    }
                    if !annotation.note.isEmpty { Image(systemName:"note.text").font(.caption).foregroundStyle(Theme.olive) }
                }.accessibilityElement(children:.contain)
            } else {
                HStack(alignment:.firstTextBaseline,spacing:12) {
                    verseNumber(verse)
                    Text(verse.displayText).font(verse.omitted == true ? .subheadline.italic() : Theme.serif(personal.data.fontSize)).lineSpacing(9).markerHighlight(annotation.color).frame(maxWidth:.infinity,alignment:.leading)
                    if !annotation.note.isEmpty { Image(systemName:"note.text").font(.caption).foregroundStyle(Theme.olive) }
                }.contentShape(Rectangle())
                    // A drag must not become a verse tap when horizontal scrolling is locked.
                    .onTapGesture { selectVerse(p) }
                    .accessibilityElement(children:.combine).accessibilityAddTraits(.isButton)
                    .accessibilityAction { selectVerse(p) }
            }
        }.padding(.vertical,8).padding(.horizontal,6)
            .accessibilityIdentifier("verse.\(verse.v)")
            .contextMenu {
                Button("Study verse",systemImage:"books.vertical") { navigation.selectedVerse = verse.v; navigation.study = true }
                Button("Highlight & note",systemImage:"highlighter") { editPassage = p }
                if verse.omitted != true { ShareLink(item:scripture.share(verse,passage:p,library:library)) }
            }
    }
    private func verseNumber(_ verse:Verse) -> some View {
        Text(verse.number).font(.caption).monospacedDigit().foregroundStyle(Theme.olive)
            .lineLimit(1).fixedSize(horizontal:true,vertical:false).frame(minWidth:verseNumberWidth,alignment:.trailing).layoutPriority(1)
            .accessibilityIdentifier("verse.number.\(verse.v)")
    }
    private func scrollToPassage(_ proxy:ScrollViewProxy) {
        let number = scripture.verses(passage,library:library).first { $0.contains(passage.verse) }?.v ?? passage.verse
        proxy.scrollTo(number,anchor:.top)
    }
    private func selectVerse(_ passage:Passage) {
        if navigation.study { navigation.selectedVerse = passage.verse }
        else { editPassage = passage }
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

/// Apply only to the Scripture scroller. Study tabs and pickers keep their own
/// gestures, and vertical scrolling retains its normal momentum and bounce.
private struct ReaderVerticalScrollGuard: UIViewRepresentable {
    final class GuardView: UIView {
        override func didMoveToWindow() { super.didMoveToWindow(); lockHorizontalAxis() }
        override func layoutSubviews() { super.layoutSubviews(); lockHorizontalAxis() }
        func lockHorizontalAxis() {
            var ancestor = superview
            while let view = ancestor {
                if let scroll = view as? UIScrollView {
                    scroll.isDirectionalLockEnabled = true
                    scroll.alwaysBounceHorizontal = false
                    scroll.showsHorizontalScrollIndicator = false
                    if #available(iOS 17.4, *) { scroll.bouncesHorizontally = false }
                    return
                }
                ancestor = view.superview
            }
        }
    }
    func makeUIView(context:Context) -> GuardView {
        let view = GuardView()
        view.isUserInteractionEnabled = false
        view.isAccessibilityElement = false
        return view
    }
    func updateUIView(_ view:GuardView,context:Context) {
        // SwiftUI may attach the content host after this update finishes.
        DispatchQueue.main.async { [weak view] in view?.lockHorizontalAxis() }
    }
}

func highlight(_ color: String?) -> Color {
    switch color { case "olive":Theme.sage.opacity(0.65); case "gold":Color(hex:0xF2DB91).opacity(0.55); case "rose":Color(hex:0xEABFBE).opacity(0.55); case "blue":Color(hex:0xB8D6E3).opacity(0.55); default:.clear }
}
/// A staged selection: browsing never changes the reader until Read is tapped.
struct PassagePicker: View {
    private enum Section: String { case books, chapters, verses }
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var scripture: ReaderScriptureStore
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var section: Section = .books
    @State private var book: Int
    @State private var chapter: Int
    @State private var verse: Int
    @State private var translation: ScriptureTranslation
    init(library:ContentLibrary,passage:Passage,translation:ScriptureTranslation = .bsb) {
        self.library = library
        _translation = State(initialValue:translation)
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
            HStack {
                Text("Translation").font(.caption).foregroundStyle(Theme.muted)
                Spacer()
                Menu {
                    ForEach(ScriptureTranslation.allCases) { option in
                        Button { translation = option } label: {
                            if translation == option { Label(option.title,systemImage:"checkmark") }
                            else { Text(option.title) }
                        }.accessibilityIdentifier("picker.translation.\(option.rawValue)")
                    }
                } label: {
                    HStack(spacing:8) {
                        Text(translation.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName:"chevron.down").font(.caption)
                    }.foregroundStyle(Theme.olive).frame(minHeight:44)
                }.accessibilityIdentifier("picker.translation")
            }.padding(.horizontal,22)
            Text(translation.availability).font(.caption2).foregroundStyle(Theme.muted)
                .frame(maxWidth:.infinity,alignment:.trailing).padding(.horizontal,22).padding(.bottom,14)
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
        scripture.select(translation)
        personal.update { $0.activeJourney = nil }
        navigation.read(selection)
        dismiss()
    }
}
