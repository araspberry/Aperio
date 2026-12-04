import SwiftUI

struct ReaderWordSelection: Identifiable {
    let passage: Passage
    let word: StudyWord
    var id: String { "\(passage.id):\(word.id)" }
}

/// SwiftUI keeps the verse as continuous, wrapping text. Only exact supplied
/// phrase ranges become links; spaces, punctuation and unmatched text stay plain.
struct WordLinkedScripture: View {
    let text: String
    let spans: [WordStudySpan]
    let size: CGFloat
    var highlightColor: String? = nil
    let onSelect: (StudyWord) -> Void

    private var linkedText: AttributedString {
        var content = AttributedString(text)
        for span in spans {
            guard let range = Range(span.range,in:text),
                  let start = AttributedString.Index(range.lowerBound,within:content),
                  let end = AttributedString.Index(range.upperBound,within:content),
                  let url = URL(string:"aperio-word://lookup/\(span.id)") else { continue }
            content[start..<end].link = url
            content[start..<end].foregroundColor = Theme.ink
        }
        return content
    }
    var body: some View {
        Text(linkedText).font(Theme.serif(size)).lineSpacing(9)
            .markerHighlight(highlightColor)
            .tint(Theme.ink).frame(maxWidth:.infinity,alignment:.leading)
            .environment(\.openURL,OpenURLAction { url in
                guard url.scheme == "aperio-word", url.host == "lookup",
                      let id = Int(url.lastPathComponent),
                      let span = spans.first(where: { $0.id == id }) else { return .discarded }
                onSelect(span.word)
                return .handled
            })
    }
}

/// Colors are local to word study so the reader's established palette is unchanged.
enum WordStudyStyle {
    // Owner-selected preview: Aperio olive, near-white, and no enclosing card.
    static let accent = Theme.olive
    static let background = Color(hex:0xFAFAFA)
    static let ink = Color(hex:0x282D2B)
    static let muted = Color(hex:0x717472)
    static let accentText = Theme.olive
    static let deepAccent = Theme.olive
    static let badge = Theme.olive.opacity(0.12)
}

struct ReaderWordSheet: View {
    let selection: ReaderWordSelection
    let library: ContentLibrary
    let onClose: () -> Void
    let onRead: (Passage) -> Void
    @State private var lexemes = [String:Lexeme]()
    @State private var details = [String:WordStudyDetail]()
    private var word: StudyWord { selection.word }

