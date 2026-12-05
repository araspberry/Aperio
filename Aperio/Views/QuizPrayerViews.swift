import SwiftUI
import UIKit

// MARK: Today's quiz

/// Today's quiz, one question at a time, with the verse that answers each one.
struct QuizView: View {
    let daily: DailyReading; let library: ContentLibrary
    @Environment(\.dismiss) var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var index = 0
    @State private var answers = [Int:Int]()
    @State private var summary = false
    private var questions: [QuizQuestion] { daily.questions }
    private var score: Int { answers.filter { questions[$0.key].answer == $0.value }.count }
    private var onAccent: Color { Theme.isNight ? Theme.paper : Color.white }

    var body: some View {
        VStack(spacing:0) {
            header
            Group {
                if summary { summaryPage } else { questionPage(index).id(index) }
            }.transition(reduceMotion ? .opacity : .asymmetric(insertion:.move(edge:.trailing).combined(with:.opacity),removal:.opacity))
            footer
        }
        .background {
            ZStack(alignment:.top) { Theme.paper; LinearGradient(colors:[TodayBackdrop.top,Theme.paper],startPoint:.top,endPoint:.bottom).frame(height:300) }.ignoresSafeArea()
        }
        .foregroundStyle(Theme.ink).tint(Theme.olive)
    }

    private var header: some View {
        HStack(spacing:12) {
            HStack(spacing:6) {
                ForEach(questions.indices,id:\.self) { i in
                    Capsule().fill(segment(i)).frame(height:5)
                }
            }.accessibilityElement(children:.ignore).accessibilityLabel("Question \(min(index+1,questions.count)) of \(questions.count)")
            if score > 0 {
                Label("\(score)",systemImage:"star.fill").font(.caption.weight(.bold)).foregroundStyle(Theme.olive)
                    .padding(.horizontal,9).padding(.vertical,4).background(Theme.sage.opacity(0.35),in:Capsule())
                    .accessibilityLabel("\(score) right").accessibilityIdentifier("quiz.score")
            }
            Button { dismiss() } label: {
                Image(systemName:"xmark").font(.body.weight(.semibold)).foregroundStyle(Theme.ink).frame(width:44,height:44)
            }.accessibilityLabel("Close").accessibilityIdentifier("quiz.close")
        }.padding(.leading,22).padding(.trailing,10).padding(.top,8)
    }
    private func segment(_ i: Int) -> Color {
        guard let answer = answers[i] else { return i == index && !summary ? Theme.olive.opacity(0.35) : Theme.line }
        return answer == questions[i].answer ? Theme.olive : Color(hex:0xC9A86A)
    }

