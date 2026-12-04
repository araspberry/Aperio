import SwiftUI
import AVKit

/// The four washes behind the verse of the day, following the time of day.
enum MorningLight {
    case morning, midday, evening, night
    init(hour: Int) {
        switch hour { case 5..<11: self = .morning; case 11..<17: self = .midday; case 17..<21: self = .evening; default: self = .night }
    }
    /// Sky from top to horizon: warm dawn, clear midday, rose dusk, deep night.
    var colors: [Color] {
        switch self {
        case .morning: [Color(hex:0xF7E6CC),Color(hex:0xF8D9B2),Color(hex:0xF2E4CC)]
        case .midday: [Color(hex:0xD9EAF0),Color(hex:0xEDF2EC),Color(hex:0xF6F3E8)]
        case .evening: [Color(hex:0xE7C3C0),Color(hex:0xF0CDA8),Color(hex:0xEBDCC8)]
        case .night: [Color(hex:0x161C20),Color(hex:0x232B2E),Color(hex:0x2B3233)]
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
    @State private var plans: PlansRoute?
    @State private var planDay: PlanDayRoute?
    @State private var quiz = false
    @State private var ritual = false
    @State private var revealed = Int.max
    @AppStorage("home.arrivalDay") private var arrivalDay = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
    /// Text colours over the backdrop: dark ink normally, light ink in Night.
    private var light: MorningLight { Theme.isNight ? .night : .midday }
    private var thought: DailyThought { DailyThought(library:library,passage:daily.passage) }
    private var verseText: String { thought.text }
    private var verseReference: String { thought.reference + " · BSB" }
    private var doneToday: Bool { (personal.data.rhythmDays ?? []).contains(RhythmWeek.key(Date())) }
    /// Plans to suggest on Today: ones not yet started, short ones first.
    private var suggested: [ReadingPlan] {
        let featured = ["peace","newfaith","grief","john","psalmsproverbs","year"]
        let first = featured.compactMap { library.plan($0) }
        return (first + library.plans.filter { !featured.contains($0.id) }).filter { !personal.status($0).started || personal.status($0).finished }
    }
    /// The plan on Today: the one last chosen, if it still has days to read.
    private var activePlan: ReadingPlan? {
        library.plan(personal.data.activePlan).flatMap { personal.status($0).finished ? nil : $0 }
            ?? personal.activePlans(library).first
    }
    var body: some View {
        GeometryReader { outer in
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    verseOfTheDay(top:outer.safeAreaInsets.top)
                    if let plan = activePlan { todaysPlan(plan).padding(.horizontal,20).padding(.top,6) }
                    continueCard.padding(.horizontal,20).padding(.top,activePlan == nil ? 6 : 10)
                    weekRhythm.padding(.horizontal,20).padding(.top,10)
                    plansRow.padding(.top,24)
                    tiles.padding(.horizontal,20).padding(.top,22)
                }.padding(.bottom,AperioTabBar.clearance+24)
            }.ignoresSafeArea(.container,edges:.top)
                .overlay(alignment:.top) {
                    // Keeps the clock and battery readable when the page scrolls beneath them.
                    // A soft fade, not a band, so there is no line under the status bar.
                    LinearGradient(stops:[.init(color:TodayBackdrop.top,location:0),.init(color:TodayBackdrop.top,location:0.6),
                                          .init(color:TodayBackdrop.top.opacity(0),location:1)],startPoint:.top,endPoint:.bottom)
                        .frame(height:outer.safeAreaInsets.top+22)
                        .ignoresSafeArea(.container,edges:.top).allowsHitTesting(false)
                }
        }
        .onAppear { HomeStatusBar.set(dark:!light.dark); arrive(); personal.migrateThreadsToPlans(library) }
        .onChange(of:light.dark) { _,dark in HomeStatusBar.set(dark:!dark) }
        .onDisappear { HomeStatusBar.set(dark:false) }
        .fullScreenCover(isPresented:$ritual) {
            TodayRitualView(daily:daily,thought:thought,library:library,light:light,
                            onReadInContext:{ ritual = false; readInContext() })
                .environmentObject(personal).environmentObject(navigation)
        }
        .fullScreenCover(isPresented:$quiz) { QuizView(daily:daily,library:library).environmentObject(navigation).environmentObject(personal) }
        .sheet(item:$plans) { route in PlansSheet(library:library,route:route).environmentObject(personal).environmentObject(navigation) }
        .fullScreenCover(item:$planDay) { route in
            if let plan = library.plan(route.plan) {
                PlanDayView(plan:plan,day:route.day,library:library,onOpenBible:{ passage in planDay = nil; navigation.read(passage) })
                    .environmentObject(personal).environmentObject(navigation)
            }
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
                AppearanceMenuButton()
            }.foregroundStyle(light.ink.opacity(0.85))
            Text(greeting).font(.caption.weight(.semibold)).textCase(.uppercase).tracking(1.4)
                .foregroundStyle(light.muted).padding(.top,14)
            Text(daily.theme).font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.6)
                .foregroundStyle(light.accent).padding(.top,18)
            arrivingVerse.font(Theme.serif(26)).lineSpacing(5).tracking(-0.2)
                .fixedSize(horizontal:false,vertical:true).padding(.top,10)
                .accessibilityLabel(verseText).accessibilityIdentifier("home.verse")
            HStack(alignment:.firstTextBaseline) {
                Text(verseReference).font(.footnote.weight(.semibold)).foregroundStyle(light.accent)
                    .accessibilityIdentifier("home.reference")
                Spacer(minLength:8)
                Button(action:readInContext) {
                    HStack(spacing:4) { Text("Read in context"); Image(systemName:"arrow.right").font(.caption.weight(.semibold)) }
                        .font(.footnote.weight(.semibold)).foregroundStyle(light.ink.opacity(0.8)).frame(minHeight:44)
                }.buttonStyle(.plain).accessibilityIdentifier("home.readInContext")
            }.padding(.top,4)
            HStack(spacing:10) {
                Button { ritual = true } label: {
                    HStack(spacing:9) {
                        Image(systemName:doneToday ? "checkmark" : "sunrise.fill").font(.subheadline.weight(.semibold))
                        Text(doneToday ? "Done today · Revisit" : "Begin today").font(.body.weight(.semibold))
                        if !doneToday { Text("· 3 min").font(.body).opacity(0.75) }
                    }.frame(maxWidth:.infinity,minHeight:52)
                        .foregroundStyle(doneToday ? light.ink : beginText)
                        .background { Capsule().fill(doneToday ? AnyShapeStyle(light.ink.opacity(0.08)) : AnyShapeStyle(light.accent)) }
                        .overlay { if doneToday { Capsule().strokeBorder(light.ink.opacity(0.18),lineWidth:1) } }
                        .contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("home.begin")
                    .accessibilityHint("A three-step time with today’s verse: read, reflect and pray")
                ShareLink(item:"\(verseText)\n\(verseReference)\nhttps://aperiobible.com/#\(library.books[daily.passage.book].name.addingPercentEncoding(withAllowedCharacters:.urlPathAllowed) ?? "")/\(daily.passage.chapter)/\(daily.verse)") {
                    Image(systemName:"square.and.arrow.up").font(.body.weight(.medium)).foregroundStyle(light.ink)
                        .frame(width:52,height:52).overlay { Circle().strokeBorder(light.ink.opacity(0.2),lineWidth:1) }
                        .contentShape(Circle())
                }.accessibilityLabel("Share today’s verse").accessibilityIdentifier("home.share")
            }.padding(.top,10)
        }
        .padding(.horizontal,22).padding(.top,top+4).padding(.bottom,30)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background { TodayBackdrop() }
    }
    /// Dark text on the pale sage of Night's accent; paper-white on olive otherwise.
    private var beginText: Color { light.dark ? Color(hex:0x1D2120) : Color(hex:0xFAF9F6) }
    private func readInContext() {
        personal.update { $0.activeJourney = nil }
        navigation.read(daily.passage)
        navigation.selectedVerse = daily.verse
    }
    /// The verse, phrase by phrase. On the first open of the day the phrases
    /// fade in over about a second and a half; afterwards it is simply there.
    private var arrivingVerse: Text {
        thought.phrases.enumerated().reduce(Text("")) { text,item in
            text + Text(item.element).foregroundColor(light.ink.opacity(item.offset < revealed ? 1 : 0))
        }
    }
    private func arrive() {
        let today = RhythmWeek.key(Date())
        guard arrivalDay != today else { revealed = Int.max; return }
        arrivalDay = today
        guard !reduceMotion else { revealed = Int.max; return }
        let count = max(1,thought.phrases.count)
        revealed = 0
        Task { @MainActor in
            for index in 1...count {
                try? await Task.sleep(for:.milliseconds(1500 / count))
                withAnimation(.easeOut(duration:0.45)) { revealed = index }
            }
            revealed = Int.max
        }
    }

    // MARK: Continue, threads, tiles

    private var continueCard: some View {
        let place = personal.data.passage
        let chapters = library.valid(place) ? library.books[place.book].chapters.count : 1
        return Button { navigation.read(place) } label: {
            continueLayout(eyebrow:"Continue reading",title:library.name(place),
                           progress:Double(max(0,place.chapter))/Double(max(1,chapters)))
        }.buttonStyle(.plain).accessibilityIdentifier("home.continue")
    }
    /// Today's reading in the current plan, one tap from starting.
    private func todaysPlan(_ plan: ReadingPlan) -> some View {
        let status = personal.status(plan)
        let next = status.next ?? 0
        let doneToday = status.nextDoneToday
        return VStack(alignment:.leading,spacing:12) {
            Button { plans = PlansRoute(plan:plan.id) } label: {
                HStack(spacing:14) {
                    PlanCoverImage(plan:plan,library:library).frame(width:58,height:58).clipShape(RoundedRectangle(cornerRadius:12))
                    VStack(alignment:.leading,spacing:4) {
                        Text((doneToday ? "Up next · " : "Today’s reading · ") + "Day \(next+1) of \(plan.days.count)")
                            .font(.caption2.weight(.bold)).textCase(.uppercase).tracking(1.2).foregroundStyle(Theme.olive).lineLimit(1)
                        Text(plan.days[next].title).font(Theme.serif(20)).foregroundStyle(Theme.ink).lineLimit(2)
                        Text(plan.title + " · " + plan.days[next].reference).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                    }
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("home.plan.open")
            PlanProgressBar(fraction:status.fraction)
            HStack(spacing:10) {
                if doneToday {
                    Label("Today’s reading done",systemImage:"checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive)
                    Spacer()
                    Button("Read ahead") { planDay = PlanDayRoute(day:next,preview:false,plan:plan.id) }.font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.olive).frame(minHeight:44).accessibilityIdentifier("home.plan.start")
                } else {
                    Button { planDay = PlanDayRoute(day:next,preview:false,plan:plan.id) } label: {
                        HStack(spacing:8) { Image(systemName:"book.fill"); Text(status.behind >= 2 ? "Pick up where you left off" : "Start Day \(next+1)") }
                            .font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:46)
                            .foregroundStyle(Theme.isNight ? Theme.paper : Color.white).background(Theme.olive,in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("home.plan.start")
                }
            }
        }.padding(16)
            .background(Theme.card,in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
            .accessibilityElement(children:.contain).accessibilityIdentifier("home.plan")
    }
    private func continueLayout(eyebrow:String,title:String,progress:Double) -> some View {
        HStack(spacing:14) {
            VStack(alignment:.leading,spacing:5) {
                Text(eyebrow).font(.caption2.weight(.bold)).textCase(.uppercase).tracking(1.3).foregroundStyle(Theme.olive).lineLimit(1)
                Text(title).font(Theme.serif(19)).foregroundStyle(Theme.ink).lineLimit(2)
                ProgressLine(progress:progress,track:Theme.line,fill:Theme.olive).padding(.top,4)
            }
            Image(systemName:"chevron.right").font(.subheadline.weight(.bold)).foregroundStyle(Theme.paper)
                .frame(width:40,height:40).background(Theme.olive,in:Circle())
        }.padding(16)
            .background(Theme.card,in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
            .accessibilityElement(children:.combine)
            .accessibilityValue(Text(progress,format:.percent.precision(.fractionLength(0))) + Text(" complete"))
    }
    /// Seven quiet dots for this week. No counts, no streaks.
    private var weekRhythm: some View {
        let days = personal.data.rhythmDays ?? []
        let today = RhythmWeek.key(Date())
        return HStack(spacing:6) {
            Text("This week").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            Spacer(minLength:4)
            ForEach(RhythmWeek.days(),id:\.key) { day in
                let done = days.contains(day.key)
                let isToday = day.key == today
                let dot = VStack(spacing:4) {
                    Circle().fill(done ? Theme.olive : Color.clear)
                        .overlay { Circle().strokeBorder(done ? Theme.olive : Theme.muted.opacity(isToday ? 0.9 : 0.35),lineWidth:isToday && !done ? 1.5 : 1) }
                        .frame(width:12,height:12)
                    Text(day.letter).font(.system(size:10,weight:isToday ? .bold : .medium)).foregroundStyle(isToday ? Theme.ink : Theme.muted)
                }.frame(minWidth:26,minHeight:44).contentShape(Rectangle())
                if isToday {
                    Button(action:toggleToday) { dot }.buttonStyle(.plain)
                        .accessibilityLabel("Today, " + day.name + (done ? ", read" : ""))
                        .accessibilityHint(done ? "Unmark today" : "Mark today as read")
                        .accessibilityValue(done ? "done" : "not yet")
                        .accessibilityIdentifier("home.week.today")
                } else {
                    dot.accessibilityElement(children:.ignore)
                        .accessibilityLabel(day.name + (done ? ", read" : ""))
                }
            }
        }.padding(.horizontal,16).padding(.vertical,2)
            .background(Theme.card,in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
    }
    private func toggleToday() {
        let today = RhythmWeek.key(Date())
        personal.update { data in
            var days = data.rhythmDays ?? []
            if let index = days.firstIndex(of:today) { days.remove(at:index) } else { days.append(today) }
            data.rhythmDays = Array(days.suffix(120))
        }
    }
    private var plansRow: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(alignment:.firstTextBaseline) {
                Text("Reading plans").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.5).foregroundStyle(Theme.muted)
                Spacer()
                Button("Browse all") { plans = PlansRoute(plan:nil) }.font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive).frame(minHeight:44)
                    .accessibilityIdentifier("home.plans.browse")
            }.padding(.horizontal,20)
            ScrollView(.horizontal,showsIndicators:false) {
                LazyHStack(spacing:10) {
                    ForEach(suggested) { plan in
                        Button { plans = PlansRoute(plan:plan.id) } label: { PlanCard(plan:plan,library:library,compact:true) }.buttonStyle(.plain)
                            .accessibilityIdentifier("home.planCard.\(plan.id)")
                    }
                }.padding(.horizontal,20)
            }.frame(height:200)
        }
    }
    private var tiles: some View {
        HStack(spacing:10) {
            let score = personal.data.quizScores[daily.id]
            tile(title:"Today’s quiz",detail:score.map { "Done · \($0) of \(daily.questions.count) right" } ?? "\(daily.questions.count) questions · \(daily.book) \(daily.chapter)",
                 icon:score == nil ? "sparkles" : "checkmark.circle",id:"home.quiz") { quiz = true }
            let open = personal.data.prayers.filter { !$0.answered }.count
            tile(title:"Prayer",detail:open > 0 ? "\(open) on your list · Pray now" : "Bring what’s on your heart",icon:"hands.sparkles",id:"home.prayer") { navigation.tab = 2 }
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
}

/// The app shows light status-bar text over its graphite header. On Home's
/// light washes the clock and battery switch to dark text.
enum HomeStatusBar {
    @available(iOS, deprecated: 9.0)
    static func set(dark: Bool) {
        UIApplication.shared.setStatusBarStyle(dark ? .darkContent : .lightContent,animated:true)
    }
}

/// Today's verse as a complete thought: if the chosen verse stops mid-sentence,
/// the following verses are added (up to three in all) until the sentence ends;
/// otherwise it closes with an ellipsis.
struct DailyThought {
    let text: String
    let reference: String
    let phrases: [String]
    init(library: ContentLibrary, passage: Passage) {
        let verses = library.verses(passage)
        var parts = [String](); var last = passage.verse; var number = passage.verse
        while let verse = verses.first(where: { $0.v == number }) {
            parts.append(verse.t.trimmingCharacters(in:.whitespacesAndNewlines)); last = number
            if DailyThought.endsSentence(verse.t) || parts.count == 3 { break }
            number += 1
        }
        var joined = parts.joined(separator:" ")
        if !joined.isEmpty, !DailyThought.endsSentence(joined) {
            joined = joined.trimmingCharacters(in:CharacterSet(charactersIn:",;: —–")) + "…"
        }
        text = joined
        let base = library.name(passage,verse:true)
        reference = last > passage.verse ? "\(base)–\(last)" : base
        var pieces = [String](); var current = ""
        for character in joined {
            current.append(character)
            if character == " ", let previous = current.dropLast().last, ",;:.?!".contains(previous) {
                pieces.append(current); current = ""
            }
        }
        if !current.isEmpty { pieces.append(current) }
        phrases = pieces.isEmpty ? [joined] : pieces
    }
    static func endsSentence(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in:.whitespacesAndNewlines)
            .trimmingCharacters(in:CharacterSet(charactersIn:"”’\"')]"))
        return trimmed.last.map { ".?!".contains($0) } ?? false
    }
}

/// The current Monday-to-Sunday week, and the day keys saved for it.
enum RhythmWeek {
    struct Day { let key: String; let letter: String; let name: String }
    static func key(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier:.gregorian); formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = .current; formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from:date)
    }
    static func days(now: Date = Date()) -> [Day] {
        var calendar = Calendar(identifier:.gregorian); calendar.firstWeekday = 2
        let start = calendar.dateInterval(of:.weekOfYear,for:now)?.start ?? now
        return (0..<7).compactMap { offset in
            guard let date = calendar.date(byAdding:.day,value:offset,to:start) else { return nil }
            return Day(key:key(date),letter:date.formatted(.dateTime.weekday(.narrow)),name:date.formatted(.dateTime.weekday(.wide)))
        }
    }
}

