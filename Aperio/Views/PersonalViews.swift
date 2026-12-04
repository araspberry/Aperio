import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct AnnotationEditor: View {
    let passage: Passage; let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var scripture: ReaderScriptureStore
    @Environment(\.dismiss) var dismiss
    @State private var note = ""
    @State private var color: String?
    @State private var bookmarked = false
    var body: some View {
        NavigationStack {
            Form {
                Section(library.name(passage,verse:true) + " · " + scripture.translation.rawValue) { Text(scripture.verses(passage,library:library).first { $0.contains(passage.verse) }?.displayText ?? "").font(Theme.serif(21)).lineSpacing(6) }
                Section("Highlight") {
                    HStack(spacing:16) {
                        ForEach(["olive","gold","rose","blue"],id:\.self) { option in
                            Button { color = color == option ? nil : option } label:{ Circle().fill(highlight(option)).frame(width:42,height:42).overlay { if color == option { Image(systemName:"checkmark").foregroundStyle(Theme.ink) } } }.buttonStyle(.plain).accessibilityLabel("\(option) highlight").accessibilityAddTraits(color == option ? .isSelected : [])
                        }
                        Button { color = nil } label:{ Image(systemName:"xmark.circle").frame(width:42,height:42) }.accessibilityLabel("Remove highlight")
                    }
                }
                Section("Your note") { TextEditor(text:$note).frame(minHeight:150).accessibilityIdentifier("note.editor") }
                Toggle("Bookmark verse",isOn:$bookmarked)
                Button("Open in Study Center") { save(); navigation.selectedVerse = passage.verse; navigation.study = true; dismiss() }
            }.scrollContentBackground(.hidden).background(Theme.paper).navigationTitle("Make it yours").navigationBarTitleDisplayMode(.inline).toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Save") { save(); if personal.error == nil { dismiss() } }.fontWeight(.semibold) }
            }
        }.tint(Theme.olive).onAppear { let current = personal.annotation(passage); note = current.note; color = current.color; bookmarked = current.bookmarked }
    }
    func save() { personal.save(Annotation(passage:passage,note:note,color:color,bookmarked:bookmarked)) }
}
struct SavedView: View {
    let library: ContentLibrary
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var navigation: NavigationState
    @State private var filter = "All"
    var entries: [Annotation] { personal.data.annotations.filter { filter == "All" || (filter == "Notes" && !$0.note.isEmpty) || (filter == "Highlights" && $0.color != nil) || (filter == "Bookmarks" && $0.bookmarked) }.sorted { $0.updated > $1.updated } }
    var body: some View {
        ScrollView { VStack(alignment:.leading,spacing:22) {
            Eyebrow(text:"Your reading life")
            Text("Keep what stays with you.").font(Theme.serif(34)).tracking(-0.7)
            Picker("Show saved",selection:$filter) { ForEach(["All","Notes","Highlights","Bookmarks"],id:\.self) { Text($0).tag($0) } }.pickerStyle(.segmented)
            if entries.isEmpty { EmptyState(title:"A place for your discoveries",detail:"Tap a verse while reading to highlight it, bookmark it, or write a note.",icon:"bookmark") }
            ForEach(entries) { entry in
                Button { personal.update { $0.activeJourney = nil }; navigation.read(entry.passage) } label:{
                    VStack(alignment:.leading,spacing:12) {
                        HStack { Text(library.name(entry.passage,verse:true) + " · BSB").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.olive); Spacer(); if entry.bookmarked { Image(systemName:"bookmark.fill").foregroundStyle(Theme.olive) } }
                        Text(library.verses(entry.passage).first { $0.v == entry.passage.verse }?.t ?? "").font(Theme.serif(21)).lineSpacing(5)
                        if !entry.note.isEmpty { Divider(); Text(entry.note).font(.subheadline).lineSpacing(4).foregroundStyle(Theme.muted) }
                    }.padding(20).frame(maxWidth:.infinity,alignment:.leading).background(entry.color == nil ? Theme.card : highlight(entry.color),in:RoundedRectangle(cornerRadius:16))
                }.buttonStyle(.plain)
            }
        }.padding(24).padding(.bottom,90) }
    }
}
struct PrayerView: View {
    @EnvironmentObject var personal: PersonalStore
    @State private var editor: Prayer?
    @State private var answeredOnly = false
    var body: some View {
        ScrollView { VStack(alignment:.leading,spacing:24) {
            HStack { Eyebrow(text:"A quiet space"); Spacer(); Image(systemName:"hands.sparkles").foregroundStyle(Theme.olive) }
            Text("Bring what’s on your heart.").font(Theme.serif(35)).tracking(-0.8)
            Text("A few honest words are enough.").font(.subheadline).foregroundStyle(Theme.muted)
            Button { editor = Prayer(title:"",body:"") } label:{ Label("Write a prayer",systemImage:"plus") }.buttonStyle(AperioButton())
            Toggle("Answered prayers",isOn:$answeredOnly).font(.subheadline)
            let prayers = personal.data.prayers.filter { !answeredOnly || $0.answered }.sorted { $0.updated > $1.updated }
            if prayers.isEmpty { EmptyState(title:answeredOnly ? "Remember the answers" : "Begin where you are",detail:answeredOnly ? "Mark a prayer answered to keep it here." : "Your prayers are saved privately on this device. You can export a backup from Account.",icon:"leaf") }
            ForEach(prayers) { prayer in
                Button { editor = prayer } label:{ VStack(alignment:.leading,spacing:12) {
                    HStack { Text(prayer.title).font(Theme.serif(25)); Spacer(); if prayer.answered { Image(systemName:"checkmark.seal").foregroundStyle(Theme.olive) } }
                    Text(prayer.body).font(.subheadline).lineSpacing(5).foregroundStyle(Theme.muted)
                    Text(prayer.updated,format:.dateTime.month().day().year()).font(.caption).foregroundStyle(Theme.olive)
                }.padding(22).frame(maxWidth:.infinity,alignment:.leading).background(Theme.card,in:RoundedRectangle(cornerRadius:18)) }.buttonStyle(.plain)
            }
        }.padding(24).padding(.bottom,90) }.sheet(item:$editor) { prayer in PrayerEditor(prayer:prayer) }
    }
}
struct PrayerEditor: View {
    @State var prayer: Prayer
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) var dismiss
    @State private var delete = false
    var body: some View {
        NavigationStack {
            Form {
                Section("A name for this prayer") { TextField("What’s on your heart?",text:$prayer.title).accessibilityIdentifier("prayer.title") }
                Section("Your words") { TextEditor(text:$prayer.body).frame(minHeight:240).accessibilityIdentifier("prayer.body") }
                Toggle("Answered",isOn:$prayer.answered)
                if personal.data.prayers.contains(where: { $0.id == prayer.id }) { Button("Delete prayer",role:.destructive) { delete = true } }
            }.scrollContentBackground(.hidden).background(Theme.paper).navigationTitle("Your prayer").navigationBarTitleDisplayMode(.inline).toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) { Button("Save") { prayer.updated = Date(); personal.update { $0.prayers.removeAll { $0.id == prayer.id }; $0.prayers.append(prayer) }; if personal.error == nil { dismiss() } }.disabled(prayer.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty) }
            }.confirmationDialog("Delete this prayer?",isPresented:$delete,titleVisibility:.visible) { Button("Delete prayer",role:.destructive) { personal.update { $0.prayers.removeAll { $0.id == prayer.id } }; dismiss() } }
        }.tint(Theme.olive)
    }
}
struct AccountView: View {
    let library: ContentLibrary
    /// Shown above the sign-in section, for the You tab's shortcuts.
    var leading = AnyView(EmptyView())
    @EnvironmentObject var personal: PersonalStore
    @EnvironmentObject var account: AccountStore
    @State private var name = ""
    @State private var savedName: String?
    @FocusState private var nameFocused: Bool
    @State private var backup: URL?
    @State private var importing = false
    @State private var message: String?
    var body: some View {
        ScrollView { VStack(alignment:.leading,spacing:25) {
            leading
            AccountSignInView(library:library)
            Divider()
            VStack(alignment:.leading,spacing:14) {
                Text("Your name on this device").font(Theme.serif(23))
                TextField("Your first name",text:$name).textContentType(.givenName).focused($nameFocused)
                    .padding(14).background(Theme.card,in:RoundedRectangle(cornerRadius:10))
                    .accessibilityIdentifier("account.name")
                Button {
                    savedName = nil
                    let trimmedName = String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(50))
                    personal.update { $0.name = trimmedName }
                    if personal.error == nil {
                        name = trimmedName
                        savedName = trimmedName
                        nameFocused = false
                        UIAccessibility.post(notification:.announcement,argument:"Name saved")
                    }
                } label: {
                    HStack(spacing:8) {
                        if savedName == name { Image(systemName:"checkmark").accessibilityHidden(true) }
                        Text(savedName == name ? "Name saved" : "Save name")
                    }
                }.buttonStyle(AperioButton()).accessibilityIdentifier("account.saveName")
            }
            Divider()
            Text("Your personal backup").font(Theme.serif(25))
            Text("BSB Scripture and study work offline. NLT requires an internet connection. Back up your personal study whenever you like. Prayer journal, reading progress, and quiz results currently stay on this device.").font(.subheadline).lineSpacing(5).foregroundStyle(Theme.muted)
            Button { do { backup = try personal.exportURL() } catch { message = "We couldn’t prepare your backup." } } label:{ Label("Prepare a personal backup",systemImage:"square.and.arrow.up") }.buttonStyle(AperioButton())
            if let backup { ShareLink("Save or share backup",item:backup).font(.subheadline.weight(.semibold)); Text("The backup contains your private prayers and notes. Save it somewhere you trust.").font(.caption).foregroundStyle(Theme.muted) }
            Button { importing = true } label:{ Label("Restore an Aperio backup",systemImage:"square.and.arrow.down") }.padding(.vertical,10)
            Divider()
            Text("About Aperio").font(Theme.serif(25))
            Text("Read. Understand. Live.\nBerean Standard Bible (public domain). Original-language data from the Berean translation tables and Open Scriptures Strong’s dictionaries. Commentary and introductions are saved editorial content.").font(.subheadline).lineSpacing(5).foregroundStyle(Theme.muted)
            Text(ScriptureTranslation.nlt.copyright).font(.caption).foregroundStyle(Theme.muted)
            Link("Privacy policy",destination:URL(string:"https://aperiobible.com/#privacy")!)
            Text("Aperio · " + (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")).font(.caption).foregroundStyle(Theme.muted)
        }.frame(maxWidth:540,alignment:.leading).padding(24).padding(.bottom,90).frame(maxWidth:.infinity) }.onAppear { name = personal.data.name; savedName = nil }
            .onChange(of:account.signedIn) { _,_ in name = personal.data.name; savedName = nil }
            .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
                do { try personal.importBackup(result.get()); message = "Your backup was merged. Existing entries were preserved." } catch { message = "This file couldn’t be restored. Please select an Aperio personal backup." }
            }.alert("Backup",isPresented:Binding(get:{message != nil},set:{if !$0 { message = nil }})) { Button("OK",role:.cancel) {} } message:{Text(message ?? "")}
    }
}
struct SettingsView: View {
    @ObservedObject var notifications: DailyNotificationStore
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Scripture type size") {
                    Slider(value:Binding(get:{personal.data.fontSize},set:{ value in personal.update { $0.fontSize = value } }),in:18...32,step:1).accessibilityLabel("Scripture text size")
                    Text("The LORD is my shepherd; I shall not want.").font(Theme.serif(personal.data.fontSize)).lineSpacing(7).padding(.vertical,14)
                }
                Section { AppearanceChooser().padding(.vertical,6) }
                Section { LayoutChooser().padding(.vertical,6) }
                Section("Daily Scripture") {
                    NavigationLink {
                        DailyNotificationPreferencesView(store:notifications).navigationTitle("Verse notifications").navigationBarTitleDisplayMode(.inline)
                    } label: {
                        Label("Verse of the Day notifications",systemImage:"bell").accessibilityIdentifier("settings.notifications")
                    }
                }
                Section("Accessibility") { Text("Aperio follows your iPhone’s text-size settings and Reduce Motion preference. VoiceOver labels are included for reading and study controls.").font(.subheadline) }
            }.scrollContentBackground(.hidden).background(Theme.paper).navigationTitle("Reading settings").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(Theme.olive)
    }
}
struct SearchView: View {
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) var dismiss
    @State private var query = ""
    @State private var results = [SearchResult]()
    @State private var searching = false
    var body: some View {
        NavigationStack {
            List {
                Text("Search uses BSB wording. Passages open in your selected translation.").font(.caption).foregroundStyle(Theme.muted)
                if query.count < 2 {
                    Section {
                        Text("Start with the words you remember, a topic, or a passage reference. You don’t need the exact wording.").foregroundStyle(Theme.muted)
                        ForEach(["Works tested by fire","Peace when anxious","Love is patient","Psalm 23"],id:\.self) { example in
                            Button { query = example } label: { Label(example,systemImage:"magnifyingglass").foregroundStyle(Theme.olive) }
                        }
                    } header: { Text("Find your way into Scripture") }
                } else if searching { ProgressView("Finding passages…") }
                else if results.isEmpty { Text("No close matches yet. Try the main words you remember, like ‘work fire’, or enter a reference such as ‘1 Cor 3:13’.").foregroundStyle(Theme.muted) }
                ForEach(results) { result in
                    Button { personal.update { $0.activeJourney = nil }; navigation.read(result.passage); dismiss() } label:{ VStack(alignment:.leading,spacing:8) {
                        HStack { Text(result.reference + " · BSB").font(.caption.weight(.semibold)).foregroundStyle(Theme.olive); Spacer(); Text(result.match).font(.caption2).foregroundStyle(Theme.muted) }
                        Text(result.text).font(Theme.serif(19)).lineSpacing(4).foregroundStyle(Theme.ink)
                        Label("Read in context",systemImage:"arrow.right").font(.caption).foregroundStyle(Theme.olive)
                    }.padding(.vertical,8) }.accessibilityIdentifier("search.result.\(result.passage.id)")
                }
                if results.count == 100 { Text("Showing the 100 closest matches. Add another word to narrow your search.").font(.caption) }
            }.searchable(text:$query,prompt:"Remembered words, topic, or reference").navigationTitle("Search Scripture").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
                .task(id:query) {
                    let current = query
                    searching = current.count >= 2; results = []
                    do { try await Task.sleep(for:.milliseconds(200)) } catch { return }
                    let found = await Task.detached { library.search(current) }.value
                    guard !Task.isCancelled else { return }; results = found; searching = false
                }
        }.tint(Theme.olive)
    }
}

