import SwiftUI
import UIKit

// MARK: Progress

extension PersonalStore {
    func status(_ plan: ReadingPlan) -> PlanStatus { PlanStatus(plan:plan,progress:data.planProgress?[plan.id]) }
    /// Plans in progress, most recently read first.
    func activePlans(_ library: ContentLibrary) -> [ReadingPlan] {
        let progress = data.planProgress ?? [:]
        return library.plans.filter { plan in progress[plan.id].map { $0.finished == nil } ?? false }
            .sorted { (progress[$0.id]?.lastCompleted ?? progress[$0.id]!.started) > (progress[$1.id]?.lastCompleted ?? progress[$1.id]!.started) }
    }
    func startPlan(_ plan: ReadingPlan) {
        update { data in
            var all = data.planProgress ?? [:]
            if all[plan.id] == nil || all[plan.id]?.finished != nil { all[plan.id] = PlanProgress(started:Calendar.current.startOfDay(for:Date())) }
            data.planProgress = all
            data.activePlan = plan.id
        }
    }
    /// Marks a day read and keeps the reflection with the plan and with the passage's note.
    func complete(_ plan: ReadingPlan, day: Int, reflection: String, library: ContentLibrary) {
        let note = reflection.trimmingCharacters(in:.whitespacesAndNewlines)
        update { data in
            var all = data.planProgress ?? [:]
            var progress = all[plan.id] ?? PlanProgress(started:Calendar.current.startOfDay(for:Date()))
            if !progress.done.contains(day) { progress.done.append(day) }
            if !note.isEmpty { progress.reflections[String(day)] = note }
            progress.lastCompleted = Date()
            if Set(progress.done).filter({ plan.days.indices.contains($0) }).count == plan.days.count, progress.finished == nil { progress.finished = Date() }
            all[plan.id] = progress
            data.planProgress = all
            data.activePlan = progress.finished == nil ? plan.id : data.activePlan == plan.id ? nil : data.activePlan
            // Plan readings count toward the chapters you've read.
            var read = data.chaptersRead ?? []
            for reading in plan.days[day].readings { if let p = library.passage(reading), !read.contains("\(p.book):\(p.chapter)") { read.append("\(p.book):\(p.chapter)") } }
            data.chaptersRead = read
            if !note.isEmpty, let first = plan.days[day].readings.first, let passage = library.passage(first) {
                let entry = "\(plan.title), day \(day+1) · \(note)"
                if let index = data.annotations.firstIndex(where: { $0.passage == passage }) {
                    let existing = data.annotations[index].note
                    data.annotations[index].note = existing.isEmpty ? entry : existing + "\n\n" + entry
                    data.annotations[index].updated = Date()
                } else { data.annotations.append(Annotation(passage:passage,note:entry)) }
            }
            let today = RhythmWeek.key(Date())
            var days = data.rhythmDays ?? []
            if !days.contains(today) { days.append(today) }
            data.rhythmDays = Array(days.suffix(120))
        }
    }
    /// Moves the schedule so the next unread day is today. Nothing read is lost.
    func shift(_ plan: ReadingPlan) {
        let start = status(plan).shiftedStart
        update { $0.planProgress?[plan.id]?.started = start }
    }
    func restart(_ plan: ReadingPlan) {
        update { data in
            data.planProgress?[plan.id] = PlanProgress(started:Calendar.current.startOfDay(for:Date()))
            data.activePlan = plan.id
        }
    }
    func remove(_ plan: ReadingPlan) {
        update { data in
            data.planProgress?[plan.id] = nil
            if data.activePlan == plan.id { data.activePlan = nil }
        }
    }
    /// Carries progress from the earlier threads into plans, once.
    func migrateThreadsToPlans(_ library: ContentLibrary) {
        guard data.planProgress == nil else { return }
        update { data in
            var all = [String:PlanProgress]()
            for (id,count) in data.journeyProgress where count > 0 {
                guard let plan = library.plan(id) else { continue }
                let done = Array(0..<min(count,plan.days.count))
                let start = Calendar.current.date(byAdding:.day,value:-done.count,to:Calendar.current.startOfDay(for:Date())) ?? Date()
                all[id] = PlanProgress(started:start,done:done,lastCompleted:nil,finished:done.count == plan.days.count ? Date() : nil)
            }
            data.planProgress = all
            if let journey = data.activeJourney, library.plan(journey) != nil { data.activePlan = journey }
            data.activeJourney = nil
        }
    }
}

