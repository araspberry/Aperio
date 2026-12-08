import SwiftUI

/// Switches for the reader's bottom chrome, so each part can be turned off on its own.
enum ReaderChrome {
    /// Study lives inside the floating tab capsule instead of a separate dark bar.
    static let studyInTabBar = true
    /// The capsule tucks away while reading down a chapter (never with VoiceOver on).
    static let hidesWhileReading = true
}

/// The app's four destinations, in a small frosted capsule floating above the
/// bottom edge. Prayer and Saved share Journal (tabs 2 and 3); Account and
/// Give share You (tabs 4 and 5).
struct AperioTabBar: View {
    static let height: CGFloat = 58
    /// Gap between the capsule and the bottom safe area.
    static let lift: CGFloat = 12
    /// Room content must leave at the bottom so the capsule never covers it.
    static let clearance: CGFloat = height + lift
    @EnvironmentObject var navigation: NavigationState
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill
    /// On the Bible tab with a chapter open, Study joins the capsule.
    private var showsStudy: Bool {
        ReaderChrome.studyInTabBar && navigation.tab == 1 && navigation.passage.chapter > 0 && personal.data.activeJourney == nil
    }
    private struct Item { let title: String; let icon: String; let tabs: [Int] }
    private let items = [
        Item(title:"Today",icon:"sun.horizon",tabs:[0]),
        Item(title:"Bible",icon:"book",tabs:[1]),
        Item(title:"Journal",icon:"bookmark",tabs:[2,3]),
        Item(title:"You",icon:"person.crop.circle",tabs:[4,5])
    ]
    var body: some View {
        HStack(spacing:2) {
            ForEach(items,id:\.title) { item in
                let selected = item.tabs.contains(navigation.tab)
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.82)) {
                        if item.tabs.contains(2) { navigation.tab = selected ? navigation.tab : navigation.journalTab }
                        else if !selected { navigation.tab = item.tabs[0] }
                    }
                    navigation.study = false
                    navigation.chromeHidden = false
                } label: {
                    HStack(spacing:7) {
                        Image(systemName:selected ? item.icon + ".fill" : item.icon).font(.system(size:19,weight:.medium))
                        if selected && !(showsStudy && item.tabs == [1]) { Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize() }
                    }
                    .foregroundStyle(selected ? Theme.paper : Theme.muted)
                    .padding(.horizontal,selected ? 16 : 0)
                    .frame(minWidth:52,minHeight:46)
                    .background {
                        if selected { Capsule().fill(Theme.olive).matchedGeometryEffect(id:"pill",in:pill) }
                    }
                    .contentShape(Capsule())
                }.buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(selected ? [.isSelected,.isButton] : .isButton)
                    .accessibilityIdentifier("tab.\(item.title.lowercased())")
            }
            if showsStudy {
                Rectangle().fill(Theme.line).frame(width:1,height:24).padding(.horizontal,6).accessibilityHidden(true)
                Button { navigation.study = true } label: {
                    HStack(spacing:6) {
                        Image(systemName:"books.vertical").font(.system(size:16,weight:.semibold))
                        Text("Study").font(.subheadline.weight(.semibold)).lineLimit(1).fixedSize()
                    }.foregroundStyle(Theme.olive).padding(.horizontal,14).frame(minHeight:46)
                        .background(Theme.olive.opacity(Theme.isNight ? 0.22 : 0.12),in:Capsule())
                        .contentShape(Capsule())
                }.buttonStyle(.plain).transition(.opacity.combined(with:.scale(scale:0.9)))
                    .accessibilityLabel("Open Study Center").accessibilityIdentifier("reader.study")
            }
        }.animation(reduceMotion ? nil : .spring(response:0.32,dampingFraction:0.82),value:showsStudy)
        .padding(6).frame(height:Self.height)
            .modifier(FloatingGlass())
            .padding(.bottom,Self.lift)
            .accessibilityElement(children:.contain)
    }
}

/// Liquid Glass on iOS 26; frosted material before it. A hairline and soft
/// shadow keep the capsule legible on Paper, Sepia and Night.
private struct FloatingGlass: ViewModifier {
    func body(content: Content) -> some View {
        glass(content)
            .overlay { Capsule().strokeBorder(Theme.isNight ? Color.white.opacity(0.10) : Theme.line,lineWidth:0.5) }
            .compositingGroup()
            .shadow(color:.black.opacity(Theme.isNight ? 0.35 : 0.12),radius:16,y:6)
    }
    @ViewBuilder private func glass(_ content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(Theme.paper.opacity(0.35)),in:Capsule())
        } else {
            content.background(.ultraThinMaterial,in:Capsule())
        }
    }
}

