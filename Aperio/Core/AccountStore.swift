import Foundation
import Security
import CryptoKit
import Combine

struct AccountConfiguration: Decodable {
    var enabled: Bool
    var url: String?
    var publishableKey: String?
}
struct AccountSession: Codable {
    struct User: Codable { var id: String; var email: String? }
    var access_token: String; var refresh_token: String; var expires_in: Double
    var user: User
    var savedAt: Date?
    var expires: Date { (savedAt ?? .distantPast).addingTimeInterval(expires_in) }
}
struct AccountFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
enum AccountKeychain {
    static let service = "com.aperio.bible.account"
    static func read() throws -> AccountSession? {
        var value: CFTypeRef?
        let status = SecItemCopyMatching([kSecClass:kSecClassGenericPassword,kSecAttrService:service,kSecAttrAccount:"session",kSecReturnData:true,kSecMatchLimit:kSecMatchLimitOne] as CFDictionary,&value)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let bytes = value as? Data else { throw AccountFailure(message:"Your secure sign-in could not be opened. Please unlock your device and try again.") }
        return try JSONDecoder().decode(AccountSession.self,from:bytes)
    }
    static func save(_ session: AccountSession) throws {
        let query: [CFString:Any] = [kSecClass:kSecClassGenericPassword,kSecAttrService:service,kSecAttrAccount:"session"]
        let bytes = try JSONEncoder().encode(session)
        let updated = SecItemUpdate(query as CFDictionary,[kSecValueData:bytes] as CFDictionary)
        if updated == errSecItemNotFound {
            var insert = query; insert[kSecValueData] = bytes; insert[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            guard SecItemAdd(insert as CFDictionary,nil) == errSecSuccess else { throw AccountFailure(message:"Your sign-in could not be saved securely.") }; return
        }
        guard updated == errSecSuccess else { throw AccountFailure(message:"Your sign-in could not be saved securely.") }
    }
    static func clear() throws {
        let status = SecItemDelete([kSecClass:kSecClassGenericPassword,kSecAttrService:service,kSecAttrAccount:"session"] as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw AccountFailure(message:"Sign-out could not finish. Please try again.") }
    }
}

@MainActor final class AccountStore: ObservableObject {
    @Published private(set) var configuration: AccountConfiguration?
    @Published private(set) var email: String?
    @Published private(set) var signedIn = false
    @Published private(set) var busy = false
    @Published var message: String?
    private let personal: PersonalStore
    private var session: AccountSession?
    private var refreshTask: Task<AccountSession,Error>?
    private var syncTask: Task<Void,Never>?
    private var observation: AnyCancellable?
    private var applyingRemote = false
    private var syncAgain = false
    private var epoch = UUID()
    private let testing: Bool
    private let baseURL = URL(string:"https://aperiobible.com")!
    init(personal: PersonalStore, testing: Bool = false) {
        self.personal = personal; self.testing = testing
        if !testing {
            do {
                session = try AccountKeychain.read()
                if let session {
                    try personal.activateAccount("supabase:"+session.user.id)
                    signedIn = true; email = session.user.email
                }
            } catch { message = "Your saved sign-in could not be opened. Your device study has been preserved."; session = nil }
        }
        observation = personal.$data.dropFirst().sink { [weak self] _ in
            guard let self, self.signedIn, !self.applyingRemote else { return }
            self.scheduleSync()
        }
    }
    func prepare() async {
        guard !testing else { return }
        do {
            var request = URLRequest(url:baseURL.appendingPathComponent("api/auth/config")); request.cachePolicy = .reloadIgnoringLocalCacheData; request.timeoutInterval = 15
            let (bytes,response) = try await URLSession.shared.data(for:request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw AccountFailure(message:"Sign-in is temporarily unavailable.") }
            configuration = try JSONDecoder().decode(AccountConfiguration.self,from:bytes)
            if signedIn { await sync() }
        } catch { message = "Account services could not be reached. Your saved device study remains available." }
    }
    func randomVerifier() throws -> String {
        var bytes = [UInt8](repeating:0,count:32)
        guard SecRandomCopyBytes(kSecRandomDefault,bytes.count,&bytes) == errSecSuccess else { throw AccountFailure(message:"Secure sign-in could not start.") }
        return Data(bytes).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }
    func googleURL(verifier: String) throws -> URL {
        let config = try checkedConfiguration()
        let challenge = Data(SHA256.hash(data:Data(verifier.utf8))).base64EncodedString().replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
        var url = URLComponents(string:config.url!+"/auth/v1/authorize")!
        url.queryItems = [URLQueryItem(name:"provider",value:"google"),URLQueryItem(name:"redirect_to",value:"aperio://auth-callback"),URLQueryItem(name:"code_challenge",value:challenge),URLQueryItem(name:"code_challenge_method",value:"s256"),URLQueryItem(name:"prompt",value:"select_account")]
        return url.url!
    }
    func finishGoogle(_ callback: URL, verifier: String) async throws {
        guard callback.scheme == "aperio", callback.host == "auth-callback", callback.path.isEmpty,
              let query = URLComponents(url:callback,resolvingAgainstBaseURL:false)?.queryItems,
              !query.contains(where: { $0.name == "error" }), let code = query.first(where: { $0.name == "code" })?.value else { throw AccountFailure(message:"Sign-in was cancelled or could not be completed.") }
        let next: AccountSession = try await authRequest("token?grant_type=pkce",body:["auth_code":code,"code_verifier":verifier])
        try await establish(next)
    }
    /// Google's own page with Aperio's name, when an iOS client ID is set in Info.plist.
    let googleNative = GoogleNativeSignIn()
    func finishGoogleNative(_ google: GoogleNativeSignIn, callback: URL, verifier: String, state: String, nonce: String) async throws {
        _ = try checkedConfiguration()
        let code = try google.code(from:callback,state:state)
        let tokens = try await google.exchange(code:code,verifier:verifier)
        let next: AccountSession = try await authRequest("token?grant_type=id_token",body:["provider":"google","id_token":tokens.id_token,"access_token":tokens.access_token,"nonce":nonce])
        try await establish(next)
    }
    func finishApple(token: String, nonce: String, code: String) async throws {
        let next: AccountSession = try await authRequest("token?grant_type=id_token",body:["provider":"apple","id_token":token,"nonce":nonce])
        struct Saved: Decodable { var ok: Bool }
        let _: Saved = try await api("account/apple-credential",token:next.access_token,body:JSONEncoder().encode(["client":"native","code":code]),method:"POST")
        try await establish(next)
    }
    private func checkedConfiguration() throws -> AccountConfiguration {
        guard let c = configuration, c.enabled, let value = c.url, let url = URL(string:value), url.scheme == "https", url.host?.hasSuffix(".supabase.co") == true, c.publishableKey?.isEmpty == false else { throw AccountFailure(message:"Apple and Google sign-in are not available yet. Your study is still saved on this device.") }
        return c
    }
    private func authRequest<T:Decodable>(_ path: String, body: [String:String]) async throws -> T {
        let c = try checkedConfiguration()
        var request = URLRequest(url:URL(string:c.url!+"/auth/v1/"+path)!); request.httpMethod = "POST"; request.timeoutInterval = 20
        request.setValue(c.publishableKey!,forHTTPHeaderField:"apikey"); request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (bytes,response) = try await URLSession.shared.data(for:request)
        guard let status = (response as? HTTPURLResponse)?.statusCode,(200..<300).contains(status) else { throw AccountFailure(message:"Sign-in could not be completed. Please try again.") }
        return try JSONDecoder().decode(T.self,from:bytes)
    }
    private func establish(_ value: AccountSession) async throws {
        var next = value; next.savedAt = Date()
        guard UUID(uuidString:next.user.id) != nil else { throw AccountFailure(message:"The account could not be verified.") }
        // Verify the shared API before switching any personal files.
        struct Identity: Decodable { var accountId: String }
        let identity: Identity = try await api("account",token:next.access_token)
        guard identity.accountId == "supabase:"+next.user.id else { throw AccountFailure(message:"This account needs a website migration before it can be opened on this device.") }
        let oldID = personal.accountID
        try personal.activateAccount(identity.accountId)
        do { try AccountKeychain.save(next) } catch { try? personal.activateAccount(oldID); throw error }
        epoch = UUID(); session = next; email = next.user.email; signedIn = true; message = nil
        await sync()
    }
    private func accessToken() async throws -> String {
        guard let session else { throw AccountFailure(message:"Please sign in to sync your study.") }
        if session.expires.timeIntervalSinceNow > 90 { return session.access_token }
        if let refreshTask { return try await refreshTask.value.access_token }
        let owner = epoch
        let task = Task { () throws -> AccountSession in
            var next: AccountSession = try await authRequest("token?grant_type=refresh_token",body:["refresh_token":session.refresh_token])
            guard owner == epoch, next.user.id == session.user.id else { throw CancellationError() }
            next.savedAt = Date(); try AccountKeychain.save(next); self.session = next; return next
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value.access_token
    }
    private func api<T:Decodable>(_ path: String, token: String, body: Data? = nil, method: String? = nil) async throws -> T {
        var request = URLRequest(url:URL(string:"/api/"+path,relativeTo:baseURL)!.absoluteURL)
        request.httpMethod = method ?? (body == nil ? "GET" : "PUT"); request.httpBody = body; request.timeoutInterval = 25; request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")
        if body != nil { request.setValue("application/json",forHTTPHeaderField:"Content-Type") }
        let (bytes,response) = try await URLSession.shared.data(for:request)
        guard let status = (response as? HTTPURLResponse)?.statusCode else { throw AccountFailure(message:"Sync could not connect.") }
        if status == 409 { throw AccountFailure(message:"This note changed on another device. Sync again to compare both versions.") }
        guard (200..<300).contains(status) else { throw AccountFailure(message:status == 401 ? "Please sign in again. Your unsynced changes are kept on this device." : "Sync could not finish. Your changes are kept on this device.") }
        return try JSONDecoder().decode(T.self,from:bytes)
    }
    func scheduleSync() {
        if busy { syncAgain = true; return }
        syncTask?.cancel()
        syncTask = Task { [weak self] in
            try? await Task.sleep(for:.seconds(2))
            guard !Task.isCancelled else { return }; await self?.sync()
        }
    }
    func sync() async {
        guard signedIn, configuration?.enabled == true else { return }
        guard !busy else { syncAgain = true; return }
        busy = true
        defer {
            busy = false
            if syncAgain { syncAgain = false; scheduleSync() }
        }
        let owner = epoch
        do {
            let token = try await accessToken()
            var more = true
            while more {
                try Task.checkCancellation()
                let page: StudyChangePage = try await api("sync/changes?after=\(personal.data.studySync?.cursor ?? 0)",token:token)
                guard owner == epoch else { return }
                applyingRemote = true
                personal.update { StudyMerge.apply(page.changes,to:&$0) }
                applyingRemote = false
                if let error = personal.error { throw AccountFailure(message:error) }
                more = page.hasMore
            }
            for passage in StudyMerge.pending(personal.data) {
                try Task.checkCancellation()
                guard owner == epoch else { return }
                let item = personal.data.annotations.first { $0.id == passage.id }
                let baseline = personal.data.studySync?.baseline[passage.id]
                var body: [String:Any] = ["book":passage.book,"chapter":passage.chapter,"verse":passage.verse,"note":item?.note ?? "","bookmarked":item?.bookmarked ?? false,"color":item?.color as Any? ?? NSNull(),"revision":baseline?.revision as Any? ?? NSNull()]
                // Website tags/topic are omitted and preserved by the server.
                if body["color"] == nil { body["color"] = NSNull() }
                struct Result: Decodable { var annotation: RemoteAnnotation? }
                let result: Result = try await api("annotation",token:token,body:JSONSerialization.data(withJSONObject:body))
                guard owner == epoch else { return }
                applyingRemote = true
                personal.update { data in
                    if data.studySync == nil { data.studySync = StudySyncState() }
                    data.studySync?.baseline[passage.id] = result.annotation
                    // An edit made while this request was in flight stays pending.
                }
                applyingRemote = false
                if let error = personal.error { throw AccountFailure(message:error) }
            }
            applyingRemote = true
            personal.update { if $0.studySync == nil { $0.studySync = StudySyncState() }; $0.studySync?.lastSynced = Date() }
            applyingRemote = false
            message = personal.data.studySync?.conflicts.isEmpty == false ? "Some notes changed in both places. Review both versions below." : "Notes, highlights, and bookmarks are synced."
        } catch is CancellationError { }
        catch { if owner == epoch { message = error.localizedDescription } }
    }
    func importDeviceStudy() {
        do { try personal.importDeviceStudy(); scheduleSync() } catch { message = (error as? StudyImportFailure)?.localizedDescription ?? "Your device study could not be imported. The original is unchanged." }
    }
    func deleteAccount() async throws {
        guard !busy else { throw AccountFailure(message:"Wait for syncing to finish, then try deleting your account again.") }
        busy = true; defer { busy = false }
        let token = try await accessToken()
        struct Result: Decodable { var ok: Bool; var appleRevocationNeeded: Bool }
        let result: Result = try await api("account",token:token,body:JSONEncoder().encode(["confirmation":"DELETE"]),method:"DELETE")
        guard result.ok else { throw AccountFailure(message:"Account deletion did not finish. Please try again.") }
        var cleanupFailed = false
        do { try personal.deleteCurrentAccount() } catch { cleanupFailed = true }
        try signOut()
        message = cleanupFailed ? "Your online account was deleted and you are signed out. The saved account copy on this device could not be removed. Contact support for help clearing it; your separate local study is preserved." : result.appleRevocationNeeded ? "Your Aperio account was deleted. For an older Apple connection, also remove Aperio under Apple Account → Sign-In & Security → Sign in with Apple." : "Your Aperio account and synced study were deleted. Your separate local study is preserved."
    }
    func signOut() throws {
        // The separate account file retains offline edits for the next sign-in.
        let oldID = personal.accountID
        try personal.activateAccount(nil)
        do { try AccountKeychain.clear() } catch { try? personal.activateAccount(oldID); throw error }
        epoch = UUID(); syncTask?.cancel(); refreshTask?.cancel(); session = nil; signedIn = false; email = nil; message = nil
    }
}