    private func questionPage(_ i: Int) -> some View {
        let question = questions[i]
        let answered = answers[i]
        return ScrollView {
            VStack(alignment:.leading,spacing:18) {
                Text("Question \(i+1) of \(questions.count) · \(daily.book) \(daily.chapter)").font(.caption.weight(.bold))
                    .textCase(.uppercase).tracking(1.4).foregroundStyle(Theme.olive).accessibilityIdentifier("quiz.progress")
                Text(question.prompt).font(Theme.serif(28)).tracking(-0.4).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing:10) {
                    ForEach(question.options.indices,id:\.self) { option in optionCard(i,option) }
                }
                if let answered { feedback(question,right:answered == question.answer) }
            }.padding(.horizontal,22).padding(.vertical,22)
        }
    }
    private func optionCard(_ i: Int, _ option: Int) -> some View {
        let question = questions[i]
        let answered = answers[i] != nil
        let correct = answered && option == question.answer
        let wrongPick = answers[i] == option && option != question.answer
        return Button {
            guard answers[i] == nil else { return }
            let right = option == question.answer
            UINotificationFeedbackGenerator().notificationOccurred(right ? .success : .warning)
            withAnimation(reduceMotion ? nil : .spring(response:0.4,dampingFraction:0.8)) { answers[i] = option }
            if answers.count == questions.count { save() }
        } label: {
            HStack(spacing:14) {
                ZStack {
                    Circle().fill(correct ? Theme.olive : wrongPick ? Color(hex:0xC9A86A) : Theme.sage.opacity(0.35))
                    if correct { Image(systemName:"checkmark").font(.caption.weight(.bold)).foregroundStyle(onAccent) }
                    else if wrongPick { Image(systemName:"arrow.uturn.left").font(.caption.weight(.bold)).foregroundStyle(.white) }
                    else { Text(String(UnicodeScalar(65+option)!)).font(.subheadline.weight(.bold)).foregroundStyle(Theme.olive) }
                }.frame(width:34,height:34).accessibilityHidden(true)
                Text(question.options[option]).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                    .frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,16).padding(.vertical,14).frame(maxWidth:.infinity,minHeight:64,alignment:.leading)
                .background(correct ? Theme.sage.opacity(Theme.isNight ? 0.2 : 0.4) : Theme.card,in:RoundedRectangle(cornerRadius:18))
                .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(correct ? Theme.olive : wrongPick ? Color(hex:0xC9A86A) : Theme.line,lineWidth:correct || wrongPick ? 2 : 1) }
                .opacity(answered && !correct && !wrongPick ? 0.55 : 1)
                .scaleEffect(correct && !reduceMotion ? 1.0 : 1)
        }.buttonStyle(.plain)
            .accessibilityIdentifier("quiz.\(i).option.\(option)")
            .accessibilityValue(correct ? "Correct answer" : wrongPick ? "Your answer" : "")
    }
    private func feedback(_ question: QuizQuestion, right: Bool) -> some View {
        let passage = Passage(book:daily.bookIndex,chapter:daily.chapter,verse:question.verseStart ?? daily.verse)
        let start = question.verseStart ?? daily.verse
        let end = question.verseEnd ?? start
        let verses = library.verses(passage).filter { $0.v >= start && $0.v <= end }
        let reference = "\(daily.book) \(daily.chapter):\(start)" + (end > start ? "–\(end)" : "")
        return VStack(alignment:.leading,spacing:12) {
            Label(right ? "That’s right." : "Not quite. Here’s the detail.",systemImage:right ? "checkmark.circle.fill" : "lightbulb.fill")
                .font(.headline).foregroundStyle(right ? Theme.olive : Color(hex:0xA8834A)).accessibilityIdentifier("quiz.feedback")
            Text(question.explanation).font(.subheadline).lineSpacing(4).foregroundStyle(Theme.ink.opacity(0.9)).fixedSize(horizontal:false,vertical:true)
            if !verses.isEmpty {
                HStack(alignment:.top,spacing:12) {
                    Rectangle().fill(Theme.olive.opacity(0.5)).frame(width:3)
                    VStack(alignment:.leading,spacing:6) {
                        Text(verses.map(\.t).joined(separator:" ")).font(Theme.serif(18)).italic().lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                        HStack {
                            Text(reference + " · BSB").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                            Spacer()
                            Button { navigation.read(passage); navigation.selectedVerse = start; dismiss() } label: {
                                HStack(spacing:4) { Text("Read it"); Image(systemName:"arrow.right") }.font(.caption.weight(.semibold)).frame(minHeight:36)
                            }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("quiz.readIt")
                        }
                    }
                }.fixedSize(horizontal:false,vertical:true)
            }
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(Theme.card,in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
            .transition(.opacity.combined(with:.move(edge:.bottom)))
    }

    private var summaryPage: some View {
        let streak = quizStreak
        return ScrollView {
            VStack(spacing:18) {
                ZStack {
                    Circle().stroke(Theme.line,lineWidth:10)
                    Circle().trim(from:0,to:Double(score)/Double(max(1,questions.count)))
                        .stroke(Theme.olive,style:StrokeStyle(lineWidth:10,lineCap:.round)).rotationEffect(.degrees(-90))
                    VStack(spacing:0) {
                        Text("\(score)/\(questions.count)").font(Theme.serif(38))
                        Text("right").font(.caption).foregroundStyle(Theme.muted)
                    }
                }.frame(width:140,height:140).padding(.top,30)
                    .accessibilityElement(children:.ignore).accessibilityLabel("\(score) of \(questions.count) right")
                Text(score == questions.count ? "You know this passage well." : "Every answer taught you something.")
                    .font(Theme.serif(26)).multilineTextAlignment(.center).accessibilityIdentifier("quiz.summary")
                if streak > 1 {
                    Label("\(streak) days in a row",systemImage:"flame.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Color(hex:0xB7793F))
                        .padding(.horizontal,14).padding(.vertical,8).background(Color(hex:0xB7793F).opacity(0.12),in:Capsule())
                }
                VStack(alignment:.leading,spacing:12) {
                    ForEach(questions.indices,id:\.self) { i in
                        let right = answers[i] == questions[i].answer
                        HStack(alignment:.top,spacing:12) {
                            Image(systemName:right ? "checkmark.circle.fill" : "lightbulb.fill").foregroundStyle(right ? Theme.olive : Color(hex:0xC9A86A))
                            VStack(alignment:.leading,spacing:3) {
                                Text(questions[i].prompt).font(.subheadline.weight(.semibold)).fixedSize(horizontal:false,vertical:true)
                                Text(questions[i].options[questions[i].answer]).font(.caption).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Theme.card,in:RoundedRectangle(cornerRadius:18))
                    .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
            }.padding(.horizontal,22).padding(.bottom,20)
        }
    }

    private var footer: some View {
        VStack {
            if summary {
                HStack(spacing:10) {
                    Button { navigation.read(daily.passage); dismiss() } label: {
                        Text("Read \(daily.book) \(daily.chapter)").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                            .foregroundStyle(Theme.olive).overlay { Capsule().strokeBorder(Theme.olive.opacity(0.5),lineWidth:1) }
                    }.buttonStyle(.plain)
                    Button { dismiss() } label: {
                        Text("Done").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                            .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("quiz.done")
                }
            } else if answers[index] != nil {
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration:0.3)) {
                        if index+1 < questions.count { index += 1 } else { summary = true }
                    }
                } label: {
                    Text(index+1 < questions.count ? "Next question" : "See how you did").font(.body.weight(.semibold))
                        .frame(maxWidth:.infinity,minHeight:52).foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("quiz.next")
            } else {
                Text("Take your time. Tap the answer you think fits.").font(.caption).foregroundStyle(Theme.muted).frame(minHeight:52)
            }
        }.padding(.horizontal,22).padding(.bottom,12)
    }
    private func save() {
        let today = RhythmWeek.key(Date())
        let result = score
        personal.update { data in
            data.quizScores[daily.id] = result
            var days = data.quizDays ?? []
            if !days.contains(today) { days.append(today) }
            data.quizDays = Array(days.suffix(120))
        }
    }
    /// Consecutive days, ending today, with a finished quiz.
    private var quizStreak: Int {
        let days = Set(personal.data.quizDays ?? [])
        var count = 0; var date = Date()
        while days.contains(RhythmWeek.key(date)) {
            count += 1
            guard let previous = Calendar.current.date(byAdding:.day,value:-1,to:date) else { break }
            date = previous
        }
        return count
    }
}

// MARK: Prayer

enum PrayerFocus: String, CaseIterable, Identifiable {
    case myself = "Myself", family = "Family", friends = "Friends", church = "Church", work = "Work", health = "Health", world = "World"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .myself: "person"; case .family: "house"; case .friends: "person.2"; case .church: "building.columns"
        case .work: "briefcase"; case .health: "heart"; case .world: "globe.americas"
        }
    }
}

struct PrayerView: View {
    @EnvironmentObject var personal: PersonalStore
    @State private var editor: Prayer?
    @State private var answering: Prayer?
    @State private var showAnswered = false
    @State private var session = false
    private var praying: [Prayer] { personal.data.prayers.filter { !$0.answered }.sorted { ($0.created ?? $0.updated) > ($1.created ?? $1.updated) } }
    private var answered: [Prayer] { personal.data.prayers.filter(\.answered).sorted { ($0.answeredDate ?? $0.updated) > ($1.answeredDate ?? $1.updated) } }
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                VStack(alignment:.leading,spacing:8) {
                    Eyebrow(text:"Prayer")
                    Text("Bring what’s on\nyour heart.").font(Theme.serif(34)).tracking(-0.8).fixedSize(horizontal:false,vertical:true)
                }
                prayNowCard
                HStack {
                    Picker("Show",selection:$showAnswered) {
                        Text("Praying · \(praying.count)").tag(false)
                        Text("Answered · \(answered.count)").tag(true)
                    }.pickerStyle(.segmented).accessibilityIdentifier("prayer.filter")
                }
                if showAnswered { answeredList } else { prayingList }
            }.padding(.horizontal,22).padding(.top,14).padding(.bottom,AperioTabBar.clearance+24)
        }
        .sheet(item:$editor) { prayer in PrayerEditor(prayer:prayer) }
        .sheet(item:$answering) { prayer in AnsweredSheet(prayer:prayer) }
        .fullScreenCover(isPresented:$session) { PrayerSessionView().environmentObject(personal) }
    }
    private var prayNowCard: some View {
        let onDark = Color(hex:0xFAF9F6)
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Image(systemName:"wind").font(.title3)
                Spacer()
                Text("1–5 min").font(.caption.weight(.semibold)).padding(.horizontal,10).padding(.vertical,4).background(.white.opacity(0.16),in:Capsule())
            }.foregroundStyle(onDark.opacity(0.9))
            Text("Pray now").font(Theme.serif(28)).foregroundStyle(onDark)
            Text("Breathe, slow down, and let a simple guide walk you through praise, honesty, thanks and asking.")
                .font(.subheadline).lineSpacing(3).foregroundStyle(onDark.opacity(0.85)).fixedSize(horizontal:false,vertical:true)
            HStack(spacing:10) {
                Button { session = true } label: {
                    Label("Begin",systemImage:"play.fill").font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:46)
                        .foregroundStyle(Color(hex:0x303536)).background(Color(hex:0xCDD6B8),in:Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("prayer.begin")
                Button { editor = Prayer(title:"",body:"",created:Date()) } label: {
                    Label("Write a prayer",systemImage:"square.and.pencil").font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity,minHeight:46)
                        .foregroundStyle(onDark).overlay { Capsule().strokeBorder(onDark.opacity(0.4),lineWidth:1) }
                }.buttonStyle(.plain).accessibilityIdentifier("prayer.new")
            }.padding(.top,4)
        }.padding(20)
            .background(LinearGradient(colors:[Color(hex:0x536143),Color(hex:0x303536)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:22))
    }
    @ViewBuilder private var prayingList: some View {
        if praying.isEmpty {
            EmptyState(title:"Begin where you are",detail:"Write a prayer for yourself or someone you love. Your prayers are saved privately on this device.",icon:"leaf")
        }
        ForEach(praying) { prayer in prayerCard(prayer) }
    }
    private func prayerCard(_ prayer: Prayer) -> some View {
        let prayedToday = prayer.lastPrayed.map { Calendar.current.isDateInToday($0) } ?? false
        let focus = prayer.focus.flatMap(PrayerFocus.init(rawValue:))
        return VStack(alignment:.leading,spacing:10) {
            Button { editor = prayer } label: {
                VStack(alignment:.leading,spacing:8) {
                    if let focus {
                        Label(focus.rawValue,systemImage:focus.icon).font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
                    }
                    Text(prayer.title).font(Theme.serif(22)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    if !prayer.body.isEmpty {
                        Text(prayer.body).font(.subheadline).lineSpacing(3).foregroundStyle(Theme.muted).lineLimit(3).multilineTextAlignment(.leading)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("prayer.card")
            Divider().overlay(Theme.line)
            HStack(spacing:8) {
                Text(since(prayer)).font(.caption).foregroundStyle(Theme.muted).lineLimit(1)
                Spacer()
                Button { markPrayed(prayer) } label: {
                    Label(prayedToday ? "Prayed today" : "I prayed",systemImage:prayedToday ? "checkmark" : "hands.sparkles")
                        .font(.caption.weight(.semibold)).padding(.horizontal,12).frame(minHeight:34)
                        .foregroundStyle(prayedToday ? Theme.olive : Theme.ink)
                        .background(prayedToday ? Theme.sage.opacity(0.35) : Theme.paper,in:Capsule())
                        .overlay { Capsule().strokeBorder(prayedToday ? Color.clear : Theme.line,lineWidth:1) }
                }.buttonStyle(.plain).disabled(prayedToday).accessibilityIdentifier("prayer.prayed")
                Button { answering = prayer } label: {
                    Label("Answered",systemImage:"checkmark.seal").font(.caption.weight(.semibold)).padding(.horizontal,12).frame(minHeight:34)
                        .foregroundStyle(Theme.olive).overlay { Capsule().strokeBorder(Theme.olive.opacity(0.4),lineWidth:1) }
                }.buttonStyle(.plain).accessibilityIdentifier("prayer.answered")
            }
        }.padding(18).background(Theme.card,in:RoundedRectangle(cornerRadius:18))
            .overlay { RoundedRectangle(cornerRadius:18).strokeBorder(Theme.line,lineWidth:1) }
    }
    private func since(_ prayer: Prayer) -> String {
        let date = (prayer.created ?? prayer.updated).formatted(.dateTime.month(.abbreviated).day())
        let count = prayer.prayedCount ?? 0
        return "Since \(date)" + (count > 0 ? " · prayed \(count)×" : "")
    }
    private func markPrayed(_ prayer: Prayer) {
        UIImpactFeedbackGenerator(style:.soft).impactOccurred()
        personal.update { data in
            guard let i = data.prayers.firstIndex(where: { $0.id == prayer.id }) else { return }
            data.prayers[i].prayedCount = (data.prayers[i].prayedCount ?? 0) + 1
            data.prayers[i].lastPrayed = Date()
        }
    }
    @ViewBuilder private var answeredList: some View {
        if answered.isEmpty {
            EmptyState(title:"Remember the answers",detail:"When God answers, tap Answered on a prayer and write a few words about it. They’ll gather here to encourage you.",icon:"checkmark.seal")
        } else {
            VStack(alignment:.leading,spacing:6) {
                Text("\(answered.count) answered \(answered.count == 1 ? "prayer" : "prayers")").font(Theme.serif(26))
                Text("“I will remember the deeds of the LORD.” Psalm 77:11").font(.subheadline).italic().foregroundStyle(Theme.muted)
            }.padding(.bottom,4).accessibilityIdentifier("prayer.answeredHeader")
            ForEach(answered) { prayer in
                Button { editor = prayer } label: {
                    VStack(alignment:.leading,spacing:10) {
                        HStack(alignment:.top) {
                            Text(prayer.title).font(Theme.serif(21)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName:"checkmark.seal.fill").font(.title3).foregroundStyle(Theme.olive)
                        }
                        if let testimony = prayer.testimony, !testimony.isEmpty {
                            Text(testimony).font(Theme.serif(17)).italic().lineSpacing(3).foregroundStyle(Theme.ink.opacity(0.85))
                                .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                        }
                        Text("Answered " + (prayer.answeredDate ?? prayer.updated).formatted(.dateTime.month(.wide).day().year())
                             + " · prayed since " + (prayer.created ?? prayer.updated).formatted(.dateTime.month(.abbreviated).day()))
                            .font(.caption).foregroundStyle(Theme.olive)
                    }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
                        .background(Theme.sage.opacity(Theme.isNight ? 0.12 : 0.28),in:RoundedRectangle(cornerRadius:18))
                }.buttonStyle(.plain)
            }
        }
    }
}

struct PrayerEditor: View {
    @State var prayer: Prayer
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) var dismiss
    @State private var delete = false
    @State private var answering = false
    private var exists: Bool { personal.data.prayers.contains { $0.id == prayer.id } }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:10) {
                        Text("Who is this for?").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.2).foregroundStyle(Theme.muted)
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack(spacing:8) {
                                ForEach(PrayerFocus.allCases) { focus in
                                    let on = prayer.focus == focus.rawValue
                                    Button { prayer.focus = on ? nil : focus.rawValue } label: {
                                        Label(focus.rawValue,systemImage:focus.icon).font(.subheadline.weight(.semibold))
                                            .padding(.horizontal,12).frame(minHeight:38)
                                            .foregroundStyle(on ? (Theme.isNight ? Theme.paper : Color.white) : Theme.ink)
                                            .background(on ? AnyShapeStyle(Theme.olive) : AnyShapeStyle(Theme.card),in:Capsule())
                                            .overlay { Capsule().strokeBorder(on ? Color.clear : Theme.line,lineWidth:1) }
                                    }.buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
                                }
                            }
                        }
                    }
                    TextField("A name for this prayer",text:$prayer.title,axis:.vertical).font(Theme.serif(24))
                        .accessibilityIdentifier("prayer.title")
                    Divider().overlay(Theme.line)
                    ZStack(alignment:.topLeading) {
                        if prayer.body.isEmpty {
                            Text("Your words to God. A few honest sentences are enough.").font(Theme.serif(18)).foregroundStyle(Theme.muted.opacity(0.8))
                                .padding(.top,8).padding(.leading,5).allowsHitTesting(false)
                        }
                        TextEditor(text:$prayer.body).font(Theme.serif(18)).scrollContentBackground(.hidden).frame(minHeight:220)
                            .accessibilityIdentifier("prayer.body")
                    }
                    if prayer.answered {
                        VStack(alignment:.leading,spacing:8) {
                            Label("Answered",systemImage:"checkmark.seal.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive)
                            TextField("How did God answer?",text:Binding(get:{ prayer.testimony ?? "" },set:{ prayer.testimony = $0 }),axis:.vertical)
                                .font(Theme.serif(17)).lineLimit(2...6)
                            Button("Mark as still praying") { prayer.answered = false; prayer.answeredDate = nil }.font(.caption.weight(.semibold))
                        }.padding(16).background(Theme.sage.opacity(0.25),in:RoundedRectangle(cornerRadius:16))
                    } else if exists {
                        Button { answering = true } label: {
                            Label("Mark as answered",systemImage:"checkmark.seal").font(.subheadline.weight(.semibold))
                                .frame(maxWidth:.infinity,minHeight:46).overlay { Capsule().strokeBorder(Theme.olive.opacity(0.5),lineWidth:1) }
                        }.buttonStyle(.plain).foregroundStyle(Theme.olive)
                    }
                    if exists {
                        Button("Delete prayer",role:.destructive) { delete = true }.font(.subheadline).frame(maxWidth:.infinity).padding(.top,10)
                    }
                }.padding(22)
            }.background(Theme.paper.ignoresSafeArea())
                .navigationTitle(exists ? "Your prayer" : "New prayer").navigationBarTitleDisplayMode(.inline).toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("Save") { save() }.fontWeight(.semibold)
                            .disabled(prayer.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    }
                }
                .confirmationDialog("Delete this prayer?",isPresented:$delete,titleVisibility:.visible) {
                    Button("Delete prayer",role:.destructive) { personal.update { $0.prayers.removeAll { $0.id == prayer.id } }; dismiss() }
                }
                .sheet(isPresented:$answering) { AnsweredSheet(prayer:prayer,onSaved:{ dismiss() }) }
        }.tint(Theme.olive)
    }
    private func save() {
        prayer.updated = Date()
        if prayer.created == nil { prayer.created = Date() }
        personal.update { data in
            if let i = data.prayers.firstIndex(where: { $0.id == prayer.id }) { data.prayers[i] = prayer }
            else { data.prayers.insert(prayer,at:0) }
        }
        if personal.error == nil { dismiss() }
    }
}