    var body: some View {
        VStack(spacing:0) {
            HStack(alignment:.center) {
                VStack(alignment:.leading,spacing:5) {
                    Text("WORD STUDY").font(.caption.weight(.bold)).tracking(2.4)
                        .foregroundStyle(WordStudyStyle.accentText)
                    Text("\(library.name(selection.passage,verse:true)) · BSB")
                        .font(.subheadline).foregroundStyle(WordStudyStyle.muted)
                }
                Spacer(minLength:12)
                Button(action:onClose) {
                    Image(systemName:"xmark").font(.system(size:15,weight:.semibold))
                        .frame(width:44,height:44)
                        .background(WordStudyStyle.ink.opacity(0.05),in:Circle())
                }.buttonStyle(.plain).accessibilityLabel("Close word study").accessibilityIdentifier("wordStudy.close")
            }.padding(.horizontal,24).padding(.top,4).padding(.bottom,16)
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    VStack(alignment:.leading,spacing:9) {
                        Text(word.g).font(Theme.serif(28)).foregroundStyle(WordStudyStyle.ink)
                            .accessibilityIdentifier("wordStudy.phrase")
                        Text(word.o).font(.system(size:32,design:.serif)).foregroundStyle(WordStudyStyle.accentText)
                            .fixedSize(horizontal:false,vertical:true).accessibilityIdentifier("wordStudy.original")
                        Text([word.tr,word.lang].filter { !$0.isEmpty }.joined(separator:" · "))
                            .font(.subheadline).foregroundStyle(WordStudyStyle.muted)
                    }.padding(.top,20)
                    ForEach(word.ids,id:\.self) { id in
                        WordStudyEntryContent(id:id,entry:lexemes[id],detail:details[id],passage:selection.passage,
                                           library:library,onRead:{ onClose(); onRead($0) })
                    }
                    if !word.grammar.isEmpty {
                        DisclosureGroup {
                            Text(word.grammar).font(.subheadline).lineSpacing(5)
                                .foregroundStyle(WordStudyStyle.ink).padding(.top,12)
                        } label: {
                            Label("Grammar in this verse",systemImage:"textformat.abc")
                                .font(.subheadline.weight(.semibold)).frame(minHeight:44)
                        }.tint(WordStudyStyle.deepAccent).foregroundStyle(WordStudyStyle.deepAccent)
                    }
                    Text("Read the word in its context. English phrases and Hebrew or Greek words do not always match one for one.")
                        .font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(4)
                    Text("BSB word alignment · Strong’s dictionary\nSaved word study, available offline.")
                        .font(.caption2).foregroundStyle(WordStudyStyle.muted).lineSpacing(3)
                }.padding(.horizontal,24).padding(.bottom,24).frame(maxWidth:.infinity,alignment:.leading)
            }.accessibilityIdentifier("wordStudy.content")
        }.foregroundStyle(WordStudyStyle.ink)
            .onAppear {
                lexemes = (try? library.lexemes(word.lang)) ?? [:]
                details = (try? library.wordStudyDetails()) ?? [:]
            }
    }
}

private struct WordStudyEntryContent: View {
    let id: String
    let entry: Lexeme?
    let detail: WordStudyDetail?
    let passage: Passage
    let library: ContentLibrary
    let onRead: (Passage) -> Void