// MARK: Shared pieces

struct PlanCoverImage: View {
    let plan: ReadingPlan
    let library: ContentLibrary
    var body: some View {
        GeometryReader { box in
            Group {
                if let image = UIImage(contentsOfFile:library.root.appendingPathComponent(plan.cover).path) {
                    Image(uiImage:image).resizable().scaledToFill()
                } else {
                    LinearGradient(colors:[Color(hex:0x536143),Color(hex:0x303536)],startPoint:.topLeading,endPoint:.bottomTrailing)
                }
            }.frame(width:box.size.width,height:box.size.height).clipped()
        }.accessibilityHidden(true)
    }
}

struct PlanMeta: View {
    let plan: ReadingPlan
    var light = false
    var body: some View {
        HStack(spacing:12) {
            Label("\(plan.days.count) \(plan.days.count == 1 ? "day" : "days")",systemImage:"calendar")
            Label("\(plan.minutes) min a day",systemImage:"clock")
        }.font(.caption.weight(.semibold)).labelStyle(.titleAndIcon)
            .foregroundStyle(light ? Color.white.opacity(0.85) : Theme.muted)
    }
}

/// A slim progress bar used on plan cards.
struct PlanProgressBar: View {
    let fraction: Double
    var track = Theme.line
    var fill = Theme.olive
    var body: some View {
        GeometryReader { bar in
            ZStack(alignment:.leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width:max(fraction > 0 ? 6 : 0,bar.size.width*min(1,fraction)))
            }
        }.frame(height:4).accessibilityHidden(true)
    }
}

/// A plan card with its cover: wide for the library, narrow for Today's row.
struct PlanCard: View {
    let plan: ReadingPlan
    let library: ContentLibrary
    var compact = false
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        let status = personal.status(plan)
        ZStack(alignment:.bottomLeading) {
            PlanCoverImage(plan:plan,library:library)
            LinearGradient(colors:[.clear,Color.black.opacity(0.15),Color(hex:0x1F2422).opacity(0.92)],startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:compact ? 4 : 7) {
                if status.finished {
                    Label("Finished",systemImage:"checkmark.seal.fill").font(.caption2.weight(.bold)).foregroundStyle(Color(hex:0xCDD6B8))
                } else if status.started {
                    Text("Day \(min((status.next ?? 0)+1,plan.days.count)) of \(plan.days.count)").font(.caption2.weight(.bold)).foregroundStyle(Color(hex:0xCDD6B8))
                } else {
                    Text("\(plan.days.count) \(plan.days.count == 1 ? "DAY" : "DAYS")").font(.caption2.weight(.bold)).tracking(1.2).foregroundStyle(Color(hex:0xCDD6B8))
                }
                Text(plan.title).font(Theme.serif(compact ? 18 : 25)).tracking(-0.3).foregroundStyle(.white)
                    .lineLimit(compact ? 3 : 2).fixedSize(horizontal:false,vertical:true)
                if !compact {
                    Text(plan.subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.85)).lineLimit(2)
                    PlanMeta(plan:plan,light:true).padding(.top,2)
                }
                if status.started && !status.finished {
                    PlanProgressBar(fraction:status.fraction,track:.white.opacity(0.25),fill:Color(hex:0xCDD6B8)).padding(.top,4)
                }
            }.padding(compact ? 13 : 20)
        }
        .frame(width:compact ? 156 : nil,height:compact ? 200 : 236)
        .frame(maxWidth:compact ? 156 : .infinity)
        .clipShape(RoundedRectangle(cornerRadius:compact ? 16 : 20))
        .contentShape(RoundedRectangle(cornerRadius:compact ? 16 : 20))
        .accessibilityElement(children:.combine).accessibilityAddTraits(.isButton)
        .accessibilityValue(status.started ? "\(status.doneCount) of \(plan.days.count) days read" : "\(plan.days.count) days")
    }
}

// MARK: Library

/// Which plan the plans sheet should open on, if any.
struct PlansRoute: Identifiable { let id = UUID(); var plan: String? }

