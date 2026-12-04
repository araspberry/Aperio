import SwiftUI
import AVKit

/// The four washes behind the verse of the day, following the time of day.
enum MorningLight {
    case morning, midday, evening, night
    init(hour: Int) {
        switch hour { case 5..<11: self = .morning; case 11..<17: self = .midday; case 17..<21: self = .evening; default: self = .night }
    }
    var colors: [Color] {
        switch self {
        case .morning: [Color(hex:0xF4EBD9),Color(hex:0xEEE7D2),Color(hex:0xE4E8D6)]
        case .midday: [Color(hex:0xFAF9F6),Color(hex:0xEEF0E6)]
        case .evening: [Color(hex:0xEBDCCB),Color(hex:0xD9CFC4)]
        case .night: [Color(hex:0x303536),Color(hex:0x1D2120)]
        }
    }
    var dark: Bool { self == .night }
    var ink: Color { dark ? Color(hex:0xECEDE8) : Color(hex:0x252826) }
    var muted: Color { dark ? Color(hex:0xB3B7AE) : Color(hex:0x5E625B) }
    var accent: Color { dark ? Color(hex:0xCDD6B8) : Color(hex:0x536143) }
    var question: Color { dark ? Color(hex:0xD6D8D0) : Color(hex:0x4C5047) }
}

