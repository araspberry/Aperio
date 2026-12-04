import SwiftUI
import Observation

/// The reader's chosen look. Automatic follows the iPhone's Light/Dark setting.
enum ReadingAppearance: String, CaseIterable, Identifiable {
    case automatic, paper, sepia, night
    var id: String { rawValue }
    var title: String { switch self { case .automatic: "Automatic"; case .paper: "Paper"; case .sepia: "Sepia"; case .night: "Night" } }
    var icon: String { switch self { case .automatic: "circle.lefthalf.filled"; case .paper: "sun.max"; case .sepia: "cup.and.saucer"; case .night: "moon" } }
    /// The palette actually shown, given the iPhone's current color scheme.
    func resolved(system: ColorScheme) -> ReadingAppearance {
        self == .automatic ? (system == .dark ? .night : .paper) : self
    }
    var colorScheme: ColorScheme? { switch self { case .automatic: nil; case .night: .dark; default: .light } }
}

struct ThemePalette: Equatable {
    var paper, ink, graphite, olive, sage, muted, line, card, onDark: Color
    var night = false
    static let paper = ThemePalette(paper:Color(hex:0xFAF9F6),ink:Color(hex:0x252826),graphite:Color(hex:0x303536),
        olive:Color(hex:0x536143),sage:Color(hex:0xCDD6B8),muted:Color(hex:0x676B63),line:Color(hex:0xDFDFD5),
        card:.white,onDark:Color(hex:0xFAF9F6))
    static let sepia = ThemePalette(paper:Color(hex:0xF3EAD7),ink:Color(hex:0x3B2E22),graphite:Color(hex:0x3D352B),
        olive:Color(hex:0x5B6340),sage:Color(hex:0xD3D3AE),muted:Color(hex:0x77695A),line:Color(hex:0xDDCFB2),
        card:Color(hex:0xFAF4E6),onDark:Color(hex:0xF6EFE0))
    static let night = ThemePalette(paper:Color(hex:0x1D2120),ink:Color(hex:0xE4E3DC),graphite:Color(hex:0x2A302E),
        olive:Color(hex:0xAEBC92),sage:Color(hex:0xC2CCA9),muted:Color(hex:0xA3A69C),line:Color(hex:0x3A403D),
        card:Color(hex:0x262B2A),onDark:Color(hex:0xE4E3DC),night:true)
    static func of(_ appearance: ReadingAppearance) -> ThemePalette {
        switch appearance { case .sepia: .sepia; case .night: .night; default: .paper }
    }
}

/// Views read colors through `Theme`; Observation re-renders any view that read
/// a color when the palette changes, so state such as scroll position is kept.
@Observable final class ThemeState {
    static let shared = ThemeState()
    var palette = ThemePalette.paper
}

extension PersonalData {
    var readingAppearance: ReadingAppearance { appearance.flatMap(ReadingAppearance.init(rawValue:)) ?? .paper }
}

/// Applies the saved appearance to the whole app, sheets included.
struct AppearanceRoot<Content: View>: View {
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.colorScheme) private var system
    @ViewBuilder let content: Content
    var body: some View {
        content.preferredColorScheme(personal.data.readingAppearance.colorScheme)
            .onAppear(perform:apply)
            .onChange(of:personal.data.appearance) { _,_ in apply() }
            .onChange(of:system) { _,_ in apply() }
    }
    private func apply() {
        let next = ThemePalette.of(personal.data.readingAppearance.resolved(system:system))
        if ThemeState.shared.palette != next { ThemeState.shared.palette = next }
    }
}

enum Theme {
    private static var palette: ThemePalette { ThemeState.shared.palette }
    static var paper: Color { palette.paper }
    static var ink: Color { palette.ink }
    static var graphite: Color { palette.graphite }
    static var olive: Color { palette.olive }
    static var sage: Color { palette.sage }
    static var muted: Color { palette.muted }
    static var line: Color { palette.line }
    /// Raised cards on the page (white on Paper).
    static var card: Color { palette.card }
    /// Text and icons on graphite surfaces (header, dock, Study Center).
    static var onDark: Color { palette.onDark }
    static var isNight: Bool { palette.night }
    static let ribbon = Color(hex:0xF52E24)
    static func serif(_ size: CGFloat) -> Font { .custom("Georgia",size:size,relativeTo:.body) }
}
extension Color {
    init(hex: UInt32) { self.init(red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255) }
}
struct Eyebrow: View {
    let text: String; var light = false
    var body: some View { Text(text.uppercased()).font(.system(.caption,design:.rounded).weight(.bold)).tracking(2).foregroundStyle(light ? Theme.sage : Theme.olive) }
}
struct AperioWordmark: View {
    var body: some View {
        HStack(alignment:.firstTextBaseline,spacing:8) {
            (Text("aperio").foregroundStyle(Theme.onDark) + Text(".").foregroundStyle(Theme.ribbon))
                .font(Theme.serif(29)).tracking(-1.5)
            StudyBibleSubtitle()
        }.fixedSize().accessibilityElement(children:.ignore)
    }
}
struct StudyBibleSubtitle: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let letters = Array("STUDY BIBLE")
    private let base = Color(hex:0x98A188)
    var body: some View {
        if reduceMotion {
            Text("STUDY BIBLE").font(.system(size:11,weight:.medium,design:.serif).italic()).tracking(1.2).foregroundStyle(Theme.sage)
        } else {
            TimelineView(.animation(minimumInterval:1.0/24)) { timeline in
                HStack(alignment:.firstTextBaseline,spacing:1.2) {
                    ForEach(letters.indices,id:\.self) { index in
                        let light = brightness(at:timeline.date,index:index)
                        Text(String(letters[index])).font(.system(size:11,weight:.medium,design:.serif).italic())
                            .foregroundStyle(base)
                            .overlay { Text(String(letters[index])).font(.system(size:11,weight:.medium,design:.serif).italic()).foregroundStyle(Theme.sage).opacity(light) }
                            .shadow(color:Theme.sage.opacity(light*0.6),radius:light*4)
                    }
                }
            }
        }
    }
    private func brightness(at date:Date,index:Int) -> Double {
        // A slow, soft two-crest shimmer passes each letter, then rests.
        // There are no hard on/off flashes or changes to the text's position.
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:7.2)
        let progress = (cycle-0.4-Double(index)*0.34)/1.35
        guard (0...1).contains(progress) else { return 0 }
        return pow(sin(.pi*progress),2)*(0.86+0.14*cos(progress*4 * .pi))
    }
}
struct AperioButton: ButtonStyle {
    var light = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(.subheadline).weight(.semibold)).padding(.horizontal,20).padding(.vertical,15).frame(minHeight:48)
            .foregroundStyle(light ? Theme.graphite : Theme.onDark).background(light ? Theme.sage : Theme.graphite,in:RoundedRectangle(cornerRadius:12))
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}
struct ReadingText: View {
    let text: String; var size: CGFloat = 18
    var body: some View {
        Text((try? AttributedString(markdown:text,options:.init(interpretedSyntax:.inlineOnlyPreservingWhitespace))) ?? AttributedString(text))
            .font(Theme.serif(size)).lineSpacing(7).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct EmptyState: View {
    let title: String; let detail: String; let icon: String
    var body: some View { VStack(spacing:18) { Image(systemName:icon).font(.system(size:32,weight:.light)).foregroundStyle(Theme.olive); Text(title).font(Theme.serif(26)); Text(detail).font(.subheadline).foregroundStyle(Theme.muted).multilineTextAlignment(.center) }.frame(maxWidth:.infinity).padding(.vertical,50).padding(.horizontal,24) }
}