/// The reader's "Aa" sheet: type size, appearance and layout.
struct ReadingOptionsSheet: View {
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:26) {
                    TextSizeControl()
                    AppearanceChooser()
                    LayoutChooser()
                }.padding(22)
            }.background(Theme.paper).navigationTitle("Reading").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() }.fontWeight(.semibold) } }
        }.tint(Theme.olive).foregroundStyle(Theme.ink)
    }
}

struct TextSizeControl: View {
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Eyebrow(text:"Text size")
            HStack(spacing:12) {
                Text("A").font(Theme.serif(15))
                Slider(value:Binding(get:{personal.data.fontSize},set:{ value in personal.update { $0.fontSize = value } }),in:18...32,step:1)
                    .accessibilityLabel("Scripture text size").accessibilityIdentifier("reading.size")
                Text("A").font(Theme.serif(26))
            }
            Text("The LORD is my shepherd; I shall not want.").font(Theme.serif(personal.data.fontSize)).lineSpacing(7)
        }
    }
}

/// The top-bar appearance switch: a small menu with the four choices. Its icon
/// shows the current choice; the same setting as the reader's Aa sheet.
struct AppearanceMenuButton: View {
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        let current = personal.data.readingAppearance
        Menu {
            Picker("Appearance",selection:Binding(get:{ personal.data.readingAppearance },
                                                    set:{ value in personal.update { $0.appearance = value.rawValue } })) {
                ForEach(ReadingAppearance.allCases) { option in
                    Label(option.title,systemImage:option.icon).tag(option)
                }
            }
        } label: {
            Image(systemName:current.icon).font(.title3).frame(width:44,height:44)
        }.accessibilityLabel("Appearance").accessibilityValue(current.title)
            .accessibilityIdentifier("header.appearance")
    }
}

struct AppearanceChooser: View {
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Eyebrow(text:"Appearance")
            HStack(spacing:10) {
                ForEach(ReadingAppearance.allCases) { option in
                    let selected = personal.data.readingAppearance == option
                    let palette = ThemePalette.of(option == .automatic ? .paper : option)
                    Button { personal.update { $0.appearance = option.rawValue } } label: {
                        VStack(spacing:7) {
                            ZStack {
                                if option == .automatic {
                                    HStack(spacing:0) { ThemePalette.paper.paper; ThemePalette.night.paper }
                                } else { palette.paper }
                                Text("Aa").font(Theme.serif(17)).foregroundStyle(option == .automatic ? ThemePalette.paper.ink : palette.ink)
                                    .padding(.trailing,option == .automatic ? 18 : 0)
                                if option == .automatic {
                                    Text("Aa").font(Theme.serif(17)).foregroundStyle(ThemePalette.night.ink).padding(.leading,26)
                                }
                            }.frame(height:52).clipShape(RoundedRectangle(cornerRadius:12))
                                .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(selected ? Theme.olive : Theme.line,lineWidth:selected ? 2 : 1) }
                            Text(option.title).font(.caption.weight(selected ? .semibold : .regular))
                                .foregroundStyle(selected ? Theme.olive : Theme.muted)
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(.plain)
                        .accessibilityLabel(option == .automatic ? "Automatic, follows iPhone appearance" : option.title)
                        .accessibilityAddTraits(selected ? [.isSelected,.isButton] : .isButton)
                        .accessibilityIdentifier("reading.appearance.\(option.rawValue)")
                }
            }
            if personal.data.readingAppearance == .automatic {
                Text("Follows your iPhone: Paper in Light Mode, Night in Dark Mode.").font(.caption).foregroundStyle(Theme.muted)
            }
        }
    }
}

struct LayoutChooser: View {
    @EnvironmentObject var personal: PersonalStore
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Eyebrow(text:"Layout")
            Picker("Layout",selection:Binding(get:{ personal.data.paragraphLayout == true },set:{ value in personal.update { $0.paragraphLayout = value } })) {
                Text("Verse by verse").tag(false)
                Text("Paragraphs").tag(true)
            }.pickerStyle(.segmented).accessibilityIdentifier("reading.layout")
            Text(personal.data.paragraphLayout == true ? "Verses flow together as running text, with small verse numbers." : "Each verse starts on its own line.")
                .font(.caption).foregroundStyle(Theme.muted)
        }
    }
}
