import Foundation

/// One passage inside a plan day: a whole chapter, or a range of verses.
struct PlanReading: Hashable, Sendable {
    let book: String; let chapter: Int; var start: Int? = nil; var end: Int? = nil
    var label: String { start.map { s in "\(book) \(chapter):\(s)" + (end.map { "–\($0)" } ?? "") } ?? "\(book) \(chapter)" }
}

/// A day in a plan: what to read, a few words to set the scene, and one question to carry.
struct PlanDay: Sendable {
    let title: String; let readings: [PlanReading]; let intro: String; let prompt: String
    /// "Genesis 1–3", "Psalm 1, Proverbs 1", "John 3:1–21".
    var reference: String {
        var parts = [String](); var index = 0
        while index < readings.count {
            let first = readings[index]
            var last = first
            // Whole consecutive chapters of one book collapse into a range.
            while first.start == nil, index+1 < readings.count, readings[index+1].book == first.book,
                  readings[index+1].start == nil, readings[index+1].chapter == last.chapter+1 {
                index += 1; last = readings[index]
            }
            parts.append(last.chapter != first.chapter ? "\(first.book) \(first.chapter)–\(last.chapter)" : first.label)
            index += 1
        }
        return parts.joined(separator:", ")
    }
}

struct ReadingPlan: Identifiable, Sendable {
    let id: String; let title: String; let subtitle: String; let about: String
    /// What the plan helps with, used for the "What do you need?" filters.
    let needs: [String]
    /// About how many minutes a day.
    let minutes: Int
    let cover: String
    var video: String? = nil
    let days: [PlanDay]
    /// From a downloaded plan file: photographer, Today suggestion, retired, and dates it's listed.
    var credit: String? = nil
    var featured = false
    var retired = false
    var season: DateInterval? = nil
    func listed(on date: Date = Date()) -> Bool { !retired && (season?.contains(date) ?? true) }
    var length: PlanLength { days.count <= 7 ? .short : days.count <= 31 ? .weeks : .long }
}

enum PlanLength: String, CaseIterable, Identifiable, Sendable {
    case any = "Any length", short = "A week or less", weeks = "A few weeks", long = "Longer"
    var id: String { rawValue }
}

/// Saved progress for one plan. Days are counted from zero.
struct PlanProgress: Codable, Equatable {
    var started: Date
    var done: [Int] = []
    /// Reflections by day number, as text.
    var reflections: [String:String] = [:]
    var lastCompleted: Date?
    var finished: Date?
}

/// Where a reader stands in a plan, and how gently to help them keep going.
struct PlanStatus {
    let plan: ReadingPlan
    let progress: PlanProgress?
    var now = Date()
    var calendar = Calendar.current
    var started: Bool { progress != nil }
    var doneCount: Int { Set(progress?.done ?? []).filter { plan.days.indices.contains($0) }.count }
    var finished: Bool { progress?.finished != nil || (started && doneCount == plan.days.count) }
    /// The first day not yet read.
    var next: Int? { plan.days.indices.first { !(progress?.done ?? []).contains($0) } }
    var fraction: Double { Double(doneCount) / Double(max(1,plan.days.count)) }
    /// The day the schedule suggests for today, counted from the start date.
    var scheduled: Int {
        guard let progress else { return 0 }
        let days = calendar.dateComponents([.day],from:calendar.startOfDay(for:progress.started),to:calendar.startOfDay(for:now)).day ?? 0
        return min(max(0,days),plan.days.count-1)
    }
    /// Days the reader is behind the schedule. Never shown as a count of failures.
    var behind: Int { finished ? 0 : max(0,scheduled - (next ?? plan.days.count)) }
    /// True when a day of this plan was completed today.
    var nextDoneToday: Bool { progress?.lastCompleted.map { calendar.isDate($0,inSameDayAs:now) } ?? false }
    /// A start date that puts the next unread day on today.
    var shiftedStart: Date { calendar.date(byAdding:.day,value:-(next ?? 0),to:calendar.startOfDay(for:now)) ?? now }
}