struct HomeView: View {
    let library: ContentLibrary
    var onSearch: () -> Void = {}
    var onDailyVerse: () -> Void = {}
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var allThreads = false
    @State private var quiz = false
    private var daily: DailyReading { library.daily() }
    /// The hour used for the greeting and the wash. Debug builds accept
    /// APERIO_HOME_HOUR so every wash can be previewed and screenshotted.
    private var hour: Int {
        #if DEBUG
        if let forced = ProcessInfo.processInfo.environment["APERIO_HOME_HOUR"].flatMap(Int.init) { return forced }
        #endif
        return Calendar.current.component(.hour,from:Date())
    }
    private var greeting: String {
        let salutation = hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        let weekday = Date().formatted(.dateTime.weekday(.wide))
        return salutation + (personal.data.name.isEmpty ? "" : ", \(personal.data.name)") + " · " + weekday
    }
    /// Night appearance keeps the night wash at any hour, so Home is never a bright panel in the dark.
    private var light: MorningLight { Theme.isNight ? .night : MorningLight(hour:hour) }
    private var verseText: String { library.verses(daily.passage).first { $0.v == daily.verse }?.t ?? "" }
    private var verseReference: String { library.name(daily.passage,verse:true) + " · BSB" }
    /// Featured threads first, then the rest, for the horizontal row.
    private var journeys: [Journey] {
        let featured = ["wisdom","prayer","mercy"]
        let first = featured.compactMap { id in library.home.journeys.first { $0.id == id } }
        return first + library.home.journeys.filter { !featured.contains($0.id) }
    }
    private var activeJourney: Journey? { library.home.journeys.first { $0.id == personal.data.activeJourney } }
    var body: some View {
        GeometryReader { outer in
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    verseOfTheDay(top:outer.safeAreaInsets.top)
                    continueCard.padding(.horizontal,20).padding(.top,18)
                    threads.padding(.top,24)
                    tiles.padding(.horizontal,20).padding(.top,22)
                }.padding(.bottom,AperioTabBar.height+30)
            }.ignoresSafeArea(.container,edges:.top)
                .overlay(alignment:.top) {
                    // Keeps the clock and battery readable when the page scrolls beneath them.
                    light.colors[0].frame(height:outer.safeAreaInsets.top)
                        .ignoresSafeArea(.container,edges:.top).allowsHitTesting(false)
                }
        }
        .onAppear { HomeStatusBar.set(dark:!light.dark) }
        .onChange(of:light.dark) { _,dark in HomeStatusBar.set(dark:!dark) }
        .onDisappear { HomeStatusBar.set(dark:false) }
        .sheet(isPresented:$quiz) { QuizView(daily:daily,library:library).environmentObject(navigation) }
        .sheet(isPresented:$allThreads) {
            NavigationStack {
                ScrollView {
                    LazyVStack(spacing:18) {
                        ForEach(library.home.journeys) { journey in
                            Button { allThreads = false; start(journey) } label: { ThreadCover(journey:journey,library:library,compact:false) }.buttonStyle(.plain)
                        }
                    }.padding(20)
                }.background(Theme.paper).navigationTitle("All threads").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { allThreads = false } } }
            }.tint(Theme.olive)
        }
    }

    // MARK: Morning light

    private func verseOfTheDay(top:CGFloat) -> some View {
        let light = self.light
        return VStack(alignment:.leading,spacing:0) {
            HStack(alignment:.firstTextBaseline) {
                (Text("aperio").foregroundStyle(light.ink) + Text(".").foregroundStyle(Theme.ribbon))
                    .font(Theme.serif(27)).tracking(-1.4).accessibilityLabel("Aperio Study Bible")
                Spacer()
                Button(action:onSearch) { Image(systemName:"magnifyingglass").font(.title3).frame(width:44,height:44) }
                    .accessibilityLabel("Search Scripture")
                Button(action:onDailyVerse) { Image(systemName:"sun.max").font(.title3).frame(width:44,height:44) }
                    .accessibilityLabel("Verse of the Day options").accessibilityIdentifier("header.subscribe")
            }.foregroundStyle(light.ink.opacity(0.85))
            Text(greeting).font(.caption.weight(.semibold)).textCase(.uppercase).tracking(1.4)
                .foregroundStyle(light.muted).padding(.top,14)
            Text(daily.theme).font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.6)
                .foregroundStyle(light.accent).padding(.top,22)
            Text(verseText).font(Theme.serif(30)).lineSpacing(6).tracking(-0.3)
                .foregroundStyle(light.ink).fixedSize(horizontal:false,vertical:true).padding(.top,12)
                .accessibilityIdentifier("home.verse")
            Text(verseReference).font(.footnote.weight(.semibold)).foregroundStyle(light.accent).padding(.top,14)
            Text(daily.reflection).font(Theme.serif(17).italic()).lineSpacing(4)
                .foregroundStyle(light.question).padding(.top,14).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:22) {
                Button { personal.update { $0.activeJourney = nil }; navigation.read(daily.passage) } label: {
                    HStack(spacing:5) { Text("Read in context"); Image(systemName:"arrow.right") }.foregroundStyle(light.ink)
                }.accessibilityIdentifier("home.readInContext")
                Button { reflect() } label: { Text("Reflect").foregroundStyle(light.accent) }
                    .accessibilityHint("Opens Study Center at this verse").accessibilityIdentifier("home.reflect")
                ShareLink(item:"\(verseText)\n\(verseReference)\nhttps://aperiobible.com/#\(library.books[daily.passage.book].name.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? "")/\(daily.passage.chapter)/\(daily.verse)") {
                    Text("Share").foregroundStyle(light.accent)
                }.accessibilityIdentifier("home.share")
            }.font(.subheadline.weight(.semibold)).buttonStyle(.plain).frame(minHeight:44).padding(.top,14)
        }
        .padding(.horizontal,22).padding(.top,top+4).padding(.bottom,34)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background { MorningLightWash(light:light) }
    }
    private func reflect() {
        personal.update { $0.activeJourney = nil }
        navigation.read(daily.passage)
        navigation.selectedVerse = daily.verse
        navigation.study = true
    }

    // MARK: Continue, threads, tiles

    @ViewBuilder private var continueCard: some View {
        if let journey = activeJourney {
            let done = min(personal.data.journeyProgress[journey.id] ?? 0,journey.steps.count)
            let step = journey.steps[min(done,journey.steps.count-1)]
            Button { start(journey) } label: {
                continueLayout(eyebrow:"Continue · " + journey.title,
                               title:"\(step.book) \(step.chapter) · Reading \(min(done+1,journey.steps.count)) of \(journey.steps.count)",
                               progress:Double(done)/Double(max(1,journey.steps.count)))
            }.buttonStyle(.plain).accessibilityIdentifier("home.continue")
        } else {
            let place = personal.data.passage
            let chapters = library.valid(place) ? library.books[place.book].chapters.count : 1
            Button { navigation.read(place) } label: {
                continueLayout(eyebrow:"Continue reading",title:library.name(place),
                               progress:Double(max(0,place.chapter))/Double(max(1,chapters)))
            }.buttonStyle(.plain).accessibilityIdentifier("home.continue")
        }
    }
    private func continueLayout(eyebrow:String,title:String,progress:Double) -> some View {
        HStack(spacing:14) {
            VStack(alignment:.leading,spacing:5) {
                Text(eyebrow).font(.caption2.weight(.bold)).textCase(.uppercase).tracking(1.3).foregroundStyle(Color(hex:0xCDD6B8)).lineLimit(1)
                Text(title).font(Theme.serif(19)).lineLimit(2)
                ProgressLine(progress:progress,track:Color.white.opacity(0.18),fill:Color(hex:0xCDD6B8)).padding(.top,4)
            }
            Image(systemName:"chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(Color(hex:0x303536))
                .frame(width:40,height:40).background(Color(hex:0xCDD6B8),in:Circle())
        }.padding(16).foregroundStyle(Color(hex:0xFAF9F6))
            .background(Color(hex:0x303536),in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Color.white.opacity(Theme.isNight ? 0.1 : 0),lineWidth:1) }
            .accessibilityElement(children:.combine)
            .accessibilityValue(Text(progress,format:.percent.precision(.fractionLength(0))) + Text(" complete"))
    }
    private var threads: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(alignment:.firstTextBaseline) {
                Text("Threads").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.5).foregroundStyle(Theme.muted)
                Spacer()
                Button("All threads") { allThreads = true }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive).frame(minHeight:44)
                    .accessibilityIdentifier("home.allThreads")
            }.padding(.horizontal,20)
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:10) {
                    ForEach(journeys) { journey in
                        Button { start(journey) } label: { ThreadCover(journey:journey,library:library,compact:true) }.buttonStyle(.plain)
                    }
                }.padding(.horizontal,20)
            }.frame(height:200)
        }
    }
    private var tiles: some View {
        HStack(spacing:10) {
            tile(title:"Today’s quiz",detail:"\(daily.questions.count) questions · \(daily.book) \(daily.chapter)",icon:"sparkles",id:"home.quiz") { quiz = true }
            tile(title:"Prayer",detail:"Bring what’s on your heart",icon:"hands.sparkles",id:"home.prayer") { navigation.tab = 2 }
        }
    }
    private func tile(title:String,detail:String,icon:String,id:String,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            VStack(alignment:.leading,spacing:6) {
                Image(systemName:icon).font(.subheadline).foregroundStyle(Theme.olive)
                Text(title).font(Theme.serif(18)).foregroundStyle(Theme.ink)
                Text(detail).font(.caption).foregroundStyle(Theme.muted).lineLimit(2).fixedSize(horizontal:false,vertical:true)
            }.padding(14).frame(maxWidth:.infinity,minHeight:104,alignment:.topLeading)
                .background(Theme.isNight ? Theme.card : Theme.sage.opacity(0.22),in:RoundedRectangle(cornerRadius:16))
                .contentShape(RoundedRectangle(cornerRadius:16))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
    private func start(_ journey: Journey) {
        let index = min(personal.data.journeyProgress[journey.id] ?? 0,journey.steps.count-1)
        let step = journey.steps[index]
        personal.update { $0.activeJourney = journey.id }
        if let p = library.passage(book:step.book,chapter:step.chapter,verse:step.verse) { navigation.read(p) }
    }
}

