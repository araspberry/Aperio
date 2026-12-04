import SwiftUI

/// The app's four destinations. Prayer and Saved share Journal (tabs 2 and 3);
/// Account and Give share You (tabs 4 and 5).
struct AperioTabBar: View {
    static let height: CGFloat = 54
    @EnvironmentObject var navigation: NavigationState
    private struct Item { let title: String; let icon: String; let tabs: [Int] }
    private let items = [
        Item(title:"Today",icon:"sun.horizon",tabs:[0]),
        Item(title:"Bible",icon:"book",tabs:[1]),
        Item(title:"Journal",icon:"bookmark",tabs:[2,3]),
        Item(title:"You",icon:"person.crop.circle",tabs:[4,5])
    ]
    var body: some View {
        HStack(spacing:0) {
            ForEach(items,id:\.title) { item in
                let selected = item.tabs.contains(navigation.tab)
                Button {
                    if item.tabs.contains(2) { navigation.tab = selected ? navigation.tab : navigation.journalTab }
                    else if !selected { navigation.tab = item.tabs[0] }
                    navigation.study = false
                    navigation.chromeHidden = false
                } label: {
                    VStack(spacing:3) {
                        Image(systemName:selected ? item.icon + ".fill" : item.icon).font(.system(size:20)).frame(height:24)
                        Text(item.title).font(.caption2.weight(.semibold))
                    }.frame(maxWidth:.infinity,minHeight:48).contentShape(Rectangle())
                        .foregroundStyle(selected ? Theme.olive : Theme.muted)
                }.buttonStyle(.plain)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(selected ? [.isSelected,.isButton] : .isButton)
                    .accessibilityIdentifier("tab.\(item.title.lowercased())")
            }
        }.padding(.horizontal,8).frame(height:Self.height)
            .background(Theme.paper.ignoresSafeArea(edges:.bottom))
            .overlay(alignment:.top) { Rectangle().fill(Theme.line).frame(height:0.5) }
            .accessibilityElement(children:.contain)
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
