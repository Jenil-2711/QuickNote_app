import Foundation
import XCTest
@testable import CozyQuickNoteDesk

/// The way through the login pages, without the internet.
@MainActor
final class AccountTests: XCTestCase {
    private var defaults: UserDefaults!
    private var service: PretendLogin!
    private var time = Date(timeIntervalSince1970: 1_000_000)

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: "AccountTests-\(UUID().uuidString)"))
        service = PretendLogin(delay: 0)
    }

    private func keeper() -> AccountKeeper { AccountKeeper(service: service, defaults: defaults, now: { self.time }) }

    func testWithoutALoginNothingIsShown() {
        let keeper = AccountKeeper(service: nil, defaults: defaults)
        XCTAssertFalse(keeper.isAvailable)
        XCTAssertFalse(keeper.isShown)
        keeper.showLogin()
        XCTAssertFalse(keeper.isShown)
    }

    func testSigningUpNeedsTheCodeFromTheEmail() async {
        let keeper = keeper()
        XCTAssertTrue(keeper.isShown)
        await keeper.signUp()
        XCTAssertEqual(keeper.step, .code(email: "mia@example.com"))
        XCTAssertEqual(service.sent, 1)
        await keeper.check("12345")                        // not complete: nothing is asked
        XCTAssertEqual(service.checked, 0)
        await keeper.check("000000")
        XCTAssertEqual(keeper.step, .code(email: "mia@example.com"))
        XCTAssertNotNil(keeper.problem)
        await keeper.finish(name: "Mia")                   // there is no way around it
        XCTAssertNil(keeper.account)
        await keeper.check(" 123 456 ")
        XCTAssertEqual(keeper.step, .name(email: "mia@example.com"))
        XCTAssertNil(keeper.problem)
        XCTAssertEqual(keeper.suggestedName, "Mia")
        await keeper.finish(name: "   ")
        XCTAssertNil(keeper.account)
        await keeper.finish(name: "  Mia   Maria ")
        XCTAssertEqual(keeper.account?.name, "Mia Maria")
        XCTAssertFalse(keeper.isShown)
        XCTAssertEqual(self.keeper().account, keeper.account)                       // after a restart
        XCTAssertFalse(self.keeper().isShown)
    }

    func testLoggingInAgainNeedsNoCode() async {
        service.accounts["mia@example.com"] = "Mia"
        let keeper = keeper()
        await keeper.logIn()
        XCTAssertEqual(keeper.account, Account(id: "mia@example.com", email: "mia@example.com", name: "Mia"))
        XCTAssertEqual(service.sent, 0)
        await keeper.logOut()
        XCTAssertNil(keeper.account)
        XCTAssertTrue(keeper.isShown)
        XCTAssertNil(self.keeper().account)
        await keeper.signUp()                              // signing up twice just lets you in
        XCTAssertEqual(keeper.account?.name, "Mia")
        XCTAssertEqual(service.sent, 0)
    }

    func testLoggingOutWaitsAndDeletingKeepsNothingOnline() async {
        service.accounts["mia@example.com"] = "Mia"
        let keeper = keeper()
        var changes = 0
        keeper.onChange = { changes += 1 }
        await keeper.logIn()
        keeper.beforeLogOut = { throw LoginProblem.offline }
        await keeper.logOut()
        XCTAssertNotNil(keeper.account, "something is not online yet")
        XCTAssertNotNil(keeper.problem)
        service.email = "tom@example.com"
        await keeper.logInAgain()
        XCTAssertEqual(keeper.account?.name, "Mia")
        XCTAssertNotNil(keeper.problem, "another person")
        XCTAssertEqual(changes, 1)
        service.email = "mia@example.com"
        await keeper.logInAgain()
        XCTAssertNil(keeper.problem)
        await keeper.deleteAccount()
        XCTAssertNil(keeper.account)
        XCTAssertFalse(keeper.isShown)
        XCTAssertEqual(service.accounts, [:])
    }

    func testAnUnknownEmailIsToldSo() async {
        let keeper = keeper()
        service.email = "tom@example.com"
        await keeper.logIn()
        XCTAssertEqual(keeper.step, .unknown(email: "tom@example.com"))
        XCTAssertNil(keeper.account)
        await keeper.signUpWithThisEmail()
        XCTAssertEqual(keeper.step, .code(email: "tom@example.com"))
        XCTAssertEqual(service.asked, 1, "Google is not asked twice")
        keeper.back()
        XCTAssertEqual(keeper.step, .first)
        await keeper.check("123456")
        XCTAssertEqual(keeper.step, .first)
    }

    func testYouCanGoOnWithoutAnAccount() async {
        let keeper = keeper()
        keeper.goOnWithout()
        XCTAssertFalse(keeper.isShown)
        XCTAssertFalse(self.keeper().isShown)
        keeper.showLogin()
        XCTAssertTrue(keeper.isShown)
        service.problem = .cancelled
        await keeper.signUp()
        XCTAssertNil(keeper.problem, "closing the window of Google is not a problem")
        XCTAssertEqual(keeper.step, .first)
        service.problem = .offline
        await keeper.logIn()
        XCTAssertEqual(keeper.problem, LoginProblem.offline.errorDescription)
        XCTAssertFalse(keeper.isBusy)
    }

    func testANewCodeOnlyAfterAMinute() async {
        let keeper = keeper()
        await keeper.signUp()
        await keeper.sendAgain()
        XCTAssertEqual(service.sent, 1)
        XCTAssertNotNil(keeper.problem)
        time += 61
        await keeper.sendAgain()
        XCTAssertEqual(service.sent, 2)
        XCTAssertNil(keeper.problem)
    }

    // MARK: - The words for Google

    func testThePageAsksOnlyForTheHiddenFolder() throws {
        let id = "123-abc.apps.googleusercontent.com", proof = GoogleWords.Proof(secret: "s")
        XCTAssertEqual(GoogleWords.scheme(for: id), "com.googleusercontent.apps.123-abc")
        let page = try XCTUnwrap(GoogleWords.page(clientID: id, proof: proof, state: "x"))
        let items = Dictionary(uniqueKeysWithValues: (URLComponents(url: page, resolvingAgainstBaseURL: false)?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["scope"], "openid email profile https://www.googleapis.com/auth/drive.appdata")
        XCTAssertEqual(items["redirect_uri"], "com.googleusercontent.apps.123-abc:/login")
        XCTAssertEqual(items["code_challenge"], proof.fingerprint)
        XCTAssertFalse(page.absoluteString.contains("secret"))
        XCTAssertNotEqual(GoogleWords.random(), GoogleWords.random())
        XCTAssertGreaterThanOrEqual(GoogleWords.random().count, 43)
    }

    func testOnlyTheAnswerToThisLoginCounts() throws {
        let answer = try XCTUnwrap(URL(string: "app:/login?state=x&code=4%2Fabc"))
        XCTAssertEqual(try GoogleWords.code(in: answer, state: "x"), "4/abc")
        XCTAssertThrowsError(try GoogleWords.code(in: answer, state: "y"))
        XCTAssertThrowsError(try GoogleWords.code(in: try XCTUnwrap(URL(string: "app:/login?state=x&error=access_denied")), state: "x")) {
            XCTAssertEqual($0 as? LoginProblem, .cancelled)
        }
        XCTAssertEqual(String(decoding: GoogleWords.form(["b": "1 2&", "a": "x/y"]), as: UTF8.self), "a=x%2Fy&b=1%202%26")
    }

    func testEverythingIsReadyForTheRealLogin() throws {
        XCTAssertTrue(GoogleWords.isReady)
        XCTAssertTrue(GoogleWords.clientID.hasSuffix(".apps.googleusercontent.com"))
        XCTAssertEqual(URL(string: GoogleWords.helper + "/api/code")?.scheme, "https")
        XCTAssertFalse(GoogleWords.helper.hasSuffix("/"))
    }

    func testFilesGoOnlyIntoTheHiddenFolder() throws {
        let list = try XCTUnwrap(GoogleWords.list(after: "next page"))
        XCTAssertTrue(list.absoluteString.contains("spaces=appDataFolder"))
        XCTAssertTrue(list.absoluteString.contains("pageToken=next%20page"))
        let parcel = String(decoding: GoogleWords.parcel(name: "a \"b\".json", data: Data("{}".utf8), boundary: "cut"), as: UTF8.self)
        XCTAssertTrue(parcel.hasPrefix("--cut\r\nContent-Type: application/json"))
        XCTAssertTrue(parcel.contains("\"appDataFolder\""))
        XCTAssertTrue(parcel.contains(#"a \"b\".json"#))
        XCTAssertTrue(parcel.hasSuffix("\r\n\r\n{}\r\n--cut--\r\n"))
        let files = try JSONDecoder().decode(GoogleWords.Files.self, from: Data(#"{"files":[{"id":"1","name":"account.json"}]}"#.utf8))
        XCTAssertEqual(files.files, [GoogleWords.File(id: "1", name: "account.json", modifiedTime: nil)])
    }

    func testTheAnswersOfGoogleAreRead() throws {
        let keys = try JSONDecoder().decode(GoogleWords.Keys.self, from: Data(#"{"access_token":"a","expires_in":3599,"scope":"openid https://www.googleapis.com/auth/drive.appdata","id_token":"i","refresh_token":"r"}"#.utf8))
        XCTAssertTrue(keys.opensFolder)
        XCTAssertFalse(GoogleWords.Keys(access: "a", refresh: nil, identity: nil, seconds: 1, scope: "openid email").opensFolder)
        let person = GoogleWords.web(Data(#"{"sub":"7","email":"mia@example.com","email_verified":true,"given_name":"Mia","name":"Mia Müller"}"#.utf8))
        XCTAssertEqual(GoogleWords.account(in: "h.\(person).s"), Account(id: "7", email: "mia@example.com", name: "Mia"))
        XCTAssertNil(GoogleWords.account(in: "nonsense"))
        let unsure = GoogleWords.web(Data(#"{"sub":"7","email":"mia@example.com","email_verified":false}"#.utf8))
        XCTAssertNil(GoogleWords.account(in: "h.\(unsure).s"))
    }
}
