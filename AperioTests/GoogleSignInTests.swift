import XCTest
@testable import AperioCore

final class GoogleSignInTests: XCTestCase {
    let id = "1234567890-abcdefg.apps.googleusercontent.com"

    func testOnlyARealClientIDTurnsItOn() {
        XCTAssertNil(GoogleNativeSignIn(clientID:nil))
        XCTAssertNil(GoogleNativeSignIn(clientID:""))
        XCTAssertNil(GoogleNativeSignIn(clientID:"  "))
        XCTAssertNil(GoogleNativeSignIn(clientID:"not-a-client-id"))
        XCTAssertNil(GoogleNativeSignIn(clientID:"evil/../x.apps.googleusercontent.com"))
        XCTAssertEqual(GoogleNativeSignIn(clientID:" \(id)\n")?.clientID,id)
    }

    func testRedirectUsesTheReversedClientID() {
        let google = GoogleNativeSignIn(clientID:id)!
        XCTAssertEqual(google.callbackScheme,"com.googleusercontent.apps.1234567890-abcdefg")
        XCTAssertEqual(google.redirectURI,"com.googleusercontent.apps.1234567890-abcdefg:/oauthredirect")
    }

    func testAuthorizationURLAsksGoogleForAnIDTokenWithPKCE() {
        let google = GoogleNativeSignIn(clientID:id)!
        let url = google.authorizationURL(verifier:"verifier",state:"state-1",nonce:"raw-nonce")
        XCTAssertEqual(url.host,"accounts.google.com")
        let q = Dictionary(uniqueKeysWithValues:URLComponents(url:url,resolvingAgainstBaseURL:false)!.queryItems!.map { ($0.name,$0.value ?? "") })
        XCTAssertEqual(q["client_id"],id)
        XCTAssertEqual(q["response_type"],"code")
        XCTAssertEqual(q["scope"],"openid email profile")
        XCTAssertEqual(q["code_challenge_method"],"S256")
        XCTAssertEqual(q["code_challenge"],GoogleNativeSignIn.challenge("verifier"))
        XCTAssertEqual(q["state"],"state-1")
        // Google gets the hashed nonce; Supabase later checks the raw one against it.
        XCTAssertEqual(q["nonce"],GoogleNativeSignIn.sha256("raw-nonce"))
        XCTAssertNotEqual(q["nonce"],"raw-nonce")
    }

    func testCallbackMustMatchSchemeAndState() throws {
        let google = GoogleNativeSignIn(clientID:id)!
        let good = URL(string:"com.googleusercontent.apps.1234567890-abcdefg:/oauthredirect?state=s&code=4/abc")!
        XCTAssertEqual(try google.code(from:good,state:"s"),"4/abc")
        XCTAssertThrowsError(try google.code(from:good,state:"other"))
        XCTAssertThrowsError(try google.code(from:URL(string:"aperio://auth-callback?state=s&code=x")!,state:"s"))
        XCTAssertThrowsError(try google.code(from:URL(string:"com.googleusercontent.apps.1234567890-abcdefg:/oauthredirect?state=s&error=access_denied")!,state:"s"))
    }

    func testTokenRequestSendsTheVerifierAndNoSecret() throws {
        let google = GoogleNativeSignIn(clientID:id)!
        let request = google.tokenRequest(code:"4/a+b",verifier:"v")
        XCTAssertEqual(request.url?.absoluteString,"https://oauth2.googleapis.com/token")
        XCTAssertEqual(request.httpMethod,"POST")
        let body = String(data:try XCTUnwrap(request.httpBody),encoding:.utf8)!
        XCTAssertTrue(body.contains("code=4/a%2Bb"))
        XCTAssertTrue(body.contains("code_verifier=v"))
        XCTAssertTrue(body.contains("grant_type=authorization_code"))
        XCTAssertFalse(body.contains("client_secret"))
    }

    func testAppShipsWithGoogleSwitchedOffUntilAClientIDIsAdded() throws {
        let plist = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Aperio/Info.plist")
        let info = try XCTUnwrap(NSDictionary(contentsOf:plist))
        XCTAssertNotNil(info["AperioGoogleClientID"], "Info.plist has the AperioGoogleClientID key")
    }
}