enum PlanCatalog {
    /// Suggested first on Today when the app is using its built-in plans.
    static let featured = ["peace","newfaith","grief","john","psalmsproverbs","year"]
    static let needs = ["Anxiety","Rest","Grief","Hope","New to faith","Prayer","Wisdom","Courage","Gospels","Whole Bible"]

    static func plans(books: [BibleBook]) -> [ReadingPlan] {
        authored + [gospels(books:books), psalmsAndProverbs, wholeBible(books:books)]
    }

    private static func r(_ book: String, _ chapter: Int, _ start: Int? = nil, _ end: Int? = nil) -> PlanReading {
        PlanReading(book:book,chapter:chapter,start:start,end:end)
    }
    private static func d(_ title: String, _ readings: [PlanReading], _ intro: String, _ prompt: String) -> PlanDay {
        PlanDay(title:title,readings:readings,intro:intro,prompt:prompt)
    }

    static let authored: [ReadingPlan] = [
        ReadingPlan(id:"peace",title:"Anxious to at peace",subtitle:"Seven days of handing your worries to God.",
            about:"Anxiety tells you everything depends on you. Scripture tells a different story. Each day pairs one honest passage with one small step of trust.",
            needs:["Anxiety","Rest"],minutes:8,cover:"images/plans/peace.jpg",days:[
            d("Bring it to God",[r("Philippians",4,4,9)],"Paul writes from prison, yet his letter is full of joy. He doesn’t tell us to stop feeling anxious. He shows us where to bring it.","What is one worry you can name to God right now, plainly and specifically?"),
            d("Look at the birds",[r("Matthew",6,25,34)],"Jesus points to ordinary things: birds, flowers, grass. Our Father notices them, and He notices you far more.","What does tomorrow’s worry look like when you hand it back to tomorrow?"),
            d("Be still",[r("Psalm",46)],"Written for a time when the ground itself seemed to shake. The psalm moves from chaos to a quiet command: be still, and know.","Where could you make two minutes of stillness today?"),
            d("Cast your cares",[r("1 Peter",5,6,11)],"Peter wrote to people under real pressure. Casting is an active word: you throw the weight onto Someone strong enough to carry it.","What would it mean to cast this care, rather than carry it?"),
            d("Perfect peace",[r("Isaiah",26,1,4)],"A song for a strong city. Isaiah links peace to a mind that keeps returning to God, again and again.","What thought do you keep returning to? What would it look like to return to God instead?"),
            d("Peace I leave with you",[r("John",14,25,31)],"On His last night before the cross, Jesus speaks of a gift: His own peace, unlike anything the world gives.","How is Jesus’ peace different from the peace you usually look for?"),
            d("A quieted soul",[r("Psalm",131)],"Only three verses. David pictures a weaned child resting against its mother. Content, not because everything is solved, but because it is held.","What would it feel like to rest like that today?"),
        ]),
        ReadingPlan(id:"rest",title:"Rest for the weary",subtitle:"God’s care, an invitation, and a peace that stays.",
            about:"For seasons when you’re running on empty. Five readings about the God who restores, invites the tired, and keeps watch while you sleep.",
            needs:["Rest","Anxiety"],minutes:7,cover:"images/plans/rest.jpg",days:[
            d("The care of God",[r("Psalm",23)],"The best-known psalm was written by a shepherd. Every line is about what the Shepherd does: leads, restores, prepares, follows.","Which line of this psalm do you most need to be true today?"),
            d("An invitation to rest",[r("Matthew",11,25,30)],"Jesus speaks to people worn out by religion that only added weight. His yoke is a partnership, not another burden.","What heavy thing are you carrying that Jesus never asked you to carry?"),
            d("My soul waits",[r("Psalm",62,1,8)],"David repeats himself on purpose: my soul rests in God alone. Rest here is trust, not just sleep.","What else have you been leaning on for rest?"),
            d("Strength for the tired",[r("Isaiah",40,27,31)],"Spoken to people who felt forgotten. The everlasting God does not grow tired, and He shares His strength.","Where do you feel unseen right now? Read verse 28 again slowly."),
            d("Peace in troubled times",[r("John",14,1,14)],"Jesus begins with ‘Do not let your hearts be troubled.’ Then He tells His friends where He is going, and that He is the way there.","What trouble do you need to set beside Jesus’ words, ‘Believe also in Me’?"),
        ]),
        ReadingPlan(id:"grief",title:"When you’re grieving",subtitle:"Seven days with the God who stays close to the brokenhearted.",
            about:"Grief is not a lack of faith. These readings give words for sorrow, show Jesus weeping, and hold out a hope that doesn’t rush you.",
            needs:["Grief","Hope"],minutes:9,cover:"images/plans/grief.jpg",days:[
            d("Near to the brokenhearted",[r("Psalm",34,15,22)],"David wrote this after a frightening escape. He doesn’t promise no trouble; he promises God’s nearness in it.","Can you tell God honestly where your heart feels broken?"),
            d("Jesus wept",[r("John",11,17,37)],"Jesus knew He was about to raise Lazarus. He wept anyway. Your tears are not foreign to Him.","What does it mean to you that Jesus cried at a graveside?"),
            d("Why so downcast?",[r("Psalm",42)],"A psalm that argues with itself, between sorrow and hope, and lets both be real.","Write your own ‘why’ to God. He can hold it."),
            d("New every morning",[r("Lamentations",3,19,33)],"Written among the ruins of Jerusalem. In the middle of the book’s grief comes one of Scripture’s brightest lines.","What small mercy can you notice this morning?"),
            d("The God of all comfort",[r("2 Corinthians",1,3,11)],"Paul had been crushed beyond his strength. Comfort, he says, flows from God to us, and through us to others.","Who has comforted you? Who might you comfort, when the time is right?"),
            d("Grieving with hope",[r("1 Thessalonians",4,13,18)],"Paul doesn’t say ‘don’t grieve.’ He says grieve differently, with hope in the One who rose.","What hope do you hold, even if it feels faint today?"),
            d("Every tear",[r("Revelation",21,1,7)],"The Bible’s last chapters picture God wiping every tear. The story does not end in loss.","Rest in verse 4 for a moment. What do you long for God to make new?"),
        ]),
        ReadingPlan(id:"newfaith",title:"New to faith",subtitle:"A first week with Jesus: who He is and what He gives.",
            about:"Seven foundations for anyone starting out, or starting again. Who Jesus is, what grace means, how to pray, and the family you now belong to.",
            needs:["New to faith","Gospels"],minutes:10,cover:"images/plans/newfaith.jpg",days:[
            d("Who Jesus is",[r("John",1,1,18)],"John begins before the beginning. The Word who made everything stepped into His own world.","What stands out to you about who Jesus is in these verses?"),
            d("Born again",[r("John",3,1,21)],"A religious teacher visits Jesus at night with questions. Jesus answers with the most famous verse in the Bible.","What does it mean to you that God ‘so loved the world’?"),
            d("Made right",[r("Romans",3,21,26)],"Paul has shown that everyone falls short. Then comes ‘But now.’ God makes us right through faith, as a gift.","How does it feel to be made right as a gift rather than as a reward?"),
            d("By grace",[r("Ephesians",2,1,10)],"From dead to alive, by grace. And then: we are God’s workmanship, made for good works He prepared.","What might God be preparing you to do?"),
            d("Life in the Spirit",[r("Romans",8,1,17)],"No condemnation. God’s Spirit lives in His children and teaches us to call Him ‘Abba, Father.’","Which phrase here would you like to remember this week?"),
            d("Learning to pray",[r("Matthew",6,5,15)],"Jesus teaches a short, simple prayer. Not to impress, but to talk with a Father who already knows.","Pray the Lord’s Prayer slowly. Which line meant the most?"),
            d("A new family",[r("Acts",2,36,47)],"The first believers ate together, prayed together, and shared what they had. Faith was never meant to be lived alone.","Who could you share this journey with?"),
        ]),
        ReadingPlan(id:"john",title:"Meet Jesus in John",subtitle:"Walk through the Gospel, one chapter at a time.",
            about:"Twenty-one chapters, twenty-one days. John wrote so that you may believe. Each day opens with a little context so you know what to look for.",
            needs:["Gospels","New to faith"],minutes:12,cover:"images/plans/john.jpg",
            days:johnDays),
        ReadingPlan(id:"wisdom",title:"Wisdom for the everyday",subtitle:"Trust God, ask honestly, and put His words into practice.",
            about:"Wisdom in Scripture is practical: how to speak, decide, work and wait. Five readings to help you walk wisely this week.",
            needs:["Wisdom"],minutes:7,cover:"images/plans/wisdom.jpg",days:[
            d("Trust beyond what you can see",[r("Proverbs",3,1,12)],"A father’s advice to a child. The center is verse 5: trust with all your heart, not only your understanding.","Where are you leaning on your own understanding?"),
            d("Ask for wisdom",[r("James",1,2,8)],"James says trials can grow us, and if we lack wisdom, we can simply ask. God gives generously and without scolding.","What decision do you need wisdom for? Ask now."),
            d("Words that heal",[r("James",3,1,12)],"A tiny spark can set a forest on fire. James is honest about how hard it is to tame the tongue.","Whose day could your words make better today?"),
            d("Teach us to number our days",[r("Psalm",90)],"The oldest psalm, a prayer of Moses. Life is short; wisdom starts by seeing it clearly.","What would you do differently if you counted your days?"),
            d("Build on what Jesus says",[r("Matthew",7,24,29)],"Two houses, one storm. The difference was never the weather, but the foundation.","Which of Jesus’ words do you most need to put into practice?"),
        ]),
        ReadingPlan(id:"prayer",title:"When words are hard",subtitle:"Learn to pray with honesty, trust and gratitude.",
            about:"For when you don’t know what to say. Five passages that teach us to pray: honest complaint, simple trust, thankful requests.",
            needs:["Prayer","Anxiety"],minutes:7,cover:"images/plans/prayer.jpg",days:[
            d("An honest cry",[r("Psalm",13)],"‘How long?’ four times. David doesn’t pretend. And by the end, he chooses to trust.","Tell God honestly what feels too long right now."),
            d("The prayer Jesus taught",[r("Matthew",6,5,15)],"Short, simple, and shared. Jesus gives words when ours run out.","Pray it phrase by phrase, adding your own words after each line."),
            d("Bring your requests to God",[r("Philippians",4,4,9)],"Paul joins prayer and thanksgiving, and promises a peace that guards the heart.","Write three requests and one thank-you."),
            d("The Spirit helps us",[r("Romans",8,18,28)],"When we don’t know what to pray, the Spirit prays for us with groans too deep for words.","What can you leave with the Spirit that you can’t put into words?"),
            d("Keep asking",[r("Luke",11,1,13)],"Jesus tells a story about a persistent friend at midnight. God is a Father who loves to give good gifts.","What prayer have you stopped praying that you could pick up again?"),
        ]),
        ReadingPlan(id:"mercy",title:"The shape of mercy",subtitle:"See compassion, receive grace, and become a neighbor.",
            about:"Three stories and a charge. Mercy runs toward the hurting, welcomes the returning, and clothes us with compassion.",
            needs:["Hope"],minutes:8,cover:"images/plans/mercy.jpg",days:[
            d("Who is my neighbor?",[r("Luke",10,25,37)],"A lawyer wants to limit his duty. Jesus answers with a story where the hero is the outsider.","Who is the neighbor God has put in your path?"),
            d("A father runs",[r("Luke",15,11,32)],"In that culture, fathers didn’t run. This one does, before his son can finish his speech.","Which son do you see yourself in today?"),
            d("Clothe yourselves with compassion",[r("Colossians",3,12,17)],"Paul pictures virtues as clothes we put on each morning, with love over everything.","What will you ‘put on’ today?"),
        ]),
        ReadingPlan(id:"hope",title:"Hope through the night",subtitle:"Follow the promise of God’s presence into a new morning.",
            about:"Three readings that move from the ruins to the new creation, holding on to the God whose mercies don’t run out.",
            needs:["Hope","Grief"],minutes:8,cover:"images/plans/hope.jpg",days:[
            d("Mercies new every morning",[r("Lamentations",3,19,33)],"Written while the city lay in ruins. Hope here is a choice to remember who God is.","What do you choose to call to mind today?"),
            d("Hope in the middle of suffering",[r("Romans",8,18,39)],"Creation groans, we groan, the Spirit groans. And nothing can separate us from God’s love.","Which line in verses 38–39 do you need most?"),
            d("All things made new",[r("Revelation",21,1,7)],"The end of the story is a beginning: God dwelling with His people.","What would it change to live today in light of this ending?"),
        ]),
        ReadingPlan(id:"courage",title:"Courage for the next step",subtitle:"Walk through uncertainty with God’s presence in view.",
            about:"Courage in the Bible is rarely the absence of fear. It’s moving forward because God goes with you.",
            needs:["Courage"],minutes:7,cover:"images/plans/courage.jpg",days:[
            d("Be strong and courageous",[r("Joshua",1,1,9)],"Moses is gone and Joshua must lead. Three times God says ‘be strong,’ and gives the reason: I will be with you.","What next step needs courage from you?"),
            d("The LORD is my light",[r("Psalm",27)],"David names his fears and then names his God. Wait for the LORD, he says, twice.","What are you waiting on God for?"),
            d("A prayer for boldness",[r("Acts",4,23,31)],"Threatened by the authorities, the believers don’t pray for safety. They pray for boldness.","Pray for boldness in one specific place this week."),
        ]),
        ReadingPlan(id:"abide",title:"Stay close to Jesus",subtitle:"Listen, remain, and learn the way of love.",
            about:"Three readings on the quiet center of faith: sitting at Jesus’ feet, remaining in Him, and loving as He loves.",
            needs:["Prayer","New to faith"],minutes:7,cover:"images/plans/abide.jpg",days:[
            d("At the Lord’s feet",[r("Luke",10,38,42)],"Martha is busy serving; Mary sits and listens. Jesus says one thing is needed.","What distracts you from sitting with Jesus?"),
            d("Remain in the vine",[r("John",15,1,17)],"The night before the cross, Jesus uses a vineyard picture: fruit grows by staying connected.","What helps you stay connected to Jesus through the day?"),
            d("Love one another",[r("1 John",4,7,21)],"God is love, and love is how His people are known.","Who is hard for you to love right now? Pray for them by name."),
        ]),
        ReadingPlan(id:"beginnings",title:"Beginnings & promise",subtitle:"Creation, calling, and new life.",
            about:"Three beginnings that frame the whole Bible: a world made good, a family called, and the Word made flesh.",
            needs:["New to faith","Hope"],minutes:9,cover:"images/plans/beginnings.jpg",days:[
            d("In the beginning",[r("Genesis",1)],"Before anything else, God speaks, and it is good. The Bible opens with order, beauty and blessing.","Where do you see God’s goodness in creation today?"),
            d("The call of Abram",[r("Genesis",12,1,9)],"God calls one man to leave everything, with a promise to bless all nations through him.","What might God be calling you toward, or away from?"),
            d("The Word and the light",[r("John",1,1,18)],"John echoes Genesis: ‘In the beginning.’ Now the light has come into the world.","What does it mean that the light shines in the darkness?"),
        ]),
    ]

