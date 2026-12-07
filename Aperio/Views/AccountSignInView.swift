import SwiftUI
import AuthenticationServices
import CryptoKit

@MainActor final class AccountBrowser: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow) ?? ASPresentationAnchor()
    }
    func open(_ url: URL, callbackScheme: String = "aperio") async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            session = ASWebAuthenticationSession(url:url,callbackURLScheme:callbackScheme) { [weak self] url,error in
                Task { @MainActor in self?.session = nil }
                if let url { continuation.resume(returning:url) }
                else { continuation.resume(throwing:error ?? AccountFailure(message:"Sign-in was cancelled.")) }
            }
            session?.presentationContextProvider = self
            session?.prefersEphemeralWebBrowserSession = true
            if session?.start() != true { session = nil; continuation.resume(throwing:AccountFailure(message:"The sign-in window could not open.")) }
        }
    }
}

struct AccountSignInView: View {
    let library: ContentLibrary
    @EnvironmentObject var account: AccountStore
    @EnvironmentObject var personal: PersonalStore
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var browser = AccountBrowser()
    @State private var nonce: String?
    @State private var signingIn = false
    @State private var importing = false
    @State private var signingOut = false
    @State private var deleting = false
    @State private var checkingAvailability = false
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Eyebrow(text:account.signedIn ? "Your Aperio account" : "A quiet place to return")
            Text(account.signedIn ? "Your study, together." : "Your study,\nwherever you are.").font(Theme.serif(34)).fixedSize(horizontal:false,vertical:true).accessibilityAddTraits(.isHeader)
            if account.signedIn {
                Text(account.email ?? "Your Aperio account").font(.subheadline)
                Text("Your notes, highlights, and bookmarks sync with the website when connected. Offline changes stay on this device until they sync.").font(.subheadline).foregroundStyle(Theme.muted)
                Button { Task { await account.sync() } } label: { Label(account.busy ? "Syncing…" : "Sync now",systemImage:"arrow.triangle.2.circlepath") }.disabled(account.busy)
                Button("Import this device’s earlier notes") { importing = true }.disabled(account.busy)
                ForEach(personal.data.studySync?.conflicts ?? []) { conflict in
                    VStack(alignment:.leading,spacing:10) {
                        Text(library.name(conflict.passage,verse:true)).font(.headline)
                        Text("Device version").font(.caption.weight(.bold))
                        Text(conflict.device?.note ?? "Removed on this device.")
                        Text("Website version").font(.caption.weight(.bold))
                        Text(conflict.cloud?.note ?? "Removed from your account.")
                        Button("Keep device version") { personal.resolveStudyConflict(conflict.id,useDevice:true) }
                        Button("Keep website version") { personal.resolveStudyConflict(conflict.id,useDevice:false) }
                    }.font(.subheadline).padding(16).background(Theme.card,in:RoundedRectangle(cornerRadius:14))
                }
                Button("Sign out") { signingOut = true }
                Button("Delete Aperio account",role:.destructive) { deleting = true }.disabled(account.busy)
            } else {
                Text("Keep your notes and highlights together, on the app and the web. Use the same sign-in in both places.").font(.body).foregroundStyle(Theme.muted).lineSpacing(4)
                if account.configuration?.enabled == true {
                    SignInWithAppleButton(.continue) { request in
                        do {
                            let value = try account.randomVerifier(); nonce = value
                            request.requestedScopes = [.fullName,.email]
                            request.nonce = SHA256.hash(data:Data(value.utf8)).map { String(format:"%02x",$0) }.joined()
                        } catch { account.message = error.localizedDescription }
                    } onCompletion: { result in
                        guard let nonce else { account.message = "Please start sign-in again."; return }
                        self.nonce = nil
                        switch result {
                        case .success(let authorization):
                            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential, let bytes = credential.identityToken, let token = String(data:bytes,encoding:.utf8), let codeBytes = credential.authorizationCode, let code = String(data:codeBytes,encoding:.utf8) else { account.message = "Apple sign-in could not be verified."; return }
                            signingIn = true
                            Task { defer { signingIn = false }; do { try await account.finishApple(token:token,nonce:nonce,code:code) } catch { account.message = error.localizedDescription } }
                        case .failure(let error):
                            if (error as? ASAuthorizationError)?.code != .canceled { account.message = "Apple sign-in could not finish. Please try again." }
                        }
                    }.signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black).frame(height:52).clipShape(RoundedRectangle(cornerRadius:10)).disabled(signingIn).accessibilityIdentifier("account.apple")
                    Button {
                        signingIn = true
                        Task {
                            defer { signingIn = false }
                            do {
                                let verifier = try account.randomVerifier()
                                if let google = account.googleNative {
                                    // Straight to Google, which shows Aperio's name.
                                    let state = try account.randomVerifier(), nonce = try account.randomVerifier()
                                    let callback = try await browser.open(google.authorizationURL(verifier:verifier,state:state,nonce:nonce),callbackScheme:google.callbackScheme)
                                    try await account.finishGoogleNative(google,callback:callback,verifier:verifier,state:state,nonce:nonce)
                                } else {
                                    let callback = try await browser.open(account.googleURL(verifier:verifier))
                                    try await account.finishGoogle(callback,verifier:verifier)
                                }
                            } catch { if (error as? ASWebAuthenticationSessionError)?.code != .canceledLogin { account.message = error.localizedDescription } }
                        }
                    } label: {
                        HStack(spacing:12) {
                            Image("GoogleSignIn").resizable().scaledToFit().frame(width:20,height:20).accessibilityHidden(true)
                            Text("Continue with Google").font(.system(.body).weight(.medium))
                        }.frame(maxWidth:.infinity,minHeight:52).foregroundStyle(Color(hex:0x1F1F1F))
                            .background(.white,in:RoundedRectangle(cornerRadius:10))
                            .overlay(RoundedRectangle(cornerRadius:10).stroke(Color(hex:0x747775),lineWidth:1))
                    }.buttonStyle(.plain).disabled(signingIn).opacity(signingIn ? 0.6 : 1).accessibilityIdentifier("account.google")
                    if signingIn { ProgressView("Completing sign-in…").font(.subheadline).frame(maxWidth:.infinity).accessibilityIdentifier("account.signingIn") }
                    Label("Your study, saved to your account.",systemImage:"lock").font(.caption).foregroundStyle(Theme.muted).frame(maxWidth:.infinity).padding(.top,2)
                    Text("Your earlier device notes are kept separately. After signing in, you can choose to bring them into your account.").font(.footnote).foregroundStyle(Theme.muted).lineSpacing(3).padding(.top,8)
                } else {
                    Text("Connect to the internet to sign in. You can keep reading and saving study on this device.").font(.subheadline).foregroundStyle(Theme.muted)
                    Button {
                        checkingAvailability = true
                        Task { await account.prepare(); checkingAvailability = false }
                    } label: { Text(checkingAvailability ? "Checking…" : "Try again").frame(minHeight:44) }.disabled(checkingAvailability)
                }
            }
            if let message = account.message { Text(message).font(.footnote).foregroundStyle(Theme.muted).accessibilityIdentifier("account.syncStatus") }
            Link("Privacy policy",destination:URL(string:"https://aperiobible.com/#privacy")!).font(.footnote).frame(minHeight:44).padding(.top,4)
        }
        .confirmationDialog("Import earlier device study?",isPresented:$importing,titleVisibility:.visible) {
            Button("Import notes, highlights, and bookmarks") { account.importDeviceStudy() }
        } message: { Text("The original device copy is preserved. If a verse already has different notes, you can compare both versions before choosing.") }
        .confirmationDialog("Permanently delete your Aperio account?",isPresented:$deleting,titleVisibility:.visible) {
            Button("Delete account and synced study",role:.destructive) { Task { do { try await account.deleteAccount() } catch { account.message = error.localizedDescription } } }
        } message: { Text("This removes your account and its saved notes, highlights, bookmarks, prayers, and reading activity from the website. It also removes this account’s study from this device. Your separate local study and exported backups are kept. This cannot be undone.") }
        .confirmationDialog("Sign out of this account?",isPresented:$signingOut,titleVisibility:.visible) {
            Button("Sign out",role:.destructive) { do { try account.signOut() } catch { account.message = error.localizedDescription } }
        } message: { Text("Your account’s offline edits remain saved separately for your next sign-in. This device will return to its local study.") }
    }
}
