import Foundation

/// A validated English phrase and its supplied original-language alignment.
/// `range` is UTF-16, suitable for NSAttributedString/TextKit. The saved BSB
/// offsets use Unicode scalars instead, so they must never be used directly.
struct WordStudySpan: Identifiable {
    let id: Int
    let word: StudyWord
    let text: String
    let range: NSRange
}

enum WordStudyAlignment {
    /// Links only exact, non-overlapping supplied BSB alignments. A phrase may
    /// represent several English words; gaps stay readable, unlinked text.
    /// NLT has no publisher-supplied word alignment in the current data.
    static func spans(in text: String, words: [StudyWord], translation: ScriptureTranslation) -> [WordStudySpan] {
        guard translation == .bsb, !text.isEmpty else { return [] }

        let scalars = text.unicodeScalars
        let scalarIndices = Array(scalars.indices) + [scalars.endIndex]
        // Avoid placing links inside a combining-character or emoji sequence.
        let characterBoundaries = Set(text.indices).union([text.endIndex])
        var candidates: [WordStudySpan] = []
        for (index, word) in words.enumerated() {
            guard !word.ids.isEmpty, !word.g.isEmpty,
                  let start = word.start, let end = word.end,
                  start >= 0, start < end, end < scalarIndices.count else { continue }
            let lower = scalarIndices[start], upper = scalarIndices[end]
            guard characterBoundaries.contains(lower), characterBoundaries.contains(upper),
                  String(scalars[lower..<upper]) == word.g else { continue }
            candidates.append(WordStudySpan(id: index, word: word, text: word.g,
                                             range: NSRange(lower..<upper, in: text)))
        }
        candidates.sort {
            $0.range.location == $1.range.location ? $0.id < $1.id : $0.range.location < $1.range.location
        }

        // Conflicting spans are ambiguous: suppress every involved link instead
        // of silently choosing whichever record happened to appear first.
        var conflicts = Set<Int>()
        for index in candidates.indices {
            for other in candidates.indices where other > index {
                if candidates[other].range.location >= NSMaxRange(candidates[index].range) { break }
                conflicts.insert(index)
                conflicts.insert(other)
            }
        }
        return candidates.enumerated().compactMap { conflicts.contains($0.offset) ? nil : $0.element }
    }

    /// Resolves a character hit from TextKit. Unaligned punctuation and spaces
    /// return nil; a hit outside the text cannot fall back to a nearby word.
    static func span(atUTF16 offset: Int, in spans: [WordStudySpan]) -> WordStudySpan? {
        guard offset >= 0 else { return nil }
        return spans.first { NSLocationInRange(offset, $0.range) }
    }
}
