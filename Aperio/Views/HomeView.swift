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
    var hills: (far: Color, near: Color) {
        switch self {
        case .morning: (Color(hex:0xC9B48C),Color(hex:0x8E9467))
        case .midday: (Color(hex:0xB9C6A4),Color(hex:0x7F8F63))
        case .evening: (Color(hex:0xB98F84),Color(hex:0x7D6E5C))
        case .night: (Color(hex:0x2F393A),Color(hex:0x394442))
        }
    }
}

struct HomeView: View {
    let library: ContentLibrary
    var onSearch: () -> Void = {}
    var onDailyVerse: () -> Void = {}
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var allThreads = false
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
    private var light: MorningLight { Theme.isNight ? .night : MorningLight(hour:hour) }
    private var thought: DailyThought { DailyThought(library:library,passage:daily.passage) }
    private var verseText: String { thought.text }
    private var verseReference: String { thought.reference + " · BSB" }
    private var doneToday: Bool { (personal.data.rhythmDays ?? []).contains(RhythmWeek.key(Date())) }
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
                    continueCard.padding(.horizontal,20).padding(.top,6)
                    weekRhythm.padding(.horizontal,20).padding(.top,10)
                    threads.padding(.top,24)
                    tiles.padding(.horizontal,20).padding(.top,22)
                }.padding(.bottom,AperioTabBar.clearance+24)
            }.ignoresSafeArea(.container,edges:.top)
                .overlay(alignment:.top) {
                    // Keeps the clock and battery readable when the page scrolls beneath them.
                    light.colors[0].frame(height:outer.safeAreaInsets.top)
                        .ignoresSafeArea(.container,edges:.top).allowsHitTesting(false)
                }
        }
        .onAppear { HomeStatusBar.set(dark:!light.dark); arrive() }
        .onChange(of:light.dark) { _,dark in HomeStatusBar.set(dark:!dark) }
        .onDisappear { HomeStatusBar.set(dark:false) }
        .fullScreenCover(isPresented:$ritual) {
            TodayRitualView(daily:daily,thought:thought,library:library,light:light,
                            onReadInContext:{ ritual = false; readInContext() })
                .environmentObject(personal).environmentObject(navigation)
        }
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
        .padding(.horizontal,22).padding(.top,top+4).padding(.bottom,58)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background { LivingSky(light:light,hour:hour) }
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

/// An illustrated horizon behind the verse. The sun climbs from low left at
/// dawn to high at noon and sets low right; night brings a moon and stars.
/// Its glow drifts very slowly, and holds still under Reduce Motion.
struct LivingSky: View {
    let light: MorningLight
    let hour: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var arc: Double { min(1,max(0,(Double(hour) + 0.5 - 5) / 16)) }
    var body: some View {
        GeometryReader { geometry in
            if reduceMotion {
                scene(size:geometry.size,time:0)
            } else {
                TimelineView(.animation(minimumInterval:1/12)) { context in
                    scene(size:geometry.size,time:context.date.timeIntervalSinceReferenceDate)
                }
            }
        }.clipped().accessibilityHidden(true)
    }
    private func scene(size: CGSize, time: Double) -> some View {
        let w = size.width, h = size.height
        let sway = sin(time / 9)
        return ZStack {
            LinearGradient(colors:light.colors,startPoint:.top,endPoint:.bottom)
            if light == .night {
                ForEach(Array(LivingSky.stars.enumerated()),id:\.offset) { index,star in
                    Circle().fill(Color.white.opacity(0.55 + 0.3 * sin(time / 2.5 + Double(index))))
                        .frame(width:star.2,height:star.2).position(x:w * star.0,y:h * star.1)
                }
                let moon = CGPoint(x:w * 0.56,y:h * 0.15)
                RadialGradient(colors:[Color(hex:0xF1EEDD).opacity(0.22),Color(hex:0xF1EEDD).opacity(0)],center:.center,startRadius:0,endRadius:90)
                    .frame(width:180,height:180).position(moon).offset(x:sway * 4)
                CrescentShape().fill(Color(hex:0xF1EEDD)).frame(width:30,height:30).position(moon)
            } else {
                // The sun travels across the band above the verse: low left at dawn,
                // high at noon, low right at dusk.
                let sun = CGPoint(x:w * (0.10 + 0.80 * arc),y:h * (0.27 - 0.17 * sin(.pi * arc)))
                RadialGradient(colors:[sunColor.opacity(0.85),sunColor.opacity(0.25),sunColor.opacity(0)],center:.center,startRadius:0,endRadius:190)
                    .frame(width:380,height:380).position(sun).offset(x:sway * 10,y:cos(time / 11) * 6)
                Circle().fill(sunColor).frame(width:52,height:52).blur(radius:1.5).position(sun)
            }
            hill(width:w,height:h,base:h - 64,rise:30,phase:0.30).fill(light.hills.far.opacity(light.dark ? 1 : 0.45))
            hill(width:w,height:h,base:h - 40,rise:22,phase:0.72).fill(light.hills.near.opacity(light.dark ? 1 : 0.40))
            hill(width:w,height:h,base:h - 16,rise:10,phase:0.45).fill(Theme.paper)
        }
    }
    private var sunColor: Color {
        switch light { case .morning: Color(hex:0xFFC873); case .midday: Color(hex:0xFFEFB8); default: Color(hex:0xF29A6E) }
    }
    /// A soft rolling hill whose crest sits at `phase` across the width.
    private func hill(width: CGFloat, height: CGFloat, base: CGFloat, rise: CGFloat, phase: CGFloat) -> Path {
        Path { path in
            path.move(to:CGPoint(x:0,y:base))
            path.addCurve(to:CGPoint(x:width,y:base + rise * 0.3),
                          control1:CGPoint(x:width * phase * 0.6,y:base - rise),
                          control2:CGPoint(x:width * (phase + (1 - phase) * 0.5),y:base - rise * 0.8))
            path.addLine(to:CGPoint(x:width,y:height)); path.addLine(to:CGPoint(x:0,y:height)); path.closeSubpath()
        }
    }
    /// A crescent: the full moon with an offset disc taken out of it.
    struct CrescentShape: Shape {
        func path(in rect: CGRect) -> Path {
            Path(ellipseIn:rect).subtracting(Path(ellipseIn:rect.offsetBy(dx:rect.width * 0.32,dy:-rect.height * 0.2)))
        }
    }
    private static let stars: [(CGFloat,CGFloat,CGFloat)] = [
        (0.08,0.07,2),(0.18,0.18,1.5),(0.30,0.05,2.5),(0.42,0.14,1.5),(0.55,0.06,2),(0.63,0.21,1.5),
        (0.93,0.28,2),(0.70,0.04,1.5),(0.12,0.33,1.5),(0.48,0.30,1.5),(0.86,0.42,1.5),(0.25,0.44,2)]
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
                LinearGradient(colors:[light.colors[light.dark ? 2 : 1].opacity(Theme.isNight ? 0.6 : 0.55),Theme.paper],startPoint:.top,endPoint:.bottom)
                    .frame(height:320)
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