/// Prayer and Saved, side by side under one tab.
struct JournalView: View {
    let library: ContentLibrary
    @EnvironmentObject var navigation: NavigationState
    var body: some View {
        VStack(spacing:0) {
            Picker("Journal",selection:Binding(get:{ navigation.tab == 3 ? 3 : 2 },set:{ navigation.tab = $0 })) {
                Text("Prayer").tag(2)
                Text("Saved").tag(3)
            }.pickerStyle(.segmented).padding(.horizontal,24).padding(.top,12).padding(.bottom,4)
                .accessibilityIdentifier("journal.section")
            if navigation.tab == 3 { SavedView(library:library) } else { PrayerView() }
        }
    }
}

/// Account, reading settings, Verse of the Day, giving and privacy.
struct YouView: View {
    let library: ContentLibrary
    var showGiving = false
    let onSettings: () -> Void
    let onDailyVerse: () -> Void
    @EnvironmentObject var navigation: NavigationState
    var body: some View {
        AccountView(library:library,leading:AnyView(shortcuts))
    }
    private var shortcuts: some View {
        VStack(alignment:.leading,spacing:14) {
            Eyebrow(text:"You")
            VStack(spacing:0) {
                row("Verse of the Day reminders","bell",id:"you.dailyVerse",action:onDailyVerse)
                Divider().overlay(Theme.line).padding(.leading,52)
                row("Reading settings","textformat.size",id:"you.settings",action:onSettings)
                if showGiving {
                    Divider().overlay(Theme.line).padding(.leading,52)
                    row("Give","heart",id:"you.give") { navigation.tab = 5 }
                }
                Divider().overlay(Theme.line).padding(.leading,52)
                Link(destination:URL(string:"https://aperiobible.com/#privacy")!) { rowLabel("Privacy","hand.raised",external:true) }
                    .accessibilityIdentifier("you.privacy")
            }.background(Theme.card,in:RoundedRectangle(cornerRadius:16))
                .overlay { RoundedRectangle(cornerRadius:16).strokeBorder(Theme.line,lineWidth:0.75) }
            Divider().padding(.top,8)
        }
    }
    private func row(_ title:String,_ icon:String,id:String,action:@escaping ()->Void) -> some View {
        Button(action:action) { rowLabel(title,icon) }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
    private func rowLabel(_ title:String,_ icon:String,external:Bool = false) -> some View {
        HStack(spacing:14) {
            Image(systemName:icon).font(.system(size:17)).foregroundStyle(Theme.olive).frame(width:24)
            Text(title).font(.body).foregroundStyle(Theme.ink)
            Spacer()
            Image(systemName:external ? "arrow.up.right" : "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
        }.padding(.horizontal,14).frame(minHeight:52).contentShape(Rectangle())
    }
}

/// Giving, opened from You, with a way back.
struct GivingPage: View {
    @ObservedObject var availability: GivingAvailability
    @EnvironmentObject var navigation: NavigationState
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            Button { navigation.tab = 4 } label: { Label("You",systemImage:"chevron.left").font(.subheadline.weight(.semibold)).frame(minHeight:44) }
                .padding(.horizontal,20).accessibilityIdentifier("give.back")
            GivingView(availability:availability)
        }
    }
}
