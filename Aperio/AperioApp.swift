import SwiftUI

@main struct AperioApp: App {
    @UIApplicationDelegateAdaptor(AperioNotificationDelegate.self) private var notificationDelegate
    @StateObject private var personal: PersonalStore
    @StateObject private var account: AccountStore
    @StateObject private var scripture: ReaderScriptureStore
    init() {
        let accountPersonal: PersonalStore
        #if DEBUG
        let testDirectory = ProcessInfo.processInfo.environment["APERIO_UI_TEST"] == "1" ? FileManager.default.temporaryDirectory.appendingPathComponent("AperioUITest") : nil
        if let testDirectory, ProcessInfo.processInfo.environment["APERIO_UI_TEST_RESET"] == "1" { try? FileManager.default.removeItem(at:testDirectory) }
        accountPersonal = PersonalStore(directory:testDirectory)
        _personal = StateObject(wrappedValue: accountPersonal)
        _scripture = StateObject(wrappedValue:ReaderScriptureStore(directory:testDirectory))
        #else
        accountPersonal = PersonalStore()
        _personal = StateObject(wrappedValue: accountPersonal)
        _scripture = StateObject(wrappedValue:ReaderScriptureStore())
        #endif
        _account = StateObject(wrappedValue:AccountStore(personal:accountPersonal,testing:ProcessInfo.processInfo.environment["APERIO_UI_TEST"] == "1" && ProcessInfo.processInfo.environment["APERIO_UI_TEST_ACCOUNT"] != "1"))
    }
    private let library: Result<ContentLibrary,Error> = Result {
        let content = try ContentLibrary()
        RemotePlanCatalog.useSavedCopy(in:content)
        return content
    }
    var body: some Scene {
        WindowGroup {
            switch library {
            case .success(let content): AppearanceRoot { AppShell(library:content) }.environmentObject(personal).environmentObject(account).environmentObject(scripture)
            case .failure: ContentUnavailableView("Aperio couldn’t open",systemImage:"book.closed",description:Text("The Scripture library could not be loaded. Please reinstall the app after backing up your personal data."))
            }
        }
    }
}
@MainActor final class NavigationState: ObservableObject {
    @Published var tab = 0 { didSet { if tab == 2 || tab == 3 { journalTab = tab } } }
    /// The last Journal section shown: 2 Prayer, 3 Saved.
    var journalTab = 2
    /// True while the reader hides its dock and the tab bar for reading.
    @Published var chromeHidden = false
    @Published var passage = Passage(book:18,chapter:23)
    @Published var study = false
    @Published var selectedVerse: Int?
    @Published var wordSelection: ReaderWordSelection?
    /// Words the passage picker hands to Search Scripture.
    @Published var searchRequest: String?
    func read(_ passage: Passage) { self.passage = passage; selectedVerse = nil; wordSelection = nil; study = false; tab = 1 }
}
struct AppShell: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var account: AccountStore
    @StateObject private var navigation = NavigationState()
    @State private var search = false
    @State private var settings = false
    @State private var subscribe = false
    @StateObject private var newsletter: VerseSubscriptionStore
    @StateObject private var notifications: DailyNotificationStore
    @StateObject private var notificationRouter = DailyNotificationRouter.shared
    @State private var navigationReady = false
    @StateObject private var giving = GivingAvailability()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var showTabBar: Bool { !navigation.study && !(navigation.tab == 1 && navigation.chromeHidden) }
    @State private var givingVisit = UUID()
    init(library:ContentLibrary) {
        self.library = library
        #if DEBUG
        let directory = ProcessInfo.processInfo.environment["APERIO_UI_TEST"] == "1" ? FileManager.default.temporaryDirectory.appendingPathComponent("AperioUITest") : nil
        _newsletter = StateObject(wrappedValue:VerseSubscriptionStore(directory:directory))
        _notifications = StateObject(wrappedValue:DailyNotificationStore(library:library,client:IPhoneDailyNotificationClient(),directory:directory))
        #else
        _newsletter = StateObject(wrappedValue:VerseSubscriptionStore())
        _notifications = StateObject(wrappedValue:DailyNotificationStore(library:library,client:IPhoneDailyNotificationClient()))
        #endif
    }
    var body: some View {
        VStack(spacing:0) {
            // Home draws its own header inside the morning-light wash.
            if navigation.tab != 0 {
            HStack {
                Button { navigation.tab = 0 } label: { AperioWordmark() }.buttonStyle(.plain).accessibilityLabel("Aperio Study Bible, Home")
                Spacer()
                Button { search = true } label: { Image(systemName:"magnifyingglass").font(.title3).frame(width:44,height:44) }.accessibilityLabel("Search Scripture")
                AppearanceMenuButton()
            }.foregroundStyle(Theme.onDark).padding(.horizontal,22).padding(.bottom,10).background(Theme.graphite)
            }
            ZStack {
                Theme.paper
                switch navigation.tab {
                case 0: HomeView(library:library,onSearch:{ search = true },onDailyVerse:{ subscribe = true })
                case 1: ReaderView(library:library)
                case 2,3: JournalView(library:library)
                case 5:
                    if giving.available { GivingPage(availability:giving).id(givingVisit) }
                    else { YouView(library:library,showGiving:false,onSettings:{ settings = true },onDailyVerse:{ subscribe = true }) }
                default: YouView(library:library,showGiving:giving.available,onSettings:{ settings = true },onDailyVerse:{ subscribe = true })
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
                .overlay(alignment:.bottom) {
                    if showTabBar { AperioTabBar().transition(reduceMotion ? .opacity : .move(edge:.bottom).combined(with:.opacity)) }
                }
                .animation(.easeInOut(duration:reduceMotion ? 0.15 : 0.25),value:showTabBar)
        }.background(Theme.graphite.ignoresSafeArea(edges:.top)).background(Theme.paper.ignoresSafeArea(edges:.bottom)).foregroundStyle(Theme.ink).tint(Theme.olive)
            .environmentObject(navigation)
            .task { await giving.observe() }
            .task { await notifications.refresh() }
            .task { await account.prepare() }
            .task { await RemotePlanCatalog.checkForUpdate(library:library) }
            .onChange(of:scenePhase) { _,phase in if phase == .active { Task { await giving.refresh(); await notifications.refresh(); await account.prepare() } } }
            .onChange(of:navigation.tab) { _,tab in if tab == 4 { Task { await giving.refresh() } } }
            .onChange(of:giving.available) { _,available in if !available,navigation.tab == 5 { navigation.tab = 0 } }
            .onAppear {
                if !navigationReady {
                    if library.valid(personal.data.passage) { navigation.passage = personal.data.passage }
                    navigationReady = true
                }
                openNotification()
            }
            .onChange(of:notificationRouter.destination?.id) { _,_ in openNotification() }
            .onChange(of:navigation.passage) { _,new in personal.update { $0.passage = new }; personal.recordRecent(new) }
            .onChange(of:navigation.searchRequest) { _,request in if request != nil { search = true } }
            .sheet(isPresented:$search,onDismiss:{ navigation.searchRequest = nil }) { SearchView(library:library,initialQuery:navigation.searchRequest ?? "").environmentObject(navigation) }
            .sheet(isPresented:$settings) { SettingsView(notifications:notifications) }
            .sheet(isPresented:$subscribe) { VerseSubscriptionView(store:newsletter,notifications:notifications) }
            .alert("Couldn’t save",isPresented:Binding(get:{personal.error != nil},set:{if !$0 { personal.error = nil }})) { Button("OK",role:.cancel) {} } message:{ Text(personal.error ?? "") }
            .onOpenURL { url in
                if let destination = GivingAppReturn(url:url) {
                    // A return link is navigation only, never proof of payment.
                    // Stripe and the server remain the source of payment status.
                    search = false; settings = false; subscribe = false
                    givingVisit = UUID()
                    if destination == .reading { navigation.read(navigation.passage) }
                    else { Task { await giving.refresh(); if giving.available { navigation.tab = 5 } } }
                    return
                }
                let pieces = (url.fragment ?? url.path).split(separator:"/").map(String.init)
                if pieces.first == "home" { navigation.tab = 0 }
                else if pieces.count >= 2, let chapter = Int(pieces[1]), let p = library.passage(book:pieces[0].removingPercentEncoding ?? pieces[0],chapter:chapter,verse:pieces.count>2 ? Int(pieces[2]) ?? 1 : 1) { navigation.read(p) }
            }
    }
    private func openNotification() {
        guard navigationReady,let destination = notificationRouter.destination else { return }
        notificationRouter.destination = nil
        let passage = destination.passage
        guard library.verses(passage).contains(where: { $0.v == passage.verse }) else { return }
        search = false; settings = false; subscribe = false
        personal.update { $0.activeJourney = nil }
        navigation.read(passage)
    }
}

/// Reading plans the app can update without an App Store release.
/// The newest good plan file is used from the next launch; until then, and if
/// anything goes wrong, the last good copy or the built-in plans are used.
enum RemotePlanCatalog {
    /// Published from github.com/araspberry/aperio-plans, which checks every edit before it goes live.
    static let defaultURL = URL(string:"https://plans.aperiobible.com/catalog.json")!
    private static var environment: [String:String] { ProcessInfo.processInfo.environment }

    /// Debug builds only: APERIO_PLANS_URL (for testing a file before it goes live), else the
    /// "plans.catalogURL" setting, else the live address. Off in UI tests unless set.
    /// App Store builds always use the live address.
    static var catalogURL: URL? {
        #if DEBUG
        if let override = environment["APERIO_PLANS_URL"] ?? UserDefaults.standard.string(forKey:"plans.catalogURL") {
            return override.isEmpty || override == "off" ? nil : URL(string:override)
        }
        return environment["APERIO_UI_TEST"] == "1" ? nil : defaultURL
        #else
        return defaultURL
        #endif
    }

    static func useSavedCopy(in library: ContentLibrary) {
        let cache = PlanCatalogCache.standard
        #if DEBUG
        // APERIO_PLANS_URL=off forgets any downloaded plans (back to the built-in ones).
        if environment["APERIO_PLANS_URL"] == "off" { cache.clear(); return }
        guard catalogURL != nil else { return }
        if environment["APERIO_UI_TEST_RESET"] == "1" { cache.clear(); return }
        #endif
        if let (document,plans) = cache.load(books:library.books) {
            library.usePlanCatalog(document,plans:plans,covers:cache)
        }
    }

    static func checkForUpdate(library: ContentLibrary) async {
        guard let url = catalogURL else { return }
        let outcome = await PlanCatalogUpdater.refresh(from:url,books:library.books,cache:.standard)
        #if DEBUG
        print("Reading plans:",outcome,"(using \(library.planCatalogVersion ?? "built-in plans"))")
        #endif
    }
}
