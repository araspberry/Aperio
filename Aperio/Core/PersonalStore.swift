import Foundation
import SwiftUI

struct Annotation: Codable, Identifiable {
    var id: String { passage.id }
    var passage: Passage; var note: String = ""; var color: String?; var bookmarked: Bool = false; var updated = Date()
}
struct Prayer: Codable, Identifiable {
    var id = UUID().uuidString; var title: String; var body: String; var answered = false; var updated = Date()
    /// Who or what the prayer is for: Myself, Family, Friends, Church, Work, Health, World.
    var focus: String?
    var created: Date?
    var answeredDate: Date?
    /// A few words about how God answered.
    var testimony: String?
    var prayedCount: Int?
    var lastPrayed: Date?
}
struct PersonalData: Codable {
    var schema = 1
    var name = ""
    var fontSize: Double = 23
    var passage = Passage(book:18,chapter:23)
    var annotations = [Annotation]()
    var prayers = [Prayer]()
    var journeyProgress = [String:Int]()
    var activeJourney: String?
    var quizScores = [String:Int]()
    var legacyImported = false
    var studySync: StudySyncState?
    /// Reading appearance: automatic, paper, sepia or night. Nil means paper.
    var appearance: String?
    /// True when Scripture is shown as running paragraphs instead of verse by verse.
    var paragraphLayout: Bool?
    /// Days (yyyy-MM-dd) the reader finished Begin today or marked as read.
    var rhythmDays: [String]?
    /// Reading plan progress by plan id.
    var planProgress: [String:PlanProgress]?
    /// The plan shown on Today.
    var activePlan: String?
    /// Days (yyyy-MM-dd) the daily quiz was finished.
    var quizDays: [String]?
    /// Chapters opened most recently, newest first (for the passage picker).
    var recentPassages: [Passage]?
    /// Chapters read to the end, as "book:chapter".
    var chaptersRead: [String]?
}
@MainActor final class PersonalStore: ObservableObject {
    @Published private(set) var data = PersonalData()
    @Published var error: String?
    private var url: URL
    private let directory: URL
    private(set) var accountID: String?
    private var writable = true
    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Aperio",isDirectory:true)
        self.directory = dir
        url = dir.appendingPathComponent("personal-v1.json")
        do {
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
            if FileManager.default.fileExists(atPath:url.path) { data = try JSONDecoder().decode(PersonalData.self,from:Data(contentsOf:url)) }
            if directory == nil, !data.legacyImported, let legacy = LegacyImport.locate() {
                let imported = try LegacyImport.read(url:legacy,into:data)
                try JSONEncoder().encode(imported).write(to:url,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
                data = imported
            }
        } catch { self.error = "Your saved data could not be opened. It has been kept intact. Please export a backup before making changes."; writable = false }
    }
    func update(_ change: (inout PersonalData)->Void) {
        guard writable else { error = "Saved data needs recovery before changes can be saved."; return }
        var next = data; change(&next)
        do {
            let bytes = try JSONEncoder().encode(next)
            try bytes.write(to:url,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
            data = next; error = nil
        } catch { self.error = "We couldn’t save that change. Please check your available storage and try again." }
    }
    func annotation(_ passage: Passage) -> Annotation { data.annotations.first { $0.id == passage.id } ?? Annotation(passage:passage) }
    func save(_ item: Annotation) {
        update { d in
            d.annotations.removeAll { $0.id == item.id }
            let retained = item.color != nil || item.bookmarked || !item.note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
            if retained { d.annotations.append(item) }
            if let index = d.studySync?.conflicts.firstIndex(where: { $0.id == item.id }) {
                d.studySync?.conflicts[index].device = retained ? item : nil
            }
        }
    }
    func activateAccount(_ id: String?) throws {
        guard writable else { throw CocoaError(.fileWriteUnknown) }
        if let id {
            guard id.hasPrefix("supabase:"), UUID(uuidString:String(id.dropFirst(9))) != nil else { throw CocoaError(.validationMissingMandatoryProperty) }
        }
        let safe = id.map { Data($0.utf8).base64EncodedString().replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"+",with:"-") }
        let target = directory.appendingPathComponent(safe.map { "account-"+$0+".json" } ?? "personal-v1.json")
        let next = FileManager.default.fileExists(atPath:target.path) ? try JSONDecoder().decode(PersonalData.self,from:Data(contentsOf:target)) : PersonalData()
        // Verify storage before exposing the account or enabling edits.
        try JSONEncoder().encode(next).write(to:target,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
        url = target; accountID = id; data = next; error = nil
    }
    func importDeviceStudy() throws {
        guard accountID != nil else { return }
        guard StudyMerge.pending(data).isEmpty, data.studySync?.conflicts.isEmpty != false else {
            throw StudyImportFailure.unfinishedSync
        }
        let guest = try JSONDecoder().decode(PersonalData.self,from:Data(contentsOf:directory.appendingPathComponent("personal-v1.json")))
        update { current in
            var state = current.studySync ?? StudySyncState()
            for item in guest.annotations {
                let existing = current.annotations.first { $0.id == item.id }
                if existing == nil { current.annotations.append(item) }
                else if !StudyMerge.same(existing,item) {
                    state.conflicts.removeAll { $0.id == item.id }
                    state.conflicts.append(StudyConflict(id:item.id,passage:item.passage,device:item,cloud:state.baseline[item.id]))
                }
            }
            current.studySync = state
        }
    }
    func resolveStudyConflict(_ id: String, useDevice: Bool) {
        update { current in
            guard let conflict = current.studySync?.conflicts.first(where: { $0.id == id }) else { return }
            current.annotations.removeAll { $0.id == id }
            if let chosen = useDevice ? conflict.device : conflict.cloud?.local { current.annotations.append(chosen) }
            current.studySync?.conflicts.removeAll { $0.id == id }
        }
    }
    func deleteCurrentAccount() throws {
        guard accountID != nil else { return }
        let previousURL = url
        let guestURL = directory.appendingPathComponent("personal-v1.json")
        let guest = FileManager.default.fileExists(atPath:guestURL.path) ? try JSONDecoder().decode(PersonalData.self,from:Data(contentsOf:guestURL)) : PersonalData()
        try JSONEncoder().encode(guest).write(to:guestURL,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication])
        try FileManager.default.removeItem(at:previousURL)
        url = guestURL; accountID = nil; data = guest; error = nil
    }
    func exportURL() throws -> URL {
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("Aperio-personal-backup.json")
        try JSONEncoder().encode(data).write(to:target,options:[.atomic,.completeFileProtectionUntilFirstUserAuthentication]); return target
    }
    func importBackup(_ target: URL) throws {
        let grant = target.startAccessingSecurityScopedResource(); defer { if grant { target.stopAccessingSecurityScopedResource() } }
        let backup = try JSONDecoder().decode(PersonalData.self,from:Data(contentsOf:target))
        guard backup.schema == 1, backup.annotations.allSatisfy({ (0..<66).contains($0.passage.book) && (1...150).contains($0.passage.chapter) && (1...176).contains($0.passage.verse) }) else { throw CocoaError(.coderReadCorrupt) }
        update { current in
            for item in backup.annotations where !current.annotations.contains(where: { $0.id == item.id }) { current.annotations.append(item) }
            for prayer in backup.prayers where !current.prayers.contains(where: { $0.id == prayer.id }) { current.prayers.append(prayer) }
        }
    }
}

enum StudyImportFailure: LocalizedError {
    case unfinishedSync
    var errorDescription: String? { "Sync your current notes and resolve any differences before importing earlier device notes. Both copies are preserved." }
}