    private static let johnNotes: [(String,String,String)] = [
        ("The Word became flesh","John opens like Genesis. Watch for light, life, and the first disciples finding Jesus.","Which name or title for Jesus stands out to you?"),
        ("Water into wine","Jesus’ first sign happens at a wedding, quietly. Then He clears the temple, not quietly at all.","What does this chapter show about Jesus’ glory?"),
        ("Born again","Nicodemus comes at night. Listen for wind, light, and the love of God for the world.","What does ‘born of the Spirit’ mean to you?"),
        ("Living water","Jesus crosses every boundary to meet a woman at a well.","What thirst would you bring to Jesus?"),
        ("Do you want to be healed?","A man waiting thirty-eight years. A question that seems obvious, and isn’t.","Where do you need Jesus to ask you that question?"),
        ("The bread of life","Five thousand fed, a storm walked through, and a hard teaching that sends many away.","Peter says, ‘To whom would we go?’ How would you answer?"),
        ("Rivers of living water","Rumors and arguments at a festival. On the last day, Jesus stands and invites the thirsty.","What do people in this chapter get wrong about Jesus?"),
        ("The light of the world","A woman caught and brought for stoning, and a conversation about freedom and truth.","What does ‘the truth will set you free’ mean in your life?"),
        ("I was blind, now I see","A man born blind is healed, and the religious leaders can’t accept it.","What has Jesus opened your eyes to?"),
        ("The good shepherd","Jesus describes the sheep who know His voice, and a shepherd who lays down His life.","How do you recognize Jesus’ voice?"),
        ("The resurrection and the life","Lazarus has died. Jesus weeps, then calls him out of the tomb.","Jesus asks Martha, ‘Do you believe this?’ What is your answer today?"),
        ("The hour has come","Mary anoints Jesus, crowds wave palms, and Jesus speaks of a grain of wheat.","What does it mean to follow Jesus like a seed that falls?"),
        ("He washed their feet","The upper room begins. Jesus kneels with a towel.","Whose feet could you serve this week?"),
        ("The way, the truth and the life","Jesus comforts troubled friends and promises the Helper.","Which promise here do you most need?"),
        ("The vine and the branches","Remain, love, bear fruit. Jesus calls His followers friends.","What does it look like for you to remain in Him today?"),
        ("Your sorrow will turn to joy","Jesus prepares His friends for grief, the Spirit’s coming, and a joy no one can take away.","Where do you need sorrow turned to joy?"),
        ("Jesus prays for us","The longest prayer of Jesus in the Gospels, and He prays for you (verse 20).","Read verse 20 with your name in it. How does it feel?"),
        ("Arrested and denied","The garden, the trial, and Peter by the fire.","Where do you see yourself in Peter?"),
        ("It is finished","The cross, told simply. Pilate’s sign, the mother at the cross, and the last words.","Stay with ‘It is finished.’ What did Jesus finish for you?"),
        ("He is risen","An empty tomb, a woman in tears hearing her name, and doubting Thomas.","Jesus calls Mary by name. What does it mean that He knows yours?"),
        ("Do you love Me?","Breakfast on the beach. Jesus restores Peter with three questions.","How would you answer Jesus’ question today?"),
    ]
    private static var johnDays: [PlanDay] {
        johnNotes.enumerated().map { index,note in d(note.0,[r("John",index+1)],note.1,note.2) }
    }

