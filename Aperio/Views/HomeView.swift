import SwiftUI
import AVKit

struct HomeView: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var allThreads = false
    @State private var quiz = false
    private var daily: DailyReading { library.daily() }
    private var greeting: String {
        let hour = Calendar.current.component(.hour,from:Date())
        let salutation = hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening"
        return salutation + (personal.data.name.isEmpty ? "." : ", \(personal.data.name).")
    }
    /// Featured threads first, then the rest, for the horizontal row.
    private var journeys: [Journey] {
        let featured = ["wisdom","prayer","mercy"]
        let first = featured.compactMap { id in library.home.journeys.first { $0.id == id } }
        return first + library.home.journeys.filter { !featured.contains($0.id) }
    }
    private var activeJourney: Journey? { library.home.journeys.first { $0.id == personal.data.activeJourney } }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:26) {
                VStack(alignment:.leading,spacing:8) {
                    Text(Date(),format:.dateTime.weekday(.wide).month(.wide).day()).font(.caption).textCase(.uppercase).tracking(1.4).foregroundStyle(Theme.muted)
                    Text(greeting).font(Theme.serif(35)).tracking(-1)
                }.padding(.top,14)
                continueCard
                VStack(alignment:.leading,spacing:16) {
                    HStack { Eyebrow(text:"Scripture of the day"); Spacer(); Image(systemName:"sun.horizon").foregroundStyle(Theme.olive) }
                    Text(daily.theme).font(Theme.serif(27))
                    ReadingText(text:library.verses(daily.passage).first { $0.v == daily.verse }?.t ?? "",size:22)
                    Text(daily.reference + " · BSB").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                    Text(daily.reflection).font(.subheadline).lineSpacing(5).foregroundStyle(Theme.muted)
                    Button { personal.update { $0.activeJourney = nil }; navigation.read(daily.passage) } label:{ Label("Read in context",systemImage:"arrow.right").labelStyle(.titleAndIcon) }.buttonStyle(AperioButton())
                }.padding(22).frame(maxWidth:.infinity,alignment:.leading).background(Theme.card.opacity(0.75),in:RoundedRectangle(cornerRadius:22)).overlay { RoundedRectangle(cornerRadius:22).stroke(Theme.line,lineWidth:1) }
                VStack(alignment:.leading,spacing:14) {
                    HStack(alignment:.firstTextBaseline) {
                        Text("Follow a thread.").font(Theme.serif(27)).tracking(-0.7)
                        Spacer()
                        Button("All threads") { allThreads = true }.font(.subheadline.weight(.semibold)).frame(minHeight:44)
                            .accessibilityIdentifier("home.allThreads")
                    }
                    ScrollView(.horizontal,showsIndicators:false) {
                        LazyHStack(spacing:12) {
                            ForEach(journeys) { journey in
                                Button { start(journey) } label: { ThreadCover(journey:journey,library:library,compact:true) }.buttonStyle(.plain)
                            }
                        }.padding(.horizontal,23)
                    }.padding(.horizontal,-23).frame(height:250)
                }
                QuizInvitation(count:daily.questions.count,passage:"\(daily.book) \(daily.chapter)") { quiz = true }
                VStack(alignment:.leading,spacing:14) {
                    Eyebrow(text:"A quiet space")
                    Text("Bring what’s on your heart.").font(Theme.serif(28))
                    Text(daily.prayerPrompt).font(Theme.serif(20)).lineSpacing(5)
                    Button("Open your prayer journal") { navigation.tab = 2 }.font(.subheadline.weight(.semibold)).padding(.vertical,8)
                }.padding(.vertical,12)
            }.padding(.horizontal,23).padding(.bottom,AperioTabBar.height+30)
        }.sheet(isPresented:$quiz) { QuizView(daily:daily,library:library).environmentObject(navigation) }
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
    @ViewBuilder private var continueCard: some View {
        if let journey = activeJourney {
            let done = min(personal.data.journeyProgress[journey.id] ?? 0,journey.steps.count)
            Button { start(journey) } label: {
                continueLayout(eyebrow:"Continue your thread",title:journey.title,
                               detail:"Reading \(min(done+1,journey.steps.count)) of \(journey.steps.count)",
                               progress:Double(done)/Double(max(1,journey.steps.count)))
            }.buttonStyle(.plain).accessibilityIdentifier("home.continue")
        } else {
            let place = personal.data.passage
            let chapters = library.valid(place) ? library.books[place.book].chapters.count : 1
            Button { navigation.read(place) } label: {
                continueLayout(eyebrow:"Your place in the Word",title:library.name(place),
                               detail:"Continue reading",
                               progress:Double(max(0,place.chapter))/Double(max(1,chapters)))
            }.buttonStyle(.plain).accessibilityIdentifier("home.continue")
        }
    }
    private func continueLayout(eyebrow:String,title:String,detail:String,progress:Double) -> some View {
        VStack(alignment:.leading,spacing:12) {
            Eyebrow(text:eyebrow,light:true)
            HStack { Text(title).font(Theme.serif(27)).lineLimit(2); Spacer(); Image(systemName:"arrow.up.right").font(.title3) }
            HStack(spacing:12) {
                Text(detail).font(.subheadline).foregroundStyle(Theme.sage)
                Spacer()
                Text(progress,format:.percent.precision(.fractionLength(0))).font(.caption.weight(.semibold)).foregroundStyle(Theme.sage)
            }
            GeometryReader { bar in
                ZStack(alignment:.leading) {
                    Capsule().fill(Theme.onDark.opacity(0.18))
                    Capsule().fill(Theme.sage).frame(width:max(6,bar.size.width*min(1,progress)))
                }
            }.frame(height:5).accessibilityHidden(true)
        }.padding(22).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(Theme.onDark).background(Theme.graphite,in:RoundedRectangle(cornerRadius:20))
            .accessibilityElement(children:.combine)
            .accessibilityValue(Text(progress,format:.percent.precision(.fractionLength(0))) + Text(" complete"))
    }
    private func start(_ journey: Journey) {
        let index = min(personal.data.journeyProgress[journey.id] ?? 0,journey.steps.count-1)
        let step = journey.steps[index]
        personal.update { $0.activeJourney = journey.id }
        if let p = library.passage(book:step.book,chapter:step.chapter,verse:step.verse) { navigation.read(p) }
    }
}