/// The app shows light status-bar text over its graphite header. On Home's
/// light washes the clock and battery switch to dark text.
private enum HomeStatusBar {
    @available(iOS, deprecated: 9.0)
    static func set(dark: Bool) {
        UIApplication.shared.setStatusBarStyle(dark ? .darkContent : .lightContent,animated:true)
    }
}

/// The soft wash, faint sun glow and low olive hill behind the verse.
private struct MorningLightWash: View {
    let light: MorningLight
    var body: some View {
        ZStack {
            LinearGradient(colors:light.colors,startPoint:.top,endPoint:.bottom)
            if light == .morning || light == .midday {
                RadialGradient(colors:[Color(hex:0xFFECBE).opacity(light == .morning ? 0.95 : 0.45),Color(hex:0xFFECBE).opacity(0)],
                               center:UnitPoint(x:0.92,y:0.02),startRadius:0,endRadius:220)
            } else if light == .evening {
                RadialGradient(colors:[Color(hex:0xF3C9A0).opacity(0.5),Color(hex:0xF3C9A0).opacity(0)],
                               center:UnitPoint(x:0.9,y:0.12),startRadius:0,endRadius:200)
            }
            GeometryReader { geometry in
                Ellipse().fill(Color(hex:light.dark ? 0xCDD6B8 : 0x536143).opacity(light.dark ? 0.06 : 0.10))
                    .frame(width:geometry.size.width*1.3,height:110)
                    .position(x:geometry.size.width/2,y:geometry.size.height+22)
            }
        }.clipped().accessibilityHidden(true)
    }
}

