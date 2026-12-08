import Foundation
import CryptoKit

/// Google sign-in straight with Google, using the app's own iOS client ID.
///
/// Google's page then says "Sign in to continue to Aperio" (the app name on the
/// Google Cloud consent screen) instead of the account service's address. The ID
/// token Google returns is handed to Supabase, which signs the person in.
/// iOS clients need no secret: the code is protected with PKCE.
struct GoogleNativeSignIn {
    let clientID: String

    /// The client ID from Info.plist ("AperioGoogleClientID"), when one is filled in.
    init?(clientID raw: String?) {
        guard let value = raw?.trimmingCharacters(in:.whitespacesAndNewlines),
              value.hasSuffix(".apps.googleusercontent.com"),
              value.dropLast(".apps.googleusercontent.com".count).allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else { return nil }
        clientID = value
    }
    init?(bundle: Bundle = .main) { self.init(clientID:bundle.object(forInfoDictionaryKey:"AperioGoogleClientID") as? String) }

    /// com.googleusercontent.apps.<id>, the reversed client ID Google sends the code back to.
    var callbackScheme: String { "com.googleusercontent.apps." + clientID.replacingOccurrences(of:".apps.googleusercontent.com",with:"") }
    var redirectURI: String { callbackScheme + ":/oauthredirect" }

    static func sha256(_ text: String) -> String { SHA256.hash(data:Data(text.utf8)).map { String(format:"%02x",$0) }.joined() }
    static func challenge(_ verifier: String) -> String {
        Data(SHA256.hash(data:Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of:"+",with:"-").replacingOccurrences(of:"/",with:"_").replacingOccurrences(of:"=",with:"")
    }

    /// Google's account page. The nonce goes to Google hashed; Supabase gets the raw one.
    func authorizationURL(verifier: String, state: String, nonce: String) -> URL {
        var url = URLComponents(string:"https://accounts.google.com/o/oauth2/v2/auth")!
        url.queryItems = [
            URLQueryItem(name:"client_id",value:clientID),
            URLQueryItem(name:"redirect_uri",value:redirectURI),
            URLQueryItem(name:"response_type",value:"code"),
            URLQueryItem(name:"scope",value:"openid email profile"),
            URLQueryItem(name:"code_challenge",value:Self.challenge(verifier)),
            URLQueryItem(name:"code_challenge_method",value:"S256"),
            URLQueryItem(name:"state",value:state),
            URLQueryItem(name:"nonce",value:Self.sha256(nonce)),
            URLQueryItem(name:"prompt",value:"select_account")
        ]
        return url.url!
    }

    /// The authorization code from Google's redirect, after checking it is ours.
    func code(from callback: URL, state: String) throws -> String {
        guard callback.scheme == callbackScheme,
              let query = URLComponents(url:callback,resolvingAgainstBaseURL:false)?.queryItems,
              !query.contains(where: { $0.name == "error" }),
              query.first(where: { $0.name == "state" })?.value == state,
              let code = query.first(where: { $0.name == "code" })?.value, !code.isEmpty
        else { throw AccountFailure(message:"Sign-in was cancelled or could not be completed.") }
        return code
    }

    struct Tokens: Decodable { var id_token: String; var access_token: String }

    func tokenRequest(code: String, verifier: String) -> URLRequest {
        var request = URLRequest(url:URL(string:"https://oauth2.googleapis.com/token")!)
        request.httpMethod = "POST"; request.timeoutInterval = 20
        request.setValue("application/x-www-form-urlencoded",forHTTPHeaderField:"Content-Type")
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name:"grant_type",value:"authorization_code"),
            URLQueryItem(name:"code",value:code),
            URLQueryItem(name:"client_id",value:clientID),
            URLQueryItem(name:"redirect_uri",value:redirectURI),
            URLQueryItem(name:"code_verifier",value:verifier)
        ]
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of:"+",with:"%2B").data(using:.utf8)
        return request
    }

    func exchange(code: String, verifier: String, session: URLSession = .shared) async throws -> Tokens {
        let (bytes,response) = try await session.data(for:tokenRequest(code:code,verifier:verifier))
        guard let status = (response as? HTTPURLResponse)?.statusCode,(200..<300).contains(status),
              let tokens = try? JSONDecoder().decode(Tokens.self,from:bytes) else { throw AccountFailure(message:"Google sign-in could not be completed. Please try again.") }
        return tokens
    }
}