/// A thread's motion cover: compact for the Home row, full width for All threads.
struct ThreadCover: View {
    let journey: Journey
    let library: ContentLibrary
    let compact: Bool
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        let height: CGFloat = compact ? 250 : 300
        ZStack(alignment:.bottomLeading) {
            MotionCover(url:library.root.appendingPathComponent(journey.video),poster:library.root.appendingPathComponent(journey.poster)).frame(width:compact ? 210 : nil,height:height).frame(maxWidth:compact ? 210 : .infinity).clipped()
            LinearGradient(colors:[.clear,Color(hex:0x303536).opacity(0.3),Color(hex:0x303536).opacity(0.98)],startPoint:.top,endPoint:.bottom)
            VStack(alignment:.leading,spacing:compact ? 6 : 10) {
                Eyebrow(text:journey.tag,light:true)
                Text(journey.title).font(Theme.serif(compact ? 22 : 29)).tracking(-0.5).lineLimit(compact ? 2 : nil)
                if !compact { Text(journey.description).font(.subheadline).lineSpacing(3) }
                HStack { Text((personal.data.journeyProgress[journey.id] ?? 0) > 0 ? "Keep following" : "Explore").font(.caption.weight(.bold)); Spacer(); Image(systemName:"arrow.right") }
                    .foregroundStyle(Color(hex:0xCDD6B8)).padding(.top,compact ? 2 : 6)
            }.padding(compact ? 16 : 23).foregroundStyle(.white)
        }.frame(width:compact ? 210 : nil,height:height).frame(maxWidth:compact ? 210 : .infinity).clipShape(RoundedRectangle(cornerRadius:20))
            .accessibilityElement(children:.combine).accessibilityAddTraits(.isButton)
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

private struct QuizInvitation: View {
    let count:Int
    let passage:String
    let start:() -> Void
    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            VStack(alignment:.leading,spacing:8) {
                Label("A LITTLE DISCOVERY",systemImage:"sparkles")
                    .font(.caption2.weight(.bold)).tracking(1.2).foregroundStyle(QuizColors.terracotta)
                Text("\(count) questions · No rush").font(.caption).foregroundStyle(QuizColors.ink.opacity(0.75))
            }
            Text("Look a little closer.").font(Theme.serif(30)).tracking(-0.7).foregroundStyle(QuizColors.ink)
            Text("A fresh detail. A new connection. A little more to carry into your day.")
                .font(.subheadline).lineSpacing(4).foregroundStyle(QuizColors.ink.opacity(0.78))
            HStack(spacing:6) {
                Image(systemName:"book.closed").foregroundStyle(QuizColors.teal)
                Text(passage).foregroundStyle(QuizColors.teal)
            }.font(.caption.weight(.semibold))
            Button(action:start) {
                HStack {
                    Text("Try today’s quiz")
                    Spacer(minLength:8)
                    Image(systemName:"arrow.right")
                }.font(.subheadline.weight(.semibold)).padding(17).frame(maxWidth:.infinity)
                    .foregroundStyle(.white).background(QuizColors.teal,in:RoundedRectangle(cornerRadius:14))
            }.buttonStyle(.plain).accessibilityIdentifier("home.quiz")
        }.padding(24).frame(maxWidth:.infinity,alignment:.leading)
            .background(LinearGradient(colors:[QuizColors.peach,QuizColors.cream,QuizColors.mint],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:24))
            .overlay { RoundedRectangle(cornerRadius:24).strokeBorder(QuizColors.terracotta.opacity(0.15),lineWidth:1) }
    }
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