private struct ProgressLine: View {
    let progress: Double
    let track: Color
    let fill: Color
    var body: some View {
        GeometryReader { bar in
            ZStack(alignment:.leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width:max(progress > 0 ? 4 : 0,bar.size.width*min(1,progress)))
            }
        }.frame(height:3).accessibilityHidden(true)
    }
}

/// A thread's motion cover: compact for the Home row, full width for All threads.
struct ThreadCover: View {
    let journey: Journey
    let library: ContentLibrary
    let compact: Bool
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        let height: CGFloat = compact ? 200 : 300
        let width: CGFloat? = compact ? 156 : nil
        let done = personal.data.journeyProgress[journey.id] ?? 0
        ZStack(alignment:.bottomLeading) {
            MotionCover(url:library.root.appendingPathComponent(journey.video),poster:library.root.appendingPathComponent(journey.poster)).frame(width:width,height:height).frame(maxWidth:compact ? width : .infinity).clipped()
            LinearGradient(colors:[.clear,Color(hex:0x303536).opacity(0.3),Color(hex:0x303536).opacity(0.98)],startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:compact ? 5 : 10) {
                Eyebrow(text:journey.tag,light:true)
                Text(journey.title).font(Theme.serif(compact ? 18 : 29)).tracking(-0.4).lineLimit(compact ? 3 : nil)
                if !compact { Text(journey.description).font(.subheadline).lineSpacing(3) }
                if compact {
                    ProgressLine(progress:Double(done)/Double(max(1,journey.steps.count)),track:Color.white.opacity(0.25),fill:.white).padding(.top,4)
                } else {
                    HStack { Text(done > 0 ? "Keep following" : "Explore this thread").font(.caption.weight(.bold)); Spacer(); Image(systemName:"arrow.right") }
                        .foregroundStyle(Color(hex:0xCDD6B8)).padding(.top,6)
                }
            }.padding(compact ? 13 : 23).foregroundStyle(.white)
        }.frame(width:width,height:height).frame(maxWidth:compact ? width : .infinity).clipShape(RoundedRectangle(cornerRadius:compact ? 16 : 20))
            .accessibilityElement(children:.combine).accessibilityAddTraits(.isButton)
            .accessibilityValue(done > 0 ? "\(min(done,journey.steps.count)) of \(journey.steps.count) readings done" : "")
    }
}

