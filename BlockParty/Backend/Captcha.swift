//
//  Captcha.swift
//  Block Party — the pass Cloudflare's hidden robot check (Turnstile) gives a real phone. Sign-up, email
//  sign-in, the forgot-password code and the texted code send one, so a script can't make accounts in bulk
//  (BP app feed-learns 22). Nothing shows: a web view nobody sees runs the check.
//

import WebKit

@MainActor
final class Captcha: NSObject, WKScriptMessageHandler {
    /// The check's public key (Cloudflare widget "Block Party app sign-up", invisible mode). Its secret
    /// lives only in the live project's sign-in settings.
    static let siteKey = "0x4AAAAAAGfLoPcQRKnYWTqt"
    /// The site the check is made for; the web view's page says it comes from there.
    private static let site = URL(string: "https://blockpartystjoe.com")!
    /// After this the call goes without a pass, and the server's no reads "Something went wrong. Try again."
    private static let wait: Duration = .seconds(15)
    /// Cloudflare takes a pass for 5 minutes; one made ahead is used for 4.
    private static let keep: Duration = .seconds(240)

    /// The auth calls the server checks (GoTrue: sign-up, anonymous ones too, email sign-in, the codes'
    /// sends). Google, a refresh and typing a code need no pass.
    static func guards(_ path: String) -> Bool {
        ["signup", "token?grant_type=password", "otp", "recover", "resend"].contains(path)
    }

    /// The check takes 4 to 6 s on the simulator (2026-12-03), so the email and phone screens make a pass
    /// ahead while someone types, and a no from the server makes the next try's.
    private static var ready: (pass: String, at: ContinuousClock.Instant)?
    private static var making: Task<String?, Never>?

    /// Makes a pass ahead, unless a fresh one is ready or on its way.
    static func warm() {
        if AuthStore.isTestRun { return }  // a test's screens reach no live server
        if let ready, ContinuousClock.now - ready.at < keep { return }
        ready = nil
        guard making == nil else { return }
        making = Task {
            let pass = await Captcha().run()
            making = nil
            if let pass { ready = (pass, .now) }
            return pass
        }
    }

    /// A fresh pass, good for one call, or nil when the check didn't answer.
    static func pass() async -> String? {
        warm()
        if ready == nil { _ = await making?.value }
        defer { ready = nil }
        return ready?.pass
    }

    private var web: WKWebView?
    private var done: CheckedContinuation<String?, Never>?
    private var timer: Task<Void, Never>?
    private let start = ContinuousClock.now

    private func run() async -> String? {
        await withCheckedContinuation { done in
            self.done = done
            let config = WKWebViewConfiguration()
            config.userContentController.add(self, name: "pass")  // holds self until `finish` removes it
            // In the window, off its edge: one in no window had no pass after 10 s (2026-12-03).
            let web = WKWebView(frame: CGRect(x: -1000, y: -1000, width: 300, height: 80), configuration: config)
            web.isUserInteractionEnabled = false
            web.accessibilityElementsHidden = true
            Self.window?.addSubview(web)
            self.web = web
            web.loadHTMLString(Self.page, baseURL: Self.site)
            timer = Task { [weak self] in
                try? await Task.sleep(for: Self.wait)
                self?.finish(nil)
            }
        }
    }

    private static var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        finish(message.body as? String)
    }

    private func finish(_ token: String?) {
        guard let done else { return }
        self.done = nil
        timer?.cancel()
        web?.configuration.userContentController.removeScriptMessageHandler(forName: "pass")
        web?.stopLoading()
        web?.removeFromSuperview()
        web = nil
        let took = ContinuousClock.now - start
        if token?.isEmpty != false { Log.network("Captcha: no pass after \(took)") }
        done.resume(returning: token?.isEmpty == false ? token : nil)
    }

    /// An empty answer is the check's no (or the script didn't load): stop waiting at once.
    private static let page = """
    <!doctype html><meta name="viewport" content="width=device-width"><div id="t"></div>
    <script>
    function send(v) { webkit.messageHandlers.pass.postMessage(v || "") }
    function go() {
      turnstile.render("#t", { sitekey: "\(siteKey)", callback: send,
        "error-callback": function () { send("") }, "timeout-callback": function () { send("") } })
    }
    </script>
    <script src="https://challenges.cloudflare.com/turnstile/v0/api.js?onload=go&render=explicit" async
      onerror="send('')"></script>
    """
}