/// Reading plans: what you're reading, and plans to find for what you need.
struct PlansSheet: View {
    let library: ContentLibrary
    let route: PlansRoute
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @Environment(\.dismiss) private var dismiss
    @State private var path = [String]()
    var body: some View {
        NavigationStack(path:$path) {
            PlansLibraryView(library:library)
                .navigationDestination(for:String.self) { id in
                    if let plan = library.plan(id) { PlanDetailView(plan:plan,library:library,onLeave:{ dismiss() }) }
                }
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() }.accessibilityIdentifier("plans.done") } }
        }.tint(Theme.olive)
            .onAppear { if let plan = route.plan, path.isEmpty { path = [plan] } }
    }
}

struct PlansLibraryView: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @State private var need = "All"
    @State private var length = PlanLength.any
    private var shown: [ReadingPlan] {
        library.plans.filter { plan in
            (need == "All" || plan.needs.contains(need)) && (length == .any || plan.length == length)
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:0) {
                VStack(alignment:.leading,spacing:8) {
                    Eyebrow(text:"Reading plans")
                    Text("A little Scripture,\nevery day.").font(Theme.serif(34)).tracking(-0.8).fixedSize(horizontal:false,vertical:true)
                    Text("Go at your own pace. Miss a day? Your plan waits for you.").font(.subheadline).foregroundStyle(Theme.muted)
                }.padding(.horizontal,20).padding(.top,8)
                let active = personal.activePlans(library)
                if !active.isEmpty {
                    sectionTitle("Your plans").padding(.top,26)
                    VStack(spacing:10) {
                        ForEach(active) { plan in
                            NavigationLink(value:plan.id) { activeRow(plan) }.buttonStyle(.plain)
                                .accessibilityIdentifier("plans.active.\(plan.id)")
                        }
                    }.padding(.horizontal,20)
                }
                sectionTitle("What do you need?").padding(.top,28)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack(spacing:8) {
                        ForEach(["All"] + PlanCatalog.needs,id:\.self) { option in
                            Button { withAnimation(.easeOut(duration:0.2)) { need = option } } label: {
                                Text(option).font(.subheadline.weight(.semibold))
                                    .padding(.horizontal,14).frame(minHeight:38)
                                    .foregroundStyle(need == option ? (Theme.isNight ? Theme.paper : Color.white) : Theme.ink)
                                    .background(need == option ? AnyShapeStyle(Theme.olive) : AnyShapeStyle(Theme.card),in:Capsule())
                                    .overlay { Capsule().strokeBorder(need == option ? Color.clear : Theme.line,lineWidth:1) }
                            }.buttonStyle(.plain).accessibilityIdentifier("plans.need.\(option)")
                                .accessibilityAddTraits(need == option ? .isSelected : [])
                        }
                    }.padding(.horizontal,20)
                }
                Picker("Length",selection:$length) {
                    ForEach(PlanLength.allCases) { Text($0 == .any ? "Any" : $0 == .short ? "≤ 1 week" : $0 == .weeks ? "Weeks" : "Longer").tag($0) }
                }.pickerStyle(.segmented).padding(.horizontal,20).padding(.top,12)
                    .accessibilityIdentifier("plans.length")
                LazyVStack(spacing:14) {
                    ForEach(shown) { plan in
                        NavigationLink(value:plan.id) { PlanCard(plan:plan,library:library) }.buttonStyle(.plain)
                            .accessibilityIdentifier("plans.card.\(plan.id)")
                    }
                    if shown.isEmpty {
                        EmptyState(title:"Nothing here yet",detail:"Try another length, or choose All.",icon:"book")
                    }
                }.padding(.horizontal,20).padding(.top,16).padding(.bottom,30)
            }
        }.background(alignment:.top) {
            ZStack(alignment:.top) { Theme.paper; LinearGradient(colors:[TodayBackdrop.top,Theme.paper],startPoint:.top,endPoint:.bottom).frame(height:520) }.ignoresSafeArea()
        }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
    }
    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.5).foregroundStyle(Theme.muted)
            .padding(.horizontal,20).padding(.bottom,10)
    }
    private func activeRow(_ plan: ReadingPlan) -> some View {
        let status = personal.status(plan)
        return HStack(spacing:14) {
            PlanCoverImage(plan:plan,library:library).frame(width:64,height:64).clipShape(RoundedRectangle(cornerRadius:12))
            VStack(alignment:.leading,spacing:5) {
                Text(plan.title).font(Theme.serif(18)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(status.next.map { "Day \($0+1) · " + plan.days[$0].title } ?? "Finished").font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                PlanProgressBar(fraction:status.fraction).padding(.top,3)
            }
            Image(systemName:"chevron.right").font(.caption.weight(.bold)).foregroundStyle(Theme.muted)
        }.padding(12).background(Theme.card,in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
    }
}

// MARK: Plan detail

struct PlanDetailView: View {
    let plan: ReadingPlan
    let library: ContentLibrary
    var onLeave: () -> Void = {}
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var openDay: PlanDayRoute?
    @State private var confirmRemove = false
    var body: some View {
        let status = personal.status(plan)
        ScrollView {
            VStack(alignment:.leading,spacing:0) {
                hero(status)
                VStack(alignment:.leading,spacing:18) {
                    Text(plan.about).font(Theme.serif(19)).lineSpacing(5).foregroundStyle(Theme.ink).fixedSize(horizontal:false,vertical:true)
                    primaryButton(status)
                    if status.started && status.behind >= 2 { graceCard(status) }
                    if status.finished { recap(status) }
                    Text("Your path").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.5).foregroundStyle(Theme.muted).padding(.top,10)
                    path(status)
                    if let credit = plan.photoCredit {
                        Text("Photo: \(credit) / Unsplash").font(.caption2).foregroundStyle(Theme.muted.opacity(0.8))
                            .frame(maxWidth:.infinity,alignment:.center).padding(.top,8).accessibilityIdentifier("plan.photoCredit")
                    }
                }.padding(.horizontal,20).padding(.top,20).padding(.bottom,40)
            }
        }.background(Theme.paper.ignoresSafeArea())
            .ignoresSafeArea(.container,edges:.top)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if status.started {
                    ToolbarItem(placement:.topBarTrailing) {
                        Menu {
                            if !status.finished { Button("Shift my plan to today",systemImage:"calendar.badge.clock") { personal.shift(plan) } }
                            Button("Start over",systemImage:"arrow.counterclockwise") { personal.restart(plan) }
                            Button("Remove from my plans",systemImage:"xmark",role:.destructive) { confirmRemove = true }
                        } label: { Image(systemName:"ellipsis.circle") }.accessibilityLabel("Plan options").accessibilityIdentifier("plan.options")
                    }
                }
            }
            .confirmationDialog("Remove this plan?",isPresented:$confirmRemove,titleVisibility:.visible) {
                Button("Remove plan",role:.destructive) { personal.remove(plan) }
            } message: { Text("Your reflections stay in your Journal.") }
            .fullScreenCover(item:$openDay) { route in
                PlanDayView(plan:plan,day:route.day,library:library,preview:route.preview,onOpenBible:{ passage in
                    openDay = nil; onLeave(); navigation.read(passage)
                }).environmentObject(personal).environmentObject(navigation)
            }
    }
    private func hero(_ status: PlanStatus) -> some View {
        ZStack(alignment:.bottomLeading) {
            if let video = plan.video {
                MotionCover(url:library.root.appendingPathComponent(video),poster:library.root.appendingPathComponent(plan.cover))
                    .frame(height:340).frame(maxWidth:.infinity).clipped()
            } else {
                PlanCoverImage(plan:plan,library:library).frame(height:340)
            }
            LinearGradient(stops:[.init(color:.black.opacity(0.25),location:0),.init(color:.clear,location:0.3),
                                  .init(color:Color(hex:0x1F2422).opacity(0.85),location:0.85),.init(color:Color(hex:0x1F2422),location:1)],
                           startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:8) {
                Text(plan.needs.joined(separator:" · ").uppercased()).font(.caption2.weight(.bold)).tracking(1.4).foregroundStyle(Color(hex:0xCDD6B8))
                Text(plan.title).font(Theme.serif(34)).tracking(-0.8).foregroundStyle(.white).fixedSize(horizontal:false,vertical:true)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("plan.title")
                Text(plan.subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.85))
                HStack {
                    PlanMeta(plan:plan,light:true)
                    Spacer()
                    if status.started {
                        Text("\(status.doneCount)/\(plan.days.count)").font(.caption.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal,10).padding(.vertical,5).background(.white.opacity(0.18),in:Capsule())
                    }
                }.padding(.top,4)
            }.padding(20)
        }.frame(height:340)
    }
    @ViewBuilder private func primaryButton(_ status: PlanStatus) -> some View {
        let label: String = !status.started ? "Start this plan" : status.finished ? "Read it again" : status.nextDoneToday ? "Read ahead · Day \((status.next ?? 0)+1)" : "Today’s reading · Day \((status.next ?? 0)+1)"
        Button {
            if !status.started { personal.startPlan(plan); openDay = PlanDayRoute(day:0,preview:false) }
            else if status.finished { personal.restart(plan); openDay = PlanDayRoute(day:0,preview:false) }
            else { openDay = PlanDayRoute(day:status.next ?? 0,preview:false) }
        } label: {
            HStack(spacing:8) {
                Image(systemName:status.started && !status.finished ? "book.fill" : status.finished ? "arrow.counterclockwise" : "play.fill").font(.subheadline)
                Text(label).font(.body.weight(.semibold))
            }.frame(maxWidth:.infinity,minHeight:54).foregroundStyle(Theme.isNight ? Theme.paper : Color.white)
                .background(Theme.olive,in:Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier("plan.primary")
        if !status.started {
            Text("Start any day. If life gets busy, your plan simply waits.").font(.caption).foregroundStyle(Theme.muted)
                .frame(maxWidth:.infinity)
        }
    }
    /// Grace, not guilt: a gentle way back after missed days.
    private func graceCard(_ status: PlanStatus) -> some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:10) {
                Image(systemName:"leaf").foregroundStyle(Theme.olive)
                Text("Welcome back").font(Theme.serif(21))
            }
            Text("Life happens. Pick up with Day \((status.next ?? 0)+1) whenever you’re ready. You can also move your schedule so today is Day \((status.next ?? 0)+1).")
                .font(.subheadline).lineSpacing(3).foregroundStyle(Theme.muted).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:10) {
                Button { personal.shift(plan) } label: {
                    Text("Shift my plan").font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:44)
                        .foregroundStyle(Theme.isNight ? Theme.paper : Color.white).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("plan.shift")
                Button { openDay = PlanDayRoute(day:status.next ?? 0,preview:false) } label: {
                    Text("Catch up").font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:44)
                        .foregroundStyle(Theme.olive).overlay { Capsule().strokeBorder(Theme.olive.opacity(0.5),lineWidth:1) }
                }.buttonStyle(.plain).accessibilityIdentifier("plan.catchUp")
            }
        }.padding(18).background(Theme.sage.opacity(Theme.isNight ? 0.12 : 0.3),in:RoundedRectangle(cornerRadius:18))
            .accessibilityElement(children:.contain).accessibilityIdentifier("plan.grace")
    }
    /// After the last day: the reflections written along the way.
    private func recap(_ status: PlanStatus) -> some View {
        let notes = (status.progress?.reflections ?? [:]).compactMap { key,value in Int(key).map { ($0,value) } }.sorted { $0.0 < $1.0 }
        return VStack(alignment:.leading,spacing:14) {
            HStack(spacing:10) {
                Image(systemName:"checkmark.seal.fill").font(.title2).foregroundStyle(Theme.olive)
                VStack(alignment:.leading,spacing:2) {
                    Text("You finished this plan").font(Theme.serif(22))
                    if let date = status.progress?.finished { Text(date,format:.dateTime.month(.wide).day().year()).font(.caption).foregroundStyle(Theme.muted) }
                }
            }
            if notes.isEmpty {
                Text("Thank God for every day you spent in His Word.").font(.subheadline).foregroundStyle(Theme.muted)
            } else {
                Text("What you wrote along the way").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.2).foregroundStyle(Theme.muted)
                ForEach(notes,id:\.0) { day,note in
                    VStack(alignment:.leading,spacing:4) {
                        Text("Day \(day+1) · \(plan.days[min(day,plan.days.count-1)].title)").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                        Text(note).font(Theme.serif(17)).italic().foregroundStyle(Theme.ink).fixedSize(horizontal:false,vertical:true)
                    }
                }
            }
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(Theme.card,in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
            .accessibilityIdentifier("plan.recap")
    }
    /// Every day as a step on a path: read days filled, the next one lit, later days soft.
    private func path(_ status: PlanStatus) -> some View {
        let done = Set(status.progress?.done ?? [])
        // Long plans show a window around the next day, so the path stays readable.
        let next = status.next ?? plan.days.count-1
        let window: Range<Int> = plan.days.count > 40 ? max(0,next-3)..<min(plan.days.count,next+12) : 0..<plan.days.count
        return VStack(alignment:.leading,spacing:0) {
            if window.lowerBound > 0 {
                Text("\(window.lowerBound) earlier days").font(.caption).foregroundStyle(Theme.muted).padding(.leading,46).padding(.bottom,8)
            }
            ForEach(Array(window),id:\.self) { index in
                let isDone = done.contains(index)
                let isNext = status.started && index == status.next
                Button { openDay = PlanDayRoute(day:index,preview:!status.started) } label: {
                    HStack(alignment:.top,spacing:14) {
                        VStack(spacing:0) {
                            ZStack {
                                Circle().fill(isDone ? Theme.olive : isNext ? Theme.card : Theme.paper)
                                Circle().strokeBorder(isDone ? Theme.olive : isNext ? Theme.olive : Theme.line,lineWidth:isNext ? 2.5 : 1.5)
                                if isDone { Image(systemName:"checkmark").font(.caption.weight(.bold)).foregroundStyle(Theme.isNight ? Theme.paper : Color.white) }
                                else { Text("\(index+1)").font(.caption.weight(.bold)).foregroundStyle(isNext ? Theme.olive : Theme.muted) }
                            }.frame(width:32,height:32)
                            if index < window.upperBound-1 {
                                Rectangle().fill(isDone ? Theme.olive.opacity(0.6) : Theme.line).frame(width:2).frame(minHeight:30,maxHeight:.infinity)
                            }
                        }
                        VStack(alignment:.leading,spacing:3) {
                            if isNext {
                                Text(status.nextDoneToday ? "UP NEXT" : "TODAY").font(.caption2.weight(.bold)).tracking(1.3).foregroundStyle(Theme.olive)
                            }
                            Text(plan.days[index].title).font(Theme.serif(isNext ? 20 : 17)).foregroundStyle(isDone ? Theme.muted : Theme.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                            Text(plan.days[index].reference).font(.caption).foregroundStyle(Theme.muted)
                        }.padding(.top,isNext ? 0 : 5).padding(.bottom,18)
                        Spacer(minLength:0)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityElement(children:.combine)
                    .accessibilityLabel("Day \(index+1), \(plan.days[index].title), \(plan.days[index].reference)")
                    .accessibilityValue(isDone ? "Read" : isNext ? "Next" : "")
                    .accessibilityIdentifier("plan.day.\(index)")
            }
            if window.upperBound < plan.days.count {
                Text("\(plan.days.count-window.upperBound) more days").font(.caption).foregroundStyle(Theme.muted).padding(.leading,46)
            }
        }
    }
}

struct PlanDayRoute: Identifiable { var id: String { "\(plan ?? ""):\(day)" }; let day: Int; let preview: Bool; var plan: String? = nil }

// MARK: A plan day

/// One day of a plan, like Begin today: set the scene, read, reflect, then mark it done.
struct PlanDayView: View {
    let plan: ReadingPlan
    let day: Int
    let library: ContentLibrary
    var preview = false
    var onOpenBible: (Passage) -> Void = { _ in }
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var reflection = ""
    @State private var completed = false
    @State private var celebrate = false
    @FocusState private var writing: Bool
    private var item: PlanDay { plan.days[day] }
    private var titles: [String] { preview ? ["Begin","Read"] : ["Begin","Read","Reflect"] }
    private var onAccent: Color { Theme.isNight ? Theme.paper : Color.white }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                ForEach(titles.indices,id:\.self) { index in
                    VStack(alignment:.leading,spacing:6) {
                        Capsule().fill(index <= step ? Theme.olive : Theme.line).frame(height:4)
                        Text(titles[index]).font(.caption.weight(index == min(step,titles.count-1) ? .bold : .medium))
                            .foregroundStyle(index <= step ? Theme.ink : Theme.muted)
                    }.frame(maxWidth:.infinity)
                }
                Button { dismiss() } label: {
                    Image(systemName:"xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width:44,height:44)
                }.accessibilityLabel("Close").accessibilityIdentifier("planDay.close")
            }.padding(.leading,22).padding(.trailing,10).padding(.top,8)
                .opacity(step == 3 ? 0 : 1)
            Group {
                switch step {
                case 0: page { introStep }
                case 1: page { readStep }
                case 2: page { reflectStep }
                default: completeStep
                }
            }.transition(reduceMotion ? .opacity : .asymmetric(insertion:.move(edge:.trailing).combined(with:.opacity),removal:.opacity))
            if step < 3 { footer }
        }
        .background {
            ZStack(alignment:.top) {
                Theme.paper
                LinearGradient(colors:[TodayBackdrop.top,Theme.paper],startPoint:.top,endPoint:.bottom).frame(height:360)
            }.ignoresSafeArea()
        }
        .foregroundStyle(Theme.ink).tint(Theme.olive)
        .onAppear { reflection = personal.data.planProgress?[plan.id]?.reflections[String(day)] ?? "" }
    }
    private func page<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView { VStack(alignment:.leading,spacing:18) { content() }.padding(.horizontal,24).padding(.vertical,26)
            .frame(maxWidth:.infinity,alignment:.leading) }
            .scrollDismissesKeyboard(.interactively)
    }
    private func eyebrow(_ text: String) -> some View {
        Text(text).font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.6).foregroundStyle(Theme.olive)
    }
    private var footer: some View {
        VStack(spacing:8) {
            if preview && step == 1 {
                Button { personal.startPlan(plan); dismiss() } label: {
                    Text("Start this plan").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                        .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("planDay.start")
                Text("You’re previewing Day \(day+1). Nothing is saved until you start.").font(.caption).foregroundStyle(Theme.muted)
            } else {
                Button { advance() } label: {
                    HStack(spacing:8) {
                        if step == 2 { Image(systemName:"checkmark") }
                        Text(step == 0 ? "Begin reading" : step == 1 ? (preview ? "Next" : "Reflect") : "Mark Day \(day+1) complete")
                    }.font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                        .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("planDay.next")
            }
        }.padding(.horizontal,22).padding(.bottom,12)
    }
    @ViewBuilder private var introStep: some View {
        eyebrow("Day \(day+1) of \(plan.days.count) · \(plan.title)")
        Text(item.title).font(Theme.serif(34)).tracking(-0.6).fixedSize(horizontal:false,vertical:true)
            .accessibilityAddTraits(.isHeader).accessibilityIdentifier("planDay.title")
        Text(item.intro).font(Theme.serif(20)).lineSpacing(6).foregroundStyle(Theme.ink.opacity(0.9)).fixedSize(horizontal:false,vertical:true)
        VStack(alignment:.leading,spacing:10) {
            Text("Today you’ll read").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.2).foregroundStyle(Theme.muted)
            ForEach(item.readings,id:\.self) { reading in
                HStack(spacing:10) {
                    Image(systemName:"book").foregroundStyle(Theme.olive).frame(width:22)
                    Text(reading.label).font(.body.weight(.semibold))
                    Spacer()
                    Text("\(library.verses(reading).count) verses").font(.caption).foregroundStyle(Theme.muted)
                }
            }
            Divider().overlay(Theme.line)
            Label("About \(plan.minutes) minutes",systemImage:"clock").font(.caption).foregroundStyle(Theme.muted)
        }.padding(16).background(Theme.card,in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
    }
    @ViewBuilder private var readStep: some View {
        ForEach(item.readings,id:\.self) { reading in
            VStack(alignment:.leading,spacing:12) {
                HStack(alignment:.firstTextBaseline) {
                    Text(reading.label).font(.subheadline.weight(.bold)).foregroundStyle(Theme.olive)
                    Text("BSB").font(.caption2.weight(.semibold)).foregroundStyle(Theme.muted)
                    Spacer()
                    if let passage = library.passage(reading) {
                        Button { onOpenBible(passage) } label: {
                            HStack(spacing:4) { Text("Open in Bible"); Image(systemName:"arrow.up.right") }.font(.caption.weight(.semibold))
                                .frame(minHeight:44)
                        }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("planDay.openBible")
                    }
                }
                scripture(library.verses(reading)).font(Theme.serif(21)).lineSpacing(8)
                    .fixedSize(horizontal:false,vertical:true).textSelection(.enabled)
            }.padding(.bottom,12).accessibilityIdentifier("planDay.reading")
        }
    }
    private func scripture(_ verses: [Verse]) -> Text {
        verses.reduce(Text("")) { text,verse in
            text + Text(verse.number + " ").font(.system(size:12,weight:.semibold)).foregroundColor(Theme.olive).baselineOffset(6)
                + Text(verse.displayText + " ").foregroundColor(Theme.ink)
        }
    }
    @ViewBuilder private var reflectStep: some View {
        eyebrow("Reflect")
        Text(item.prompt).font(Theme.serif(26).italic()).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
        ZStack(alignment:.topLeading) {
            if reflection.isEmpty {
                Text("Write a sentence or two…").font(Theme.serif(18)).foregroundStyle(Theme.muted.opacity(0.8))
                    .padding(16).allowsHitTesting(false)
            }
            TextEditor(text:$reflection).font(Theme.serif(18)).scrollContentBackground(.hidden)
                .padding(.horizontal,11).padding(.vertical,8).frame(minHeight:160)
                .focused($writing).accessibilityLabel("Your reflection").accessibilityIdentifier("planDay.reflection")
        }.background(Theme.card,in:RoundedRectangle(cornerRadius:16))
            .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
        Text("Saved with this plan and in your Journal. Leave it blank if you’d rather just think it over.").font(.caption).foregroundStyle(Theme.muted)
    }
    private var completeStep: some View {
        let status = personal.status(plan)
        let finishedPlan = status.finished
        return ScrollView {
            VStack(spacing:20) {
                ZStack {
                    Circle().fill(Theme.sage.opacity(0.35)).frame(width:150,height:150).scaleEffect(celebrate ? 1 : 0.4).opacity(celebrate ? 1 : 0)
                    Circle().fill(Theme.olive).frame(width:96,height:96).scaleEffect(celebrate ? 1 : 0.6)
                    Image(systemName:finishedPlan ? "checkmark.seal.fill" : "checkmark").font(.system(size:40,weight:.semibold)).foregroundStyle(onAccent)
                        .scaleEffect(celebrate ? 1 : 0.3)
                }.padding(.top,50).accessibilityHidden(true)
                Text(finishedPlan ? "You finished\n\(plan.title)" : "Day \(day+1) complete").font(Theme.serif(32)).tracking(-0.5)
                    .multilineTextAlignment(.center).accessibilityIdentifier("planDay.doneTitle")
                Text(finishedPlan ? "\(plan.days.count) days in God’s Word. Well done." : encouragement)
                    .font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                dots(status).padding(.vertical,6)
                if !reflection.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
                    Label("Your reflection is saved in your Journal",systemImage:"note.text").font(.caption).foregroundStyle(Theme.olive)
                }
                if !finishedPlan, let next = status.next {
                    VStack(alignment:.leading,spacing:6) {
                        Text("UP NEXT · DAY \(next+1)").font(.caption2.weight(.bold)).tracking(1.3).foregroundStyle(Theme.olive)
                        Text(plan.days[next].title).font(Theme.serif(21))
                        Text(plan.days[next].reference).font(.caption).foregroundStyle(Theme.muted)
                    }.padding(16).frame(maxWidth:.infinity,alignment:.leading)
                        .background(Theme.card,in:RoundedRectangle(cornerRadius:16))
                        .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:1) }
                }
                Button { dismiss() } label: {
                    Text("Done").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                        .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).padding(.top,6).accessibilityIdentifier("planDay.done")
            }.padding(.horizontal,24).padding(.bottom,30)
        }
        .onAppear {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(reduceMotion ? nil : .spring(response:0.55,dampingFraction:0.62)) { celebrate = true }
        }
    }
    private var encouragement: String {
        ["One step closer. Carry today’s words with you.","Well done. Let what you read keep speaking today.","Faithful in small things. See you tomorrow.","That’s time well spent with God."][day % 4]
    }
    /// A small row of the plan's days, with today's just filled in.
    private func dots(_ status: PlanStatus) -> some View {
        let done = Set(status.progress?.done ?? [])
        let count = plan.days.count
        let range: Range<Int> = count <= 14 ? 0..<count : max(0,min(day-6,count-14))..<min(count,max(day-6,0)+14)
        return HStack(spacing:6) {
            ForEach(Array(range),id:\.self) { index in
                Circle().fill(done.contains(index) ? Theme.olive : Theme.line)
                    .frame(width:index == day ? 12 : 8,height:index == day ? 12 : 8)
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("\(status.doneCount) of \(count) days read")
    }
    private func advance() {
        writing = false
        let last = preview ? 1 : 2
        if step == last {
            if !preview && !completed {
                completed = true
                personal.complete(plan,day:day,reflection:reflection,library:library)
            }
            withAnimation(reduceMotion ? nil : .easeInOut(duration:0.3)) { step = 3 }
        } else {
            withAnimation(reduceMotion ? nil : .easeInOut(duration:0.3)) { step += 1 }
        }
    }
}
