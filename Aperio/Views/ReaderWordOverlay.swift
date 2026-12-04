import SwiftUI

/// A bottom-attached word drawer. Its opaque surface covers the home-indicator
/// area; only the handle resizes it, leaving the dictionary free to scroll.
struct ReaderWordOverlay: View {
    let selection: ReaderWordSelection
    let library: ContentLibrary
    let onClose: () -> Void
    let onRead: (Passage) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settledFraction: CGFloat?
    @GestureState private var dragTranslation: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            let available = max(1,geometry.size.height)
            let maximum = available * 0.92
            let minimum = min(320,maximum)
            let settled = bounded(available * (settledFraction ?? 0.58),minimum:minimum,maximum:maximum)
            let height = bounded(settled - dragTranslation,minimum:minimum,maximum:maximum)
            let bottomInset = max(24,geometry.safeAreaInsets.bottom)
            ZStack(alignment:.bottom) {
                Color.black.opacity(0.32).contentShape(Rectangle())
                    .onTapGesture(perform:onClose)
                    .accessibilityHidden(true)
                VStack(spacing:0) {
                    Capsule().fill(WordStudyStyle.accent).frame(width:46,height:5)
                        .frame(maxWidth:.infinity).frame(height:42)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance:3,coordinateSpace:.global)
                            .updating($dragTranslation) { value,state,_ in state = value.translation.height }
                            .onEnded { value in
                                let proposed = settled - value.translation.height
                                let predicted = settled - value.predictedEndTranslation.height
                                if proposed < minimum - 72 || (value.translation.height > 60 && predicted < minimum - 120) {
                                    onClose()
                                } else {
                                    resize(to:proposed,available:available,minimum:minimum,maximum:maximum)
                                }
                            })
                        .onTapGesture(count:2) {
                            resize(to:settled > available * 0.75 ? available * 0.58 : maximum,
                                   available:available,minimum:minimum,maximum:maximum)
                        }
                        .accessibilityElement(children:.ignore)
                        .accessibilityLabel("Resize word study")
                        .accessibilityValue("\(Int(height / available * 100)) percent expanded")
                        .accessibilityHint("Drag up or down. Double-tap to expand or lower. Swipe down to close.")
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment:
                                resize(to:settled + available * 0.15,available:available,minimum:minimum,maximum:maximum)
                            case .decrement:
                                resize(to:settled - available * 0.15,available:available,minimum:minimum,maximum:maximum)
                            @unknown default: break
                            }
                        }
                        .accessibilityAction(named:"Expand word study") {
                            resize(to:maximum,available:available,minimum:minimum,maximum:maximum)
                        }
                        .accessibilityAction(named:"Close word study",onClose)
                        .accessibilityIdentifier("wordStudy.resize")
                    ReaderWordSheet(selection:selection,library:library,onClose:onClose,onRead:onRead)
                        .frame(width:geometry.size.width,height:max(0,height-42-bottomInset)).clipped()
                        .padding(.bottom,bottomInset)
                }
                .frame(width:geometry.size.width,height:height)
                .background(WordStudyStyle.background)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius:28,bottomLeadingRadius:0,bottomTrailingRadius:0,topTrailingRadius:28))
                .accessibilityElement(children:.contain)
                .accessibilityAddTraits(.isModal)
                .accessibilityAction(.escape,onClose)
                .accessibilityIdentifier("wordStudy.drawer")
            }.frame(width:geometry.size.width,height:geometry.size.height,alignment:.bottom)
        }
        .ignoresSafeArea(.container)
        .environment(\.colorScheme,.light)
        .onChange(of:selection.id) { _,_ in settledFraction = nil }
    }

    private func bounded(_ height:CGFloat,minimum:CGFloat,maximum:CGFloat) -> CGFloat {
        min(maximum,max(minimum,height))
    }
    private func resize(to height:CGFloat,available:CGFloat,minimum:CGFloat,maximum:CGFloat) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration:0.22)) {
            settledFraction = bounded(height,minimum:minimum,maximum:maximum) / available
        }
    }
}