    var body: some View {
        VStack(alignment:.leading,spacing:18) {
            ViewThatFits(in:.horizontal) {
                HStack { strongBadge; Spacer(minLength:8); meaningLabel }
                VStack(alignment:.leading,spacing:12) { strongBadge; meaningLabel }
            }
            if let entry {
                ReadingText(text:detail?.summary ?? entry.strongs_def?.trimmingCharacters(in:.whitespacesAndNewlines) ?? "A dictionary definition is not available for this entry.",size:22)
                    .accessibilityIdentifier("wordStudy.definition.\(id)")
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Text("Dictionary form").font(.caption).foregroundStyle(WordStudyStyle.muted)
                    Text(entry.lemma).font(.system(.body,design:.serif)).foregroundStyle(WordStudyStyle.deepAccent)
                }.fixedSize(horizontal:false,vertical:true)
                if let context = detail?.contexts[passage.id] {
                    VStack(alignment:.leading,spacing:8) {
                        Text("HERE IN \(library.name(passage,verse:true).uppercased())")
                            .font(.caption2.weight(.bold)).tracking(1).foregroundStyle(WordStudyStyle.deepAccent)
                        Text(context).font(.subheadline).lineSpacing(5)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                        .accessibilityIdentifier("wordStudy.context.\(id)")
                }
                if let detail {
                    DisclosureGroup {
                        VStack(alignment:.leading,spacing:20) {
                            ForEach(Array(detail.senses.enumerated()),id:\.offset) { index,sense in
                                VStack(alignment:.leading,spacing:8) {
                                    HStack(alignment:.firstTextBaseline,spacing:9) {
                                        Text(String(format:"%02d",index+1)).font(.caption.monospacedDigit().weight(.bold))
                                            .foregroundStyle(WordStudyStyle.deepAccent)
                                        Text(sense.title).font(.subheadline.weight(.semibold))
                                    }
                                    Text(sense.explanation).font(.subheadline).lineSpacing(5)
                                    Button { onRead(sense.example) } label: {
                                        HStack { Text(library.name(sense.example,verse:true)); Image(systemName:"arrow.up.right").font(.caption.weight(.semibold)) }
                                            .font(.subheadline.weight(.medium)).frame(minHeight:44)
                                    }.buttonStyle(.plain).foregroundStyle(WordStudyStyle.deepAccent)
                                        .accessibilityIdentifier("wordStudy.example.\(id).\(index)")
                                }
                            }
                            Text(detail.caution).font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(4)
                        }.padding(.top,14)
                    } label: { sectionLabel("Meaning & usage",icon:"text.book.closed") }
                    DisclosureGroup {
                        if let definition = entry.strongs_def {
                            ReadingText(text:definition.trimmingCharacters(in:.whitespacesAndNewlines),size:18).padding(.top,10)
                        }
                    } label: { sectionLabel("Strong’s original definition",icon:"quote.opening") }
                }
                if let derivation = entry.derivation, !derivation.isEmpty {
                    DisclosureGroup {
                        VStack(alignment:.leading,spacing:10) {
                            ReadingText(text:derivation,size:18)
                            Text("Historical word-origin notes can be uncertain. A root does not determine every meaning of a word.")
                                .font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(3)
                        }.padding(.top,12)
                    } label: { sectionLabel("Word origin",icon:"arrow.triangle.branch") }
                }
                if let kjv = entry.kjv_def, !kjv.isEmpty {
                    DisclosureGroup {
                        VStack(alignment:.leading,spacing:10) {
                            ReadingText(text:kjv,size:18)
                            Text("Traditional King James renderings across different contexts; not interchangeable definitions for this verse.")
                                .font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(3)
                        }.padding(.top,12)
                    } label: { sectionLabel("Traditional English renderings",icon:"character.book.closed") }
                }
            } else {
                Text("This dictionary entry could not be opened.").font(.subheadline)
            }
            DisclosureGroup {
                VStack(alignment:.leading,spacing:8) {
                    Text("The same word can carry different meanings. Read each passage in context.")
                        .font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(4).padding(.vertical,8)
                    ForEach(relatedPassages) { related in
                        Button { onRead(related) } label: {
                            HStack { Text(library.name(related,verse:true)); Spacer(); Image(systemName:"arrow.up.right").font(.caption) }
                                .font(.subheadline.weight(.medium)).frame(minHeight:44)
                        }.buttonStyle(.plain).foregroundStyle(WordStudyStyle.deepAccent)
                    }
                    if relatedPassages.count == 20 { Text("Showing the first 20 linked passages.").font(.caption).foregroundStyle(WordStudyStyle.muted) }
                }
            } label: { sectionLabel("Other passages with this word",icon:"book.pages") }
            if let detail {
                DisclosureGroup {
                    VStack(alignment:.leading,spacing:6) {
                        Text("Plain-English explanations by Aperio, checked against these dictionary entries and the linked Scripture examples.")
                            .font(.caption).foregroundStyle(WordStudyStyle.muted).lineSpacing(4).padding(.top,8)
                        ForEach(detail.sources) { source in
                            if let url = URL(string:source.url) {
                                Link(destination:url) { Text(source.label).font(.caption).frame(minHeight:44,alignment:.leading) }
                            }
                        }
                    }
                } label: { sectionLabel("Sources",icon:"info.circle") }
            }
        }.foregroundStyle(WordStudyStyle.ink).tint(WordStudyStyle.deepAccent)
            .frame(maxWidth:.infinity,alignment:.leading)
            .environment(\.colorScheme,.light)
    }
    private var strongBadge: some View {
        Text("Strong’s \(id)").font(.subheadline.weight(.bold))
            .foregroundStyle(WordStudyStyle.deepAccent).padding(.horizontal,12).padding(.vertical,8)
            .background(WordStudyStyle.badge,in:Capsule())
            .accessibilityIdentifier("wordStudy.strong.\(id)")
    }
    private var meaningLabel: some View {
        Text(detail == nil ? "DEFINITION" : "IN PLAIN ENGLISH")
            .font(.system(size:10,weight:.bold)).tracking(1).foregroundStyle(WordStudyStyle.muted)
    }
    private func sectionLabel(_ title:String,icon:String) -> some View {
        Label(title,systemImage:icon).font(.subheadline.weight(.semibold))
            .foregroundStyle(WordStudyStyle.deepAccent).frame(minHeight:44,alignment:.leading)
    }
    private var relatedPassages: [Passage] {
        var seen = Set<Passage>()
        return ((try? library.occurrences(id)) ?? []).compactMap { item in
            guard item.count == 3 else { return nil }
            let candidate = Passage(book:item[0],chapter:item[1],verse:item[2])
            guard library.valid(candidate), seen.insert(candidate).inserted else { return nil }
            return candidate
        }.prefix(20).map { $0 }
    }
}