/// Marks a prayer answered, with a date and a few words to remember it by.
struct AnsweredSheet: View {
    let prayer: Prayer
    var onSaved: () -> Void = {}
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) var dismiss
    @State private var date = Date()
    @State private var testimony = ""
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:18) {
                Image(systemName:"checkmark.seal.fill").font(.system(size:40)).foregroundStyle(Theme.olive)
                Text(prayer.title).font(Theme.serif(26))
                Text("How did God answer? A sentence or two will encourage you later.").font(.subheadline).foregroundStyle(Theme.muted)
                TextField("He answered by…",text:$testimony,axis:.vertical).font(Theme.serif(18)).lineLimit(3...8)
                    .padding(14).background(Theme.card,in:RoundedRectangle(cornerRadius:14))
                    .overlay { RoundedRectangle(cornerRadius:14).strokeBorder(Theme.line,lineWidth:1) }
                    .accessibilityIdentifier("prayer.testimony")
                DatePicker("Answered on",selection:$date,in:...Date(),displayedComponents:.date)
                Spacer()
            }.padding(22).background(Theme.paper.ignoresSafeArea())
                .navigationTitle("Answered prayer").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("Save") {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                            personal.update { data in
                                guard let i = data.prayers.firstIndex(where: { $0.id == prayer.id }) else { return }
                                data.prayers[i].answered = true
                                data.prayers[i].answeredDate = date
                                let words = testimony.trimmingCharacters(in:.whitespacesAndNewlines)
                                data.prayers[i].testimony = words.isEmpty ? nil : words
                                data.prayers[i].updated = Date()
                            }
                            dismiss(); onSaved()
                        }.fontWeight(.semibold).accessibilityIdentifier("prayer.saveAnswered")
                    }
                }
        }.tint(Theme.olive).presentationDetents([.medium,.large])
    }
}

