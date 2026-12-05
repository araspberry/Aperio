import SwiftUI

struct ResizableStudyCenter: View {
    let library: ContentLibrary
    let availableHeight: CGFloat
    let halfFraction: CGFloat
    @Binding var fraction: CGFloat
    var sidebar = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var dragOffset: CGFloat = 0
    private var minimumHeight: CGFloat { min(210,availableHeight) }
    private var height: CGFloat { bounded(availableHeight*fraction-dragOffset) }
    private func bounded(_ value:CGFloat) -> CGFloat { min(availableHeight,max(minimumHeight,value)) }
    var body: some View {
        VStack(spacing:0) {
            if !sidebar {
            Capsule().fill(Theme.sage.opacity(0.75)).frame(width:48,height:5)
                .frame(maxWidth:.infinity).frame(height:44).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:2,coordinateSpace:.global)
                    .updating($dragOffset) { value,state,_ in state = value.translation.height }
                    .onEnded { value in fraction = bounded(availableHeight*fraction-value.translation.height)/max(1,availableHeight) })
                .onTapGesture(count:2) { resize(to:fraction > (1+halfFraction)/2 ? halfFraction : 1) }
                .accessibilityElement(children:.ignore).accessibilityLabel("Resize Study Center")
                .accessibilityValue("\(Int(height/max(1,availableHeight)*100)) percent expanded")
                .accessibilityHint("Drag up or down. Double-tap to switch between half height and full height.")
                .accessibilityAdjustableAction { direction in resize(to:fraction+(direction == .increment ? 0.15 : -0.15)) }
                .accessibilityAction(named:"Expand fully") { resize(to:1) }
                .accessibilityAction(named:"Half height") { resize(to:halfFraction) }
                .accessibilityIdentifier("study.resize")
            }
            StudyCenter(library:library).padding(.top,sidebar ? 12 : 0)
                .frame(height:max(0,sidebar ? availableHeight : height-44)).clipped()
        }.frame(maxWidth:.infinity).frame(height:sidebar ? availableHeight : height)
            .background {
                UnevenRoundedRectangle(topLeadingRadius:sidebar ? 0 : 24,bottomLeadingRadius:0,bottomTrailingRadius:0,topTrailingRadius:sidebar ? 0 : 24)
                    .fill(Theme.graphite).ignoresSafeArea(.container,edges:.bottom)
            }
            .shadow(color:.black.opacity(0.14),radius:15,x:sidebar ? -5 : 0,y:sidebar ? 0 : -5)
    }
    private func resize(to value:CGFloat) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.25)) { fraction = bounded(availableHeight*value)/max(1,availableHeight) }
    }
}