/// Stable, slightly feathered edges: no texture bitmap or animation is needed.
struct MarkerStroke: Shape {
    func path(in rect: CGRect) -> Path {
        let top: [CGFloat] = [0.12,0.08,0.11,0.06,0.1,0.07,0.12,0.08,0.1,0.06,0.11,0.08]
        let bottom: [CGFloat] = [0.88,0.92,0.89,0.94,0.90,0.93,0.88,0.92,0.89,0.94,0.90,0.92]
        var path = Path()
        path.move(to:CGPoint(x:rect.minX+2,y:rect.minY+rect.height*top[0]))
        for i in 1..<top.count {
            path.addLine(to:CGPoint(x:rect.minX+rect.width*CGFloat(i)/CGFloat(top.count-1),y:rect.minY+rect.height*top[i]))
        }
        path.addLine(to:CGPoint(x:rect.maxX-2,y:rect.minY+rect.height*0.28))
        path.addLine(to:CGPoint(x:rect.maxX,y:rect.minY+rect.height*0.48))
        path.addLine(to:CGPoint(x:rect.maxX-1,y:rect.minY+rect.height*0.68))
        for i in bottom.indices.reversed() {
            path.addLine(to:CGPoint(x:rect.minX+rect.width*CGFloat(i)/CGFloat(bottom.count-1),y:rect.minY+rect.height*bottom[i]))
        }
        path.addLine(to:CGPoint(x:rect.minX+2,y:rect.minY+rect.height*0.70))
        path.addLine(to:CGPoint(x:rect.minX,y:rect.minY+rect.height*0.49))
        path.addLine(to:CGPoint(x:rect.minX+3,y:rect.minY+rect.height*0.28))
        path.closeSubpath()
        return path
    }
}

@available(iOS 18.0, *)
private struct MarkerTextRenderer: TextRenderer {
    let color: Color
    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            let bounds = line.typographicBounds.rect
            let stroke = CGRect(x:bounds.minX-3,y:bounds.minY+bounds.height*0.1,
                                width:bounds.width+6,height:bounds.height*0.92)
            context.fill(MarkerStroke().path(in:stroke),with:.color(color))
            var streak = Path()
            streak.move(to:CGPoint(x:stroke.minX+3,y:stroke.minY+stroke.height*0.19))
            streak.addQuadCurve(to:CGPoint(x:stroke.maxX-2,y:stroke.minY+stroke.height*0.15),
                                control:CGPoint(x:stroke.midX,y:stroke.minY+stroke.height*0.1))
            context.stroke(streak,with:.color(color.opacity(0.28)),lineWidth:1)
            context.draw(line)
        }
    }
    var displayPadding: EdgeInsets { EdgeInsets(top:2,leading:4,bottom:2,trailing:4) }
}

extension View {
    @ViewBuilder func markerHighlight(_ name: String?) -> some View {
        if let name {
            if #available(iOS 18.0, *) {
                self.textRenderer(MarkerTextRenderer(color:highlight(name)))
            } else {
                // Older systems keep the same quiet brushed treatment behind the text.
                self.background(highlight(name),in:MarkerStroke())
            }
        } else { self }
    }
}
