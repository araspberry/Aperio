import Foundation

struct RemoteAnnotation: Codable, Equatable {
    var book: Int; var chapter: Int; var verse: Int
    var color: String?; var note: String; var bookmarked: Bool
    var revision: String; var updated_at: String
    var id: String { passage.id }
    var passage: Passage { Passage(book:book,chapter:chapter,verse:verse) }
    var local: Annotation { Annotation(passage:passage,note:note,color:color,bookmarked:bookmarked) }
}
struct StudyChange: Decodable {
    var sequence: Int; var book: Int; var chapter: Int; var verse: Int; var payload: RemoteAnnotation?
    var id: String { "\(book):\(chapter):\(verse)" }
}
struct StudyChangePage: Decodable { var changes: [StudyChange]; var cursor: Int; var hasMore: Bool }
struct StudyConflict: Codable, Identifiable {
    var id: String
    var passage: Passage
    var device: Annotation?
    var cloud: RemoteAnnotation?
}
struct StudySyncState: Codable {
    var cursor = 0
    var baseline: [String:RemoteAnnotation] = [:]
    var conflicts: [StudyConflict] = []
    var lastSynced: Date?
}
enum StudyMerge {
    static func same(_ a: Annotation?, _ b: Annotation?) -> Bool {
        let normalized: (Annotation?) -> String = { $0?.note.trimmingCharacters(in:.whitespacesAndNewlines) ?? "" }
        let empty: (Annotation?) -> Bool = { normalized($0).isEmpty && $0?.color == nil && $0?.bookmarked != true }
        if empty(a) && empty(b) { return true }
        return normalized(a) == normalized(b) && a?.color == b?.color && a?.bookmarked == b?.bookmarked
    }
    static func apply(_ changes: [StudyChange], to data: inout PersonalData) {
        var state = data.studySync ?? StudySyncState()
        for change in changes {
            let before = state.baseline[change.id]
            let device = data.annotations.first { $0.id == change.id }
            let remote = change.payload
            let localChanged = !same(device,before?.local)
            let cloudChanged = !same(remote?.local,before?.local)
            if localChanged && cloudChanged && !same(device,remote?.local) {
                // Preserve both versions until the reader chooses. No automatic
                // concatenation, last-write-wins, or deletion of their draft.
                state.conflicts.removeAll { $0.id == change.id }
                state.conflicts.append(StudyConflict(id:change.id,passage:Passage(book:change.book,chapter:change.chapter,verse:change.verse),device:device,cloud:remote))
            } else if !localChanged || same(device,remote?.local) {
                data.annotations.removeAll { $0.id == change.id }
                if let remote { data.annotations.append(remote.local) }
                state.conflicts.removeAll { $0.id == change.id }
            }
            state.baseline[change.id] = remote
            state.cursor = max(state.cursor,change.sequence)
        }
        data.studySync = state
    }
    static func pending(_ data: PersonalData) -> [Passage] {
        let state = data.studySync ?? StudySyncState()
        let local = Dictionary(data.annotations.map { ($0.id,$0) },uniquingKeysWith:{ _,last in last })
        return Set(local.keys).union(state.baseline.keys).sorted().compactMap { id in
            guard !state.conflicts.contains(where: { $0.id == id }), !same(local[id],state.baseline[id]?.local) else { return nil }
            return local[id]?.passage ?? state.baseline[id]?.passage
        }
    }
}