struct MotionCover: View {
    let url: URL; let poster: URL
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.scenePhase) var scenePhase
    @State private var player: AVQueuePlayer?
    @State private var looper: AVPlayerLooper?
    var body: some View {
        ZStack {
            if let image = UIImage(contentsOfFile:poster.path) { Image(uiImage:image).resizable().scaledToFill() }
            if let player, !reduceMotion { MovieLayer(player:player) }
        }.accessibilityHidden(true).onAppear {
            guard !reduceMotion, player == nil else { return }
            let queue = AVQueuePlayer(); queue.isMuted = true
            looper = AVPlayerLooper(player:queue,templateItem:AVPlayerItem(url:url)); player = queue; queue.play()
        }.onDisappear { player?.pause(); player = nil; looper = nil }
            .onChange(of:scenePhase) { _,phase in phase == .active && !reduceMotion ? player?.play() : player?.pause() }
            .onChange(of:reduceMotion) { _,reduce in reduce ? player?.pause() : player?.play() }
    }
}
struct MovieLayer: UIViewRepresentable {
    let player: AVPlayer
    class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context:Context)->PlayerView { let view = PlayerView(); view.playerLayer.videoGravity = .resizeAspectFill; view.playerLayer.player = player; view.isUserInteractionEnabled = false; return view }
    func updateUIView(_ view:PlayerView,context:Context) { view.playerLayer.player = player }
}
private enum QuizColors {
    static let terracotta = Color(hex:0x91482F)
    static let teal = Color(hex:0x285D5B)
    static let gold = Color(hex:0x735717)
    static let peach = Color(hex:0xFAE3D3)
    static let mint = Color(hex:0xDFECE4)
    static let cream = Color(hex:0xFBF1D9)
    // The quiz keeps its warm light look in every reading appearance.
    static let ink = Color(hex:0x252826)
    static let muted = Color(hex:0x676B63)
    static let page = Color(hex:0xFAF9F6)
    static func accent(_ index:Int) -> Color { [terracotta,teal,gold][index % 3] }
    static func wash(_ index:Int) -> Color { [peach,mint,cream][index % 3] }
}