    private static let gentlePrompts = [
        "What is one line you want to carry with you today?",
        "What does this reading show you about God?",
        "Where do you see yourself in today’s reading?",
        "What is one thing to thank God for after reading this?",
        "Is there a promise here to hold on to?",
        "What is one small way to live this out today?",
        "What surprised you in today’s reading?",
    ]

    /// Matthew, Mark, Luke and John in thirty days, about three chapters a day.
    static func gospels(books: [BibleBook]) -> ReadingPlan {
        let order = ["Matthew","Mark","Luke","John"]
        let chapters = order.flatMap { name in (1...(books.first { $0.name == name }?.chapters.count ?? 1)).map { r(name,$0) } }
        let days = split(chapters,into:30).enumerated().map { index,readings in
            d(PlanDay(title:"",readings:readings,intro:"",prompt:"").reference,readings,
              "Read it as one story. Notice what Jesus does, what He says, and how people respond to Him.",
              gentlePrompts[index % gentlePrompts.count])
        }
        return ReadingPlan(id:"gospels",title:"The Gospels in 30 days",subtitle:"Matthew, Mark, Luke and John: the life of Jesus in a month.",
            about:"About three chapters a day. Four witnesses, one Jesus. By the end you’ll have walked with Him from the manger to the empty tomb.",
            needs:["Gospels"],minutes:15,cover:"images/plans/gospels.jpg",days:days)
    }