/// A guided few minutes of prayer: breathing, then Adore, Confess, Thank, Ask.
struct PrayerSessionView: View {
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var minutes = 3
    @State private var guided = true
    @State private var started: Date?
    @State private var part = 0
    @State private var finished = false
    @State private var prayedFor = Set<String>()
    private let parts: [(String,String,String,String)] = [
        ("Adore","Begin with who God is.","Tell God one thing you love about Him.","Psalm 145:3 · Great is the LORD and greatly to be praised."),
        ("Confess","Be honest. There is no condemnation here.","Name anything that’s come between you and God, and receive His forgiveness.","1 John 1:9 · If we confess our sins, He is faithful and just to forgive us."),
        ("Thank","Look back over the last day.","Thank God for three specific gifts, however small.","Psalm 107:1 · Give thanks to the LORD, for He is good."),
        ("Ask","Bring your requests, and others’.","Pray for the people and needs on your list.","Philippians 4:6 · In everything, by prayer and petition, with thanksgiving…"),
    ]
    private var onAccent: Color { Theme.isNight ? Theme.paper : Color.white }
    var body: some View {
        ZStack {
            LinearGradient(colors:[TodayBackdrop.top,Theme.paper],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            if finished { done }
            else if let started { running(since:started) }
            else { setup }
        }.foregroundStyle(Theme.ink).tint(Theme.olive)
            .overlay(alignment:.topTrailing) {
                Button { dismiss() } label: { Image(systemName:"xmark").font(.body.weight(.semibold)).frame(width:44,height:44) }
                    .foregroundStyle(Theme.ink).padding(.trailing,10).padding(.top,4)
                    .accessibilityLabel("Close").accessibilityIdentifier("session.close")
            }
            .onAppear { UIApplication.shared.isIdleTimerDisabled = true; HomeStatusBar.set(dark:!Theme.isNight) }
            .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; HomeStatusBar.set(dark:false) }
    }
    private var setup: some View {
        VStack(alignment:.leading,spacing:22) {
            Spacer()
            Eyebrow(text:"Pray now")
            Text("Be still, and know\nthat I am God.").font(Theme.serif(34)).tracking(-0.6).fixedSize(horizontal:false,vertical:true)
            Text("Psalm 46:10").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive)
            VStack(alignment:.leading,spacing:10) {
                Text("How long?").font(.caption.weight(.bold)).textCase(.uppercase).tracking(1.2).foregroundStyle(Theme.muted)
                HStack(spacing:10) {
                    ForEach([1,3,5],id:\.self) { value in
                        Button { minutes = value } label: {
                            Text("\(value) min").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:48)
                                .foregroundStyle(minutes == value ? onAccent : Theme.ink)
                                .background(minutes == value ? AnyShapeStyle(Theme.olive) : AnyShapeStyle(Theme.card),in:RoundedRectangle(cornerRadius:14))
                                .overlay { RoundedRectangle(cornerRadius:14).strokeBorder(minutes == value ? Color.clear : Theme.line,lineWidth:1) }
                        }.buttonStyle(.plain).accessibilityAddTraits(minutes == value ? .isSelected : []).accessibilityIdentifier("session.minutes.\(value)")
                    }
                }
            }
            Toggle(isOn:$guided) {
                VStack(alignment:.leading,spacing:2) {
                    Text("Guide me").font(.body.weight(.semibold))
                    Text("Adore, Confess, Thank, Ask").font(.caption).foregroundStyle(Theme.muted)
                }
            }.padding(14).background(Theme.card,in:RoundedRectangle(cornerRadius:14))
            Spacer()
            Button { started = Date() } label: {
                Text("Begin").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:54)
                    .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
            }.buttonStyle(.plain).accessibilityIdentifier("session.start")
        }.padding(24)
    }
    private func running(since start: Date) -> some View {
        TimelineView(.animation(minimumInterval:reduceMotion ? 1 : 1.0/30)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(start)
            let total = Double(minutes*60)
            let remaining = max(0,total-elapsed)
            // Breathe in for four seconds, out for six.
            let phase = elapsed.truncatingRemainder(dividingBy:10)
            let inhale = phase < 4
            let scale = reduceMotion ? 1 : (inhale ? 0.7 + 0.3*(phase/4) : 1 - 0.3*((phase-4)/6))
            VStack(spacing:18) {
                Text(String(format:"%d:%02d",Int(remaining)/60,Int(remaining)%60)).font(.system(.title3,design:.rounded).monospacedDigit().weight(.semibold))
                    .foregroundStyle(Theme.muted).padding(.top,54).accessibilityLabel("\(Int(remaining)/60) minutes \(Int(remaining)%60) seconds left")
                ZStack {
                    Circle().fill(Theme.sage.opacity(0.35)).frame(width:220,height:220).scaleEffect(scale)
                    Circle().fill(Theme.olive.opacity(0.85)).frame(width:120,height:120).scaleEffect(scale)
                    Text(inhale ? "Breathe in" : "Breathe out").font(.subheadline.weight(.semibold)).foregroundStyle(onAccent)
                }.frame(height:240).accessibilityElement(children:.ignore).accessibilityLabel(inhale ? "Breathe in" : "Breathe out")
                if guided { guide } else {
                    Text("Talk to God as you would to a friend.").font(Theme.serif(22)).multilineTextAlignment(.center).padding(.horizontal,30)
                }
                Spacer()
                Button { finish() } label: {
                    Text(guided && part < parts.count-1 ? "Skip to the end" : "Amen").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:50)
                        .foregroundStyle(Theme.olive).overlay { Capsule().strokeBorder(Theme.olive.opacity(0.45),lineWidth:1) }
                }.buttonStyle(.plain).padding(.horizontal,24).padding(.bottom,12).accessibilityIdentifier("session.amen")
            }
            .onChange(of:remaining <= 0) { _,over in if over { finish() } }
        }
    }
    private var guide: some View {
        let item = parts[part]
        let requests = personal.data.prayers.filter { !$0.answered }.prefix(6)
        return VStack(alignment:.leading,spacing:12) {
            HStack(spacing:6) {
                ForEach(parts.indices,id:\.self) { i in
                    Text(parts[i].0).font(.caption.weight(i == part ? .bold : .medium))
                        .foregroundStyle(i == part ? Theme.olive : Theme.muted)
                    if i < parts.count-1 { Text("·").foregroundStyle(Theme.muted) }
                }
            }
            Text(item.1).font(Theme.serif(23)).fixedSize(horizontal:false,vertical:true).accessibilityIdentifier("session.part")
            Text(item.2).font(.subheadline).foregroundStyle(Theme.muted).fixedSize(horizontal:false,vertical:true)
            Text(item.3).font(.caption).italic().foregroundStyle(Theme.olive)
            if part == 3 && !requests.isEmpty {
                VStack(alignment:.leading,spacing:6) {
                    ForEach(Array(requests)) { prayer in
                        Button {
                            if prayedFor.contains(prayer.id) { prayedFor.remove(prayer.id) } else { prayedFor.insert(prayer.id) }
                        } label: {
                            HStack(spacing:10) {
                                Image(systemName:prayedFor.contains(prayer.id) ? "checkmark.circle.fill" : "circle").foregroundStyle(Theme.olive)
                                Text(prayer.title).font(.subheadline).foregroundStyle(Theme.ink).lineLimit(1)
                            }.frame(minHeight:34)
                        }.buttonStyle(.plain)
                    }
                }.padding(.top,4)
            }
            if part < parts.count-1 {
                Button { withAnimation(.easeInOut(duration:0.3)) { part += 1 } } label: {
                    HStack(spacing:6) { Text("Next: " + parts[part+1].0); Image(systemName:"arrow.right") }.font(.subheadline.weight(.semibold)).frame(minHeight:44)
                }.buttonStyle(.plain).foregroundStyle(Theme.olive).accessibilityIdentifier("session.nextPart")
            }
        }.padding(18).frame(maxWidth:.infinity,alignment:.leading)
            .background(Theme.card.opacity(0.9),in:RoundedRectangle(cornerRadius:18))
            .padding(.horizontal,22)
    }
    private var done: some View {
        VStack(spacing:18) {
            Spacer()
            Image(systemName:"sun.max").font(.system(size:44,weight:.light)).foregroundStyle(Theme.olive)
            Text("Amen.").font(Theme.serif(40)).accessibilityIdentifier("session.done")
            Text("“The LORD bless you and keep you.”\nNumbers 6:24").font(.subheadline).italic().foregroundStyle(Theme.muted).multilineTextAlignment(.center)
            if !prayedFor.isEmpty {
                Label("Marked \(prayedFor.count) \(prayedFor.count == 1 ? "prayer" : "prayers") as prayed today",systemImage:"hands.sparkles")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.olive)
            }
            Spacer()
            Button { dismiss() } label: {
                Text("Done").font(.body.weight(.semibold)).frame(maxWidth:.infinity,minHeight:52)
                    .foregroundStyle(onAccent).background(Theme.olive,in:Capsule())
            }.buttonStyle(.plain).padding(.horizontal,24).padding(.bottom,12)
        }
    }
    private func finish() {
        guard !finished else { return }
        let ids = prayedFor
        if !ids.isEmpty {
            personal.update { data in
                for i in data.prayers.indices where ids.contains(data.prayers[i].id) {
                    data.prayers[i].prayedCount = (data.prayers[i].prayedCount ?? 0) + 1
                    data.prayers[i].lastPrayed = Date()
                }
            }
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.easeInOut(duration:0.4)) { finished = true }
    }
}