struct QuizView: View {
    let daily: DailyReading; let library: ContentLibrary
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var answers = [Int:Int]()
    private var complete:Bool { answers.count == daily.questions.count }
    var body: some View {
        NavigationStack {
            ScrollView { VStack(alignment:.leading,spacing:22) {
                VStack(alignment:.leading,spacing:16) {
                    Label("YOUR DAILY DISCOVERY",systemImage:"sparkles")
                        .font(.caption2.weight(.bold)).tracking(1.5).foregroundStyle(QuizColors.terracotta)
                    Text("Look a little closer.").font(Theme.serif(32)).tracking(-0.7)
                    Text("Take your time. Every answer opens up something to learn.").font(.subheadline).lineSpacing(4).foregroundStyle(QuizColors.muted)
                    HStack {
                        Text("\(daily.book) \(daily.chapter)").font(.caption.weight(.semibold)).foregroundStyle(QuizColors.teal)
                        Spacer()
                        Text("\(answers.count) of \(daily.questions.count) explored").font(.caption.weight(.semibold)).foregroundStyle(QuizColors.terracotta)
                            .accessibilityIdentifier("quiz.progress")
                    }
                    HStack(spacing:6) {
                        ForEach(daily.questions.indices,id:\.self) { index in
                            Capsule().fill(answers[index] == nil ? .white.opacity(0.85) : QuizColors.accent(index)).frame(height:5)
                        }
                    }.accessibilityHidden(true)
                }.padding(22).frame(maxWidth:.infinity,alignment:.leading)
                    .background(LinearGradient(colors:[QuizColors.peach,QuizColors.cream],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
                ForEach(Array(daily.questions.enumerated()),id:\.offset) { index,question in
                    VStack(alignment:.leading,spacing:16) {
                        HStack(spacing:10) {
                            Text(String(format:"%02d",index+1)).font(.system(.subheadline,design:.rounded).weight(.bold))
                                .frame(width:38,height:38).foregroundStyle(.white).background(QuizColors.accent(index),in:RoundedRectangle(cornerRadius:12))
                            Text("QUESTION \(index+1)").font(.caption2.weight(.bold)).tracking(1.5).foregroundStyle(QuizColors.accent(index))
                            Spacer()
                            if answers[index] != nil { Image(systemName:"checkmark.seal.fill").foregroundStyle(QuizColors.accent(index)).accessibilityLabel("Question explored") }
                        }
                        Text(question.prompt).font(Theme.serif(23)).fixedSize(horizontal:false,vertical:true)
                        ForEach(question.options.indices,id:\.self) { option in
                            let answered = answers[index] != nil
                            let correct = answered && option == question.answer
                            let selected = answers[index] == option
                            Button { guard answers[index] == nil else { return }; answers[index] = option
                                if answers.count == daily.questions.count { personal.update { $0.quizScores[daily.id] = answers.filter { daily.questions[$0.key].answer == $0.value }.count } }
                            } label: {
                                HStack(alignment:.top,spacing:12) {
                                    Text(String(UnicodeScalar(65+option)!)).font(.caption.weight(.semibold))
                                        .frame(width:25,height:25).foregroundStyle(QuizColors.accent(index)).background(QuizColors.wash(index),in:Circle()).accessibilityHidden(true)
                                    Text(question.options[option]).font(.subheadline).lineSpacing(3).multilineTextAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
                                    if correct { Image(systemName:"checkmark.circle.fill").foregroundStyle(QuizColors.teal) }
                                    else if selected { Image(systemName:"arrow.turn.down.right").foregroundStyle(QuizColors.terracotta) }
                                }.padding(14).frame(maxWidth:.infinity,minHeight:52,alignment:.leading)
                                    .foregroundStyle(QuizColors.ink)
                                    .background(correct ? QuizColors.mint : selected ? QuizColors.peach : .white.opacity(0.8),in:RoundedRectangle(cornerRadius:14))
                                    .overlay { RoundedRectangle(cornerRadius:14).strokeBorder(correct ? QuizColors.teal.opacity(0.65) : selected ? QuizColors.terracotta.opacity(0.55) : QuizColors.accent(index).opacity(0.16),lineWidth:correct || selected ? 1.5 : 1) }
                            }.buttonStyle(.plain).accessibilityIdentifier("quiz.\(index).option.\(option)")
                                .accessibilityValue(correct ? "Correct answer" : selected ? "Your answer" : "")
                                .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                        if let selected = answers[index] {
                            VStack(alignment:.leading,spacing:8) {
                                Label(selected == question.answer ? "That’s right." : "A detail to take with you.",systemImage:selected == question.answer ? "checkmark.circle" : "lightbulb")
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(QuizColors.teal)
                                Text(question.explanation).font(.subheadline).lineSpacing(5).foregroundStyle(QuizColors.ink.opacity(0.85))
                            }.padding(16).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:14))
                        }
                    }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(QuizColors.wash(index).opacity(0.65),in:RoundedRectangle(cornerRadius:22))
                        .overlay { RoundedRectangle(cornerRadius:22).strokeBorder(QuizColors.accent(index).opacity(0.14),lineWidth:1) }
                }
                if complete {
                    VStack(alignment:.leading,spacing:10) {
                        Label("A little wiser, one passage at a time.",systemImage:"sparkles").font(.headline).foregroundStyle(QuizColors.teal)
                        Text("You explored all \(daily.questions.count) questions. Take these discoveries back into the passage.").font(.subheadline).lineSpacing(4).foregroundStyle(QuizColors.muted)
                    }.padding(.vertical,8)
                }
                Button { navigation.read(daily.passage); dismiss() } label: {
                    HStack { Text("Return to the passage"); Spacer(); Image(systemName:"arrow.right") }.frame(maxWidth:.infinity)
                }.buttonStyle(AperioButton())
            }.padding(20) }.background(QuizColors.page).navigationTitle("Today’s discovery").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(QuizColors.teal).foregroundStyle(QuizColors.ink).environment(\.colorScheme,.light)
    }
}