struct StudyCenter: View {
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var scripture: ReaderScriptureStore
    @State private var tab = "Commentary"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let perspective = "devotional"
    @State private var commentary: Commentary?
    @State private var verseStudy: VerseStudy?
    @State private var loadedPassage: Passage?
    @State private var introduction: BookIntroduction?
    @State private var words = [String:[StudyWord]]()
    @State private var references = [CrossReference]()
    @State private var selected: StudyWord?
    @State private var error: String?
    private let tabs = [("Commentary","text.alignleft"),("Insight","lightbulb"),("Lexicon","character.book.closed"),("More","ellipsis")]
    /// Plain-language names shown to readers; the keys above stay stable.
    private func title(_ key:String) -> String {
        switch key { case "Commentary": "This verse"; case "Insight": "This chapter"; case "Lexicon": "Words"; case "More": "Connections"; default: key }
    }
    private var activeTool: String { ["Cross refs","Timeline"].contains(tab) ? "More" : tab }
    private var passage: Passage { navigation.passage }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("Study Center").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sage)
                Text("·").foregroundStyle(Theme.onDark.opacity(0.45))
                Text(library.name(passage)).font(.subheadline).foregroundStyle(Theme.onDark.opacity(0.7)).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength:0)
                Button { navigation.study = false } label:{ Image(systemName:"xmark").font(.subheadline).frame(width:44,height:44) }.accessibilityLabel("Close Study Center")
            }.padding(.horizontal,20).fixedSize(horizontal:false,vertical:true)
            HStack(alignment:.top,spacing:4) {
                ForEach(tabs,id:\.0) { name,icon in
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.18)) { tab = name; selected = nil }
                    } label: {
                        VStack(spacing:5) {
                            Image(systemName:icon).font(.system(size:19,weight:.medium)).frame(height:22)
                            Text(title(name)).font(.caption.weight(.semibold))
                                .lineLimit(1).minimumScaleFactor(0.5)
                                .frame(maxWidth:.infinity)
                        }.frame(minWidth:0,maxWidth:.infinity).padding(.vertical,10)
                            .foregroundStyle(activeTool == name ? Theme.sage : Theme.onDark.opacity(0.6))
                            .background(activeTool == name ? Theme.sage.opacity(0.10) : .clear,in:RoundedRectangle(cornerRadius:12))
                    }.buttonStyle(.plain).accessibilityIdentifier("study.\(name)")
                        .accessibilityAddTraits(activeTool == name ? [.isSelected] : [])
                }
            }.padding(.horizontal,16).padding(.bottom,10).fixedSize(horizontal:false,vertical:true)
            Divider().overlay(.white.opacity(0.12))
            GeometryReader { viewport in
              ScrollViewReader { proxy in
              ScrollView {
                VStack(alignment:.leading,spacing:22) {
                    switch tab {
                    case "Insight": commentaryBody
                    case "Commentary": versesBody
                    case "Lexicon": lexiconBody
                    case "Cross refs": moreBack; crossReferences
                    case "Timeline": moreBack; timelineBody
                    default: moreBody
                    }
                }.padding(22).padding(.bottom,24).frame(maxWidth:.infinity,alignment:.leading)
              }.frame(width:viewport.size.width,height:viewport.size.height)
                .accessibilityIdentifier("study.content")
                .scrollBounceBehavior(.basedOnSize)
                .id("\(passage.id):\(tab)")
                .onChange(of:loadedPassage) { _,_ in scrollToSelectedVerse(proxy) }
                .onChange(of:selectedVerse) { _,_ in scrollToSelectedVerse(proxy) }
                .onChange(of:verseGroups.map(\.id)) { _,_ in scrollToSelectedVerse(proxy) }
                .onChange(of:scripture.verses(passage,library:library).map(\.number)) { _,_ in scrollToSelectedVerse(proxy) }
                .onAppear { scrollToSelectedVerse(proxy) }
                .task(id:tab) {
                    // A tab opened from another tab lays out first, then finds the verse.
                    try? await Task.sleep(for:.milliseconds(300))
                    scrollToSelectedVerse(proxy)
                }
              }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
            .foregroundStyle(Theme.onDark)
            .onAppear { load(); openPressedWord() }.onChange(of:passage) { _,_ in load(); openPressedWord() }
            .onChange(of:navigation.wordSelection?.id) { _,_ in openPressedWord() }
            .onChange(of:navigation.selectedVerse) { _,_ in
                if let selected, !(words[String(wordVerse)] ?? []).contains(where: { $0.id == selected.id }) { self.selected = nil }
            }
    }
    private var moreBack: some View {
        Button { tab = "More" } label: { Label("All study tools",systemImage:"arrow.left") }
            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sage).frame(minHeight:44)
    }
    private var moreBody: some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Explore the connections").font(Theme.serif(26))
            moreTool("Cross references",detail:"Related passages throughout Scripture",icon:"arrow.triangle.branch",destination:"Cross refs")
            moreTool("Timeline",detail:"Find this chapter in the biblical story",icon:"clock",destination:"Timeline")
        }
    }
    private func moreTool(_ title:String,detail:String,icon:String,destination:String) -> some View {
        Button { tab = destination } label: {
            HStack(spacing:14) {
                Image(systemName:icon).font(.title3).foregroundStyle(Theme.sage).frame(width:28)
                VStack(alignment:.leading,spacing:5) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.onDark)
                    Text(detail).font(.caption).foregroundStyle(Theme.onDark.opacity(0.65))
                }
                Spacer(minLength:0)
                Image(systemName:"chevron.right").font(.caption).foregroundStyle(Theme.sage)
            }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
                .background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
        }.buttonStyle(.plain).accessibilityIdentifier("study.\(destination)")
    }
    func load() {
        selected = nil; error = nil
        do { commentary = try library.commentary(passage) } catch { commentary = nil; self.error = "Commentary couldn’t be opened for this chapter." }
        verseStudy = try? library.verseStudy(passage)
        introduction = try? library.introduction(passage.book)
        words = (try? library.words(passage)) ?? [:]
        references = (try? library.references(passage)) ?? []
        loadedPassage = passage
    }
    @ViewBuilder var commentaryBody: some View {
        if let mode = commentary?.modes[perspective] {
            Eyebrow(text:"Chapter insight",light:true)
            Text(mode.title).font(Theme.serif(29)).tracking(-0.5).accessibilityIdentifier("study.overviewTitle")
            ForEach(mode.overview,id:\.self) { ReadingText(text:$0,size:19) }
            ForEach(mode.sections.indices,id:\.self) { index in
                let section = mode.sections[index]
                if let start = section.start, let end = section.end { Eyebrow(text:start == end ? "Verse \(start)" : "Verses \(start)–\(end)",light:true).padding(.top,8) }
                Text(section.title).font(Theme.serif(25))
                ForEach(section.paragraphs,id:\.self) { ReadingText(text:$0,size:19) }
            }
            if let commentary {
                DisclosureGroup("Sources & editorial information") {
                    VStack(alignment:.leading,spacing:14) {
                        Text("\(commentary.status). Saved commentary; no AI is called while you read.").font(.caption).foregroundStyle(Theme.onDark.opacity(0.65))
                        ForEach(commentary.sources) { source in if let url = URL(string:source.url) { Link(source.label,destination:url).font(.caption).foregroundStyle(Theme.sage) } }
                    }.padding(.top,12)
                }.tint(Theme.sage).font(.subheadline).accessibilityIdentifier("study.sources")
            }
        } else { Text(error ?? "Commentary isn’t available for this chapter.") }
    }
    private var closeReadingSections: [VerseStudySection] {
        if let verseStudy { return verseStudy.sections }
        return commentary?.modes[perspective]?.sections.compactMap(VerseStudySection.init) ?? []
    }
    private var verseGroups: [VerseStudyGroup] {
        let verses = scripture.verses(passage,library:library)
        guard !verses.isEmpty else { return [] }
        return VerseStudyLayout.groups(verses:verses,
            verseCount:library.verses(passage).last?.v ?? 0,sections:closeReadingSections)
    }
    private var selectedVerse: Int { navigation.selectedVerse ?? passage.verse }
    private func scrollToSelectedVerse(_ proxy:ScrollViewProxy) {
        guard tab == "Commentary", loadedPassage == passage,
              let group = verseGroups.first(where: { $0.contains(selectedVerse) }) else { return }
        proxy.scrollTo("verse-study-\(group.id)",anchor:.top)
    }
    @ViewBuilder var versesBody: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Verse-by-verse commentary").font(Theme.serif(29))
            Text("Follow the passage, one thought at a time.").font(.subheadline).foregroundStyle(Theme.onDark.opacity(0.75))
            Eyebrow(text:scripture.translation.title,light:true)
        }
        if scripture.translation == .nlt {
            if scripture.loading { ProgressView("Loading NLT…").tint(Theme.sage) }
            if let error = scripture.error { Text(error).font(.subheadline) }
            Text("Scripture is shown in NLT. Notes discuss the passage; wording and original-language examples may follow BSB.")
                .font(.caption).foregroundStyle(Theme.onDark.opacity(0.7))
        }
        if verseStudy == nil {
            if closeReadingSections.isEmpty {
                VStack(alignment:.leading,spacing:12) {
                    Text("Verse-by-verse notes are being prepared for this chapter. You can read the Scripture here and explore its chapter commentary in This chapter.")
                        .font(.subheadline).lineSpacing(4).foregroundStyle(Theme.onDark.opacity(0.8))
                    Button("Read chapter commentary") { tab = "Insight" }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sage)
                        .accessibilityIdentifier("verses.chapterCommentary")
                }.padding(18).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:14))
            } else {
                Text("Passage commentary")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.sage)
                Text("These notes follow connected groups of verses.")
                    .font(.caption).foregroundStyle(Theme.onDark.opacity(0.7))
            }
        }
        ForEach(verseGroups) { group in
            VStack(alignment:.leading,spacing:18) {
                HStack(alignment:.firstTextBaseline) {
                    Eyebrow(text:group.label,light:true)
                    Spacer(minLength:8)
                    if group.contains(selectedVerse) {
                        Text("Selected passage").font(.caption2.weight(.semibold)).foregroundStyle(Theme.sage)
                    }
                }
                VStack(alignment:.leading,spacing:14) {
                    ForEach(group.verses) { verse in
                        VStack(alignment:.leading,spacing:7) {
                            if group.verses.count > 1 {
                                Text(verse.number).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Theme.sage)
                            }
                            ReadingText(text:verse.displayText,size:20)
                        }
                    }
                }.padding(.leading,15).overlay(alignment:.leading) {
                    RoundedRectangle(cornerRadius:2).fill(Theme.sage.opacity(0.45)).frame(width:2)
                }
                ForEach(group.sections) { section in
                    VStack(alignment:.leading,spacing:12) {
                        if group.sections.count > 1 {
                            Text(section.label).font(.caption.weight(.semibold)).foregroundStyle(Theme.sage)
                        }
                        Text(section.title).font(Theme.serif(23)).foregroundStyle(Theme.sage)
                        ForEach(Array(section.paragraphs.enumerated()),id:\.offset) { _,paragraph in ReadingText(text:paragraph,size:18) }
                    }.accessibilityElement(children:.contain).accessibilityIdentifier("verses.note.\(section.start)")
                }
                HStack {
                    if group.start == group.end {
                        Button("Original words") { openOriginalWords(group.start) }
                            .accessibilityIdentifier("verses.words.\(group.start)")
                    } else {
                        Menu("Original words") {
                            ForEach(group.start...group.end,id:\.self) { number in
                                Button("Verse \(number)") { openOriginalWords(number) }
                            }
                        }.accessibilityIdentifier("verses.words.\(group.start)")
                    }
                    Spacer()
                    Button("Read passage") {
                        navigation.study = false
                        navigation.read(Passage(book:passage.book,chapter:passage.chapter,verse:group.start))
                    }.accessibilityIdentifier("verses.read.\(group.start)")
                }.font(.caption.weight(.semibold)).foregroundStyle(Theme.sage).padding(.vertical,8)
                Divider().overlay(.white.opacity(0.15)).padding(.vertical,10)
            }.id("verse-study-\(group.id)").accessibilityElement(children:.contain).accessibilityIdentifier("verses.group.\(group.start)")
        }
        if let verseStudy {
            verseSources(verseStudy.sources,status:verseStudy.status)
        } else if !closeReadingSections.isEmpty, let commentary {
            verseSources(commentary.sources,status:commentary.status)
        }
    }
    private func openOriginalWords(_ verse:Int) {
        navigation.selectedVerse = verse; selected = nil; tab = "Lexicon"
    }
    private func verseSources(_ sources:[Source],status:String) -> some View {
        DisclosureGroup("Sources & editorial information") {
            VStack(alignment:.leading,spacing:14) {
                Text("\(status). Human theological review pending. These notes are saved in advance.")
                    .font(.caption).foregroundStyle(Theme.onDark.opacity(0.7))
                ForEach(sources) { source in
                    if let url = URL(string:source.url), ["https", "http"].contains(url.scheme ?? "") {
                        Link(source.label,destination:url).font(.caption).foregroundStyle(Theme.sage)
                    } else { Text(source.label).font(.caption).foregroundStyle(Theme.sage) }
                }
            }.padding(.top,12)
        }.tint(Theme.sage).font(.subheadline).accessibilityIdentifier("verses.sources")
    }
    /// A word pressed in the reader opens here, in Words, on its own verse.
    private func openPressedWord() {
        guard let pressed = navigation.wordSelection, pressed.passage.book == passage.book,
              pressed.passage.chapter == passage.chapter else { return }
        navigation.selectedVerse = pressed.passage.verse
        tab = "Lexicon"; selected = pressed.word
        navigation.wordSelection = nil
    }
    private var wordVerse: Int { navigation.selectedVerse ?? passage.verse }
    @ViewBuilder var lexiconBody: some View {
        let verseWords = words[String(wordVerse)] ?? []
        let verseText = library.verses(passage).first(where: { $0.v == wordVerse })?.t ?? ""
        HStack(alignment:.firstTextBaseline) {
            Eyebrow(text:"Verse \(wordVerse) · BSB",light:true)
            Spacer()
            Menu {
                ForEach(library.verses(passage)) { verse in
                    Button("Verse \(verse.v)") { navigation.selectedVerse = verse.v }
                }
            } label: { Label("Change verse",systemImage:"chevron.up.chevron.down").font(.caption.weight(.semibold)) }
                .tint(Theme.sage).accessibilityIdentifier("words.verse.picker")
        }
        WordLinkedScripture(text:verseText,
                            spans:WordStudyAlignment.spans(in:verseText,words:verseWords,translation:.bsb),
                            size:21,selectedID:selected?.id) { word in
            withAnimation(reduceMotion ? nil : .easeInOut(duration:0.18)) { selected = word }
        }.accessibilityIdentifier("words.verse")
        if scripture.translation == .nlt {
            Text("Words follow the BSB wording; they are not a word-for-word alignment of the NLT.").font(.caption).foregroundStyle(Theme.sage)
        }
        if verseWords.isEmpty {
            Text("No aligned original-language phrases are available for this verse.").font(.subheadline)
        } else if let selected {
            Divider().overlay(.white.opacity(0.15))
            WordStudyDetailView(word:selected,passage:Passage(book:passage.book,chapter:passage.chapter,verse:wordVerse),
                                library:library,onRead:{ navigation.read($0) }).id(selected.id)
            Divider().overlay(.white.opacity(0.15))
            HStack(spacing:10) {
                Button { tab = "Commentary" } label: { Label("What this verse means",systemImage:"text.alignleft") }
                    .accessibilityIdentifier("words.toVerse")
                Spacer(minLength:8)
                Button { self.selected = nil } label: { Text("All words") }
                    .accessibilityIdentifier("words.all")
            }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sage).frame(minHeight:44)
        } else {
            Text("Tap any word in the verse above, or press and hold a word while you read.")
                .font(.subheadline).lineSpacing(4).foregroundStyle(Theme.onDark.opacity(0.7))
            ForEach(verseWords) { word in
                Button { withAnimation(reduceMotion ? nil : .easeInOut(duration:0.18)) { selected = word } } label:{
                    HStack(alignment:.top) { VStack(alignment:.leading,spacing:8) { Text(word.g).font(Theme.serif(22)); Text(word.tr).font(.caption).foregroundStyle(Theme.sage) }; Spacer(); Text(word.o).font(.system(size:23,design:.serif)).foregroundStyle(Theme.sage) }.padding(17).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.055),in:RoundedRectangle(cornerRadius:12))
                }.buttonStyle(.plain).accessibilityIdentifier("words.word.\(word.g)")
            }
        }
    }
    @ViewBuilder var crossReferences: some View {
        Text("Scripture in conversation.").font(Theme.serif(29))
        Text("Quoted passages · BSB").font(.caption).foregroundStyle(Theme.sage)
        if references.isEmpty { Text("No passage cross-references are recorded here yet. Words offers separate word-occurrence links.").font(.subheadline).lineSpacing(5) }
        ForEach(references) { reference in
            Button { if let p = library.passage(book:reference.book,chapter:reference.chapter,verse:reference.start) { navigation.read(p) } } label:{
                VStack(alignment:.leading,spacing:10) {
                    Text(reference.label).font(Theme.serif(24)).foregroundStyle(Theme.sage)
                    Text("From verse \(reference.sourceVerse)").font(.caption).foregroundStyle(Theme.onDark.opacity(0.6))
                    if let p = library.passage(book:reference.book,chapter:reference.chapter,verse:reference.start), let verse = library.verses(p).first(where: { $0.v == reference.start }) { Text(verse.t).font(Theme.serif(18)).lineSpacing(5) }
                }.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:12))
            }.buttonStyle(.plain)
        }
    }
    @ViewBuilder var timelineBody: some View {
        Text("Where are we in the story?").font(Theme.serif(29))
        if let intro = introduction {
            Text(intro.timeline.context).font(.subheadline).lineSpacing(5)
            ForEach(intro.chapterPeriods.indices,id:\.self) { index in
                let period = intro.chapterPeriods[index]
                let active = passage.chapter >= period.start && passage.chapter <= period.end
                HStack(alignment:.top,spacing:16) {
                    VStack { Circle().fill(active ? Theme.sage : .white.opacity(0.25)).frame(width:12,height:12); Rectangle().fill(Theme.sage.opacity(0.25)).frame(width:1) }
                    VStack(alignment:.leading,spacing:10) {
                        if active { Eyebrow(text:"You are here",light:true) }
                        Text(period.label).font(Theme.serif(24))
                        Text(period.dateLabel).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.sage)
                        Text(period.note).font(.subheadline).lineSpacing(4).foregroundStyle(Theme.onDark.opacity(0.7))
                        Text("Chapters \(period.start)–\(period.end)").font(.caption)
                    }.padding(.bottom,24)
                }
            }
            Text(intro.timeline.note).font(.caption).foregroundStyle(Theme.onDark.opacity(0.65))
        }
    }
}
