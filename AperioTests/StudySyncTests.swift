import XCTest
@testable import AperioCore

final class StudySyncTests: XCTestCase {
    let passage = Passage(book:18,chapter:23,verse:1)
    func remote(_ note:String, revision:String = "one") -> RemoteAnnotation { RemoteAnnotation(book:18,chapter:23,verse:1,color:nil,note:note,bookmarked:false,revision:revision,updated_at:"2026-11-25T00:00:00Z") }
    func change(_ value:RemoteAnnotation?, seq:Int = 1) -> StudyChange { StudyChange(sequence:seq,book:18,chapter:23,verse:1,payload:value) }
    func testCleanDeviceReceivesWebsiteNotesAndDeletions() {
        var data = PersonalData()
        StudyMerge.apply([change(remote("Website"))],to:&data)
        XCTAssertEqual(data.annotations.first?.note,"Website")
        XCTAssertTrue(StudyMerge.pending(data).isEmpty)
        StudyMerge.apply([change(nil,seq:2)],to:&data)
        XCTAssertTrue(data.annotations.isEmpty); XCTAssertTrue(StudyMerge.pending(data).isEmpty)
        XCTAssertEqual(data.studySync?.cursor,2)
    }
    func testConcurrentChangesPreserveBothAndBlockUpload() {
        var data = PersonalData(); StudyMerge.apply([change(remote("Original"))],to:&data)
        data.annotations[0].note = "Offline phone edit"
        StudyMerge.apply([change(remote("Website edit",revision:"two"),seq:2)],to:&data)
        XCTAssertEqual(data.annotations.first?.note,"Offline phone edit")
        XCTAssertEqual(data.studySync?.conflicts.first?.cloud?.note,"Website edit")
        XCTAssertEqual(data.studySync?.conflicts.first?.device?.note,"Offline phone edit")
        XCTAssertTrue(StudyMerge.pending(data).isEmpty)
    }
    func testOfflineDeleteCannotEraseNewWebsiteEdit() {
        var data = PersonalData(); StudyMerge.apply([change(remote("Original"))],to:&data)
        data.annotations = []
        StudyMerge.apply([change(remote("Changed elsewhere"),seq:2)],to:&data)
        XCTAssertEqual(data.studySync?.conflicts.count,1); XCTAssertTrue(StudyMerge.pending(data).isEmpty)
    }
    func testLostWriteResponseIsRecoveredWithoutDuplicatingOrConflicting() {
        var data = PersonalData(); StudyMerge.apply([change(remote("Original"))],to:&data)
        data.annotations[0].note = "Phone edit"
        XCTAssertEqual(StudyMerge.pending(data).count,1)
        StudyMerge.apply([change(remote("Phone edit",revision:"two"),seq:2)],to:&data)
        XCTAssertTrue(StudyMerge.pending(data).isEmpty); XCTAssertTrue(data.studySync!.conflicts.isEmpty)
    }
    @MainActor func testAccountFilesKeepGuestAndOtherAccountStudySeparate() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory) }
        let store = PersonalStore(directory:directory)
        store.save(Annotation(passage:passage,note:"Guest note"))
        try store.activateAccount("supabase:11111111-1111-4111-8111-111111111111")
        XCTAssertTrue(store.data.annotations.isEmpty)
        try store.importDeviceStudy(); XCTAssertEqual(store.data.annotations.first?.note,"Guest note")
        store.save(Annotation(passage:passage,note:"Account A"))
        try store.activateAccount("supabase:22222222-2222-4222-8222-222222222222")
        XCTAssertTrue(store.data.annotations.isEmpty)
        try store.activateAccount(nil); XCTAssertEqual(store.data.annotations.first?.note,"Guest note")
        try store.activateAccount("supabase:11111111-1111-4111-8111-111111111111")
        XCTAssertEqual(store.data.annotations.first?.note,"Account A")
    }
    func testServerWhitespaceNormalizationDoesNotKeepNotePending() {
        var data = PersonalData()
        data.annotations = [Annotation(passage:passage,note:"  A note\n\nWith paragraphs.\n")]
        StudyMerge.apply([change(remote("A note\n\nWith paragraphs."))],to:&data)
        XCTAssertTrue(StudyMerge.pending(data).isEmpty)
        XCTAssertTrue(data.studySync!.conflicts.isEmpty)
        XCTAssertEqual(data.annotations.first?.note,"A note\n\nWith paragraphs.")
    }
    @MainActor func testImportCannotDiscardUnsyncedAccountNote() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory) }
        let store = PersonalStore(directory:directory)
        store.save(Annotation(passage:passage,note:"Earlier device note"))
        try store.activateAccount("supabase:11111111-1111-4111-8111-111111111111")
        store.save(Annotation(passage:passage,note:"Unsynced account note"))
        XCTAssertThrowsError(try store.importDeviceStudy())
        XCTAssertEqual(store.data.annotations.first?.note,"Unsynced account note")
        try store.activateAccount(nil)
        XCTAssertEqual(store.data.annotations.first?.note,"Earlier device note")
    }
    @MainActor func testInvalidAccountIdentifierCannotSwitchFiles() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory) }
        let store = PersonalStore(directory:directory)
        store.save(Annotation(passage:passage,note:"Preserved"))
        XCTAssertThrowsError(try store.activateAccount("supabase:invalid"))
        XCTAssertNil(store.accountID)
        XCTAssertEqual(store.data.annotations.first?.note,"Preserved")
    }

    @MainActor func testDeletingAnAccountPreservesSeparateGuestStudy() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:directory) }
        let store = PersonalStore(directory:directory)
        store.save(Annotation(passage:passage,note:"Guest kept"))
        let id = "supabase:11111111-1111-4111-8111-111111111111"
        try store.activateAccount(id)
        store.save(Annotation(passage:passage,note:"Account removed"))
        try store.deleteCurrentAccount()
        XCTAssertNil(store.accountID)
        XCTAssertEqual(store.data.annotations.first?.note,"Guest kept")
        try store.activateAccount(id)
        XCTAssertTrue(store.data.annotations.isEmpty)
    }

}