    /// A psalm and a proverb a day for a month.
    static var psalmsAndProverbs: ReadingPlan {
        let days = (1...31).map { n in
            d("Day \(n) of wisdom",[r("Psalm",n),r("Proverbs",n)],
              "A psalm to pray, a proverb to live. Read the psalm slowly as your own prayer, then look for one practical line in the proverb.",
              gentlePrompts[(n-1) % gentlePrompts.count])
        }
        return ReadingPlan(id:"psalmsproverbs",title:"Psalms & Proverbs",subtitle:"A month of prayer and practical wisdom.",
            about:"One psalm and one chapter of Proverbs each day. The psalms teach you to pray; the proverbs teach you to walk.",
            needs:["Wisdom","Prayer"],minutes:9,cover:"images/plans/psalmsproverbs.jpg",days:days)
    }

    /// Every chapter from Genesis to Revelation, spread over 365 days.
    static func wholeBible(books: [BibleBook]) -> ReadingPlan {
        let chapters = books.flatMap { book in (1...max(1,book.chapters.count)).map { r(book.name,$0) } }
        let days = split(chapters,into:365).enumerated().map { index,readings in
            d(PlanDay(title:"",readings:readings,intro:"",prompt:"").reference,readings,
              "Keep the big story in view: creation, rescue, and a King who makes all things new. It’s fine to read quickly and come back later.",
              gentlePrompts[index % gentlePrompts.count])
        }
        return ReadingPlan(id:"year",title:"The whole Bible in a year",subtitle:"Genesis to Revelation, about three chapters a day.",
            about:"The whole story, in order. If you miss days, shift the plan and keep going. There is no falling behind here, only picking up where you left off.",
            needs:["Whole Bible"],minutes:18,cover:"images/plans/year.jpg",days:days)
    }

    /// Splits items into `count` runs as evenly as possible.
    static func split<T>(_ items: [T], into count: Int) -> [[T]] {
        guard count > 0, !items.isEmpty else { return [] }
        return (0..<count).compactMap { index in
            let start = index * items.count / count, end = (index+1) * items.count / count
            return start < end ? Array(items[start..<end]) : nil
        }
    }
}

extension ReadingPlan {
    /// The Unsplash photographer behind the plan's cover photo.
    var photoCredit: String? { credit ?? PlanCatalog.photoCredits[id] }
}

extension PlanCatalog {
    /// Cover photos come from Unsplash (free licence); credits are listed in Content/ATTRIBUTION.txt too.
    static let photoCredits: [String:String] = [
        "peace":"Neil Thomas","rest":"Emily Campbell","grief":"Hannah Domsic","newfaith":"Carsten Stalljohann",
        "john":"Chris Gallimore","gospels":"Jonny Gios","psalmsproverbs":"Liana S","year":"Harish Bharti",
        "hope":"Artem Sapegin","prayer":"Erik van Dijk","abide":"Syuhei Inoue","mercy":"simon",
        "courage":"Wei Liang","wisdom":"Rolf Schmidbauer","beginnings":"Sarah Mason",
    ]
}