/// A calm wash behind the verse: soft sage with a breath of olive at the top,
/// easing into paper white and a faint warm gray. Night is deep olive to
/// graphite. The page below continues in the same paper colour, so there is
/// no edge between them.
struct TodayBackdrop: View {
    /// The colour at the very top, also used behind the status bar.
    static var top: Color { Theme.isNight ? Color(hex:0x2C3530) : Color(hex:0xDDE3D0) }
    var body: some View {
        ZStack {
            if Theme.isNight {
                LinearGradient(stops:[.init(color:Self.top,location:0),.init(color:Color(hex:0x262D2A),location:0.45),
                                      .init(color:Theme.paper,location:1)],startPoint:.top,endPoint:.bottom)
                RadialGradient(colors:[Color(hex:0x536143).opacity(0.22),.clear],center:UnitPoint(x:0.15,y:0.32),startRadius:0,endRadius:380)
            } else {
                LinearGradient(stops:[.init(color:Self.top,location:0),.init(color:Color(hex:0xE9ECE2),location:0.4),
                                      .init(color:Color(hex:0xF3F2EE),location:0.75),.init(color:Theme.paper,location:1)],
                               startPoint:.top,endPoint:.bottom)
                RadialGradient(colors:[Color(hex:0x536143).opacity(0.08),.clear],center:UnitPoint(x:0.1,y:0.32),startRadius:0,endRadius:380)
                RadialGradient(colors:[Color(hex:0xCDD6B8).opacity(0.45),.clear],center:UnitPoint(x:0.95,y:0.3),startRadius:0,endRadius:280)
            }
        }.ignoresSafeArea(.container,edges:.top).accessibilityHidden(true)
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
/// Begin today: a short guided time with the verse, one step at a time.
/// Read, Reflect, Pray, then what was saved to the Journal.
struct TodayRitualView: View {
    let daily: DailyReading
    let thought: DailyThought
    let library: ContentLibrary
    let light: MorningLight
    let onReadInContext: () -> Void
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var reflection = ""
    @State private var prayer = ""
    @State private var finished = false
    @State private var savedReflection = false
    @State private var savedPrayer = false
    @FocusState private var writing: Bool
    private let titles = ["Read","Reflect","Pray"]

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                ForEach(titles.indices,id:\.self) { index in
                    VStack(alignment:.leading,spacing:6) {
                        Capsule().fill(index <= step ? Theme.olive : Theme.line).frame(height:4)
                        Text(titles[index]).font(.caption.weight(index == min(step,2) ? .bold : .medium))
                            .foregroundStyle(index <= step ? Theme.ink : Theme.muted)
                    }.frame(maxWidth:.infinity)
                }
                Button { dismiss() } label: {
                    Image(systemName:"xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink)
                        .frame(width:44,height:44)
                }.accessibilityLabel("Close").accessibilityIdentifier("ritual.close")
            }.padding(.leading,22).padding(.trailing,10).padding(.top,8)
                .accessibilityElement(children:.contain)
                .accessibilityValue("Step \(min(step,2)+1) of 3")
            TabView(selection:$step) {
                page { readStep }.tag(0)
                page { reflectStep }.tag(1)
                page { prayStep }.tag(2)
                page { doneStep }.tag(3)
            }.tabViewStyle(.page(indexDisplayMode:.never))
                .animation(reduceMotion ? nil : .easeInOut(duration:0.3),value:step)
            if step < 3 {
                Button { advance() } label: {
                    Text(step == 2 ? "Finish" : "Next").font(.body.weight(.semibold))
                        .frame(maxWidth:.infinity,minHeight:52).foregroundStyle(onAccent)
                        .background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).padding(.horizontal,22).padding(.bottom,12)
                    .accessibilityIdentifier("ritual.next")
            }
        }
        .background {
            ZStack(alignment:.top) {
                Theme.paper
                LinearGradient(colors:[TodayBackdrop.top,Theme.paper],startPoint:.top,endPoint:.bottom)
                    .frame(height:360)
            }.ignoresSafeArea()
        }
        .foregroundStyle(Theme.ink).tint(Theme.olive)
        .onChange(of:step) { _,new in writing = false; if new == 3 { finish() } }
    }
    private var onAccent: Color { Theme.isNight ? Color(hex:0x1D2120) : Color(hex:0xFAF9F6) }
    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView { VStack(alignment:.leading,spacing:18) { content() }.padding(.horizontal,24).padding(.vertical,26)
            .frame(maxWidth:.infinity,alignment:.leading) }
            .scrollDismissesKeyboard(.interactively)
    }
    private func eyebrow(_ text: String) -> some View {
        Text(text).font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.6).foregroundStyle(Theme.olive)
    }
    @ViewBuilder private var readStep: some View {
        eyebrow("Read · \(daily.theme)")
        Text(thought.text).font(Theme.serif(30)).lineSpacing(6).tracking(-0.3).fixedSize(horizontal:false,vertical:true)
            .accessibilityIdentifier("ritual.verse")
        Text(thought.reference + " · BSB").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive)
        Text("Read it slowly. Then read it once more, listening for one word that stays with you.")
            .font(.subheadline).lineSpacing(4).foregroundStyle(Theme.muted).padding(.top,6)
        Button(action:onReadInContext) {
            HStack(spacing:5) { Text("Read in context"); Image(systemName:"arrow.right") }.font(.subheadline.weight(.semibold))
                .frame(minHeight:44)
        }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("ritual.readInContext")
    }
    @ViewBuilder private var reflectStep: some View {
        eyebrow("Reflect")
        Text(daily.reflection).font(Theme.serif(26).italic()).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
        writingBox(text:$reflection,placeholder:"Write a sentence or two…",id:"ritual.reflection")
        Text("Saved privately with this verse in your Journal.").font(.caption).foregroundStyle(Theme.muted)
    }
    @ViewBuilder private var prayStep: some View {
        eyebrow("Pray")
        Text(daily.prayerPrompt).font(Theme.serif(24)).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
        writingBox(text:$prayer,placeholder:"Your prayer, in your own words…",id:"ritual.prayer")
        Text("Saved privately to your prayers. Leave it blank to pray quietly.").font(.caption).foregroundStyle(Theme.muted)
    }
    @ViewBuilder private var doneStep: some View {
        VStack(alignment:.leading,spacing:16) {
            Image(systemName:"checkmark").font(.title2.weight(.semibold)).foregroundStyle(onAccent)
                .frame(width:56,height:56).background(Theme.olive,in:Circle()).padding(.top,30)
            Text(savedReflection || savedPrayer ? "Saved to your Journal" : "Done for today")
                .font(Theme.serif(30)).accessibilityIdentifier("ritual.doneTitle")
            VStack(alignment:.leading,spacing:8) {
                if savedReflection { Label("Your reflection, with \(thought.reference)",systemImage:"note.text") }
                if savedPrayer { Label("Your prayer, in Prayer",systemImage:"hands.sparkles") }
                if !savedReflection && !savedPrayer { Text("Carry this verse with you today.") }
            }.font(.subheadline).foregroundStyle(Theme.muted)
            if savedReflection || savedPrayer {
                Button {
                    navigation.tab = savedPrayer && !savedReflection ? 2 : (savedReflection ? 3 : 2)
                    dismiss()
                } label: {
                    Text("Open Journal").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                        .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).padding(.top,10).accessibilityIdentifier("ritual.openJournal")
            }
            Button { dismiss() } label: {
                Text("Back to Today").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                    .overlay { Capsule().strokeBorder(Theme.line,lineWidth:1) }
            }.buttonStyle(.plain).accessibilityIdentifier("ritual.done")
        }
    }
    private func writingBox(text: Binding<String>, placeholder: String, id: String) -> some View {
        ZStack(alignment:.topLeading) {
            if text.wrappedValue.isEmpty {
                Text(placeholder).font(Theme.serif(18)).foregroundStyle(Theme.muted.opacity(0.8))
                    .padding(.horizontal,16).padding(.vertical,16).allowsHitTesting(false)
            }
            TextEditor(text:text).font(Theme.serif(18)).scrollContentBackground(.hidden)
                .padding(.horizontal,11).padding(.vertical,8).frame(minHeight:150)
                .focused($writing).accessibilityLabel(placeholder).accessibilityIdentifier(id)
        }.background(Theme.card,in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
    }
    private func advance() {
        writing = false
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.3)) { step = min(3,step + 1) }
    }
    /// Saves what was written: the reflection as a note on the verse (Saved),
    /// the prayer in Prayer. Marks today in the week rhythm.
    private func finish() {
        guard !finished else { return }
        finished = true
        let note = reflection.trimmingCharacters(in:.whitespacesAndNewlines)
        let words = prayer.trimmingCharacters(in:.whitespacesAndNewlines)
        let day = Date().formatted(date:.abbreviated,time:.omitted)
        let today = RhythmWeek.key(Date())
        personal.update { data in
            if !note.isEmpty {
                let entry = "\(day) · \(note)"
                if let index = data.annotations.firstIndex(where: { $0.passage == daily.passage }) {
                    let existing = data.annotations[index].note
                    data.annotations[index].note = existing.isEmpty ? entry : existing + "\n\n" + entry
                    data.annotations[index].updated = Date()
                } else {
                    data.annotations.append(Annotation(passage:daily.passage,note:entry))
                }
            }
            if !words.isEmpty { data.prayers.insert(Prayer(title:daily.theme,body:words),at:0) }
            var days = data.rhythmDays ?? []
            if !days.contains(today) { days.append(today) }
            data.rhythmDays = Array(days.suffix(120))
        }
        savedReflection = !note.isEmpty
        savedPrayer = !words.isEmpty
    }
}
