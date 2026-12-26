import SwiftUI
import WebKit

struct TurnstileView: UIViewRepresentable {
    let siteKey: String
    @Binding var token: String?

    func makeCoordinator() -> Coordinator { Coordinator(token: $token) }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "turnstile")
        let config = WKWebViewConfiguration()
        config.userContentController = controller
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.navigationDelegate = context.coordinator
        context.coordinator.load(siteKey: siteKey, in: web)
        return web
    }

    func updateUIView(_ web: WKWebView, context: Context) {
        context.coordinator.token = $token
        context.coordinator.load(siteKey: siteKey, in: web)
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        var token: Binding<String?>
        private var loadedKey: String?
        init(token: Binding<String?>) { self.token = token }

        func load(siteKey: String, in web: WKWebView) {
            guard loadedKey != siteKey else { return }
            loadedKey = siteKey
            let keyData = try! JSONSerialization.data(withJSONObject: [siteKey])
            let keyArray = String(decoding: keyData, as: UTF8.self)
            let quotedKey = String(keyArray.dropFirst().dropLast())
            let html = """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1"><style>html,body{margin:0;background:transparent;color:white;font:14px -apple-system}</style><script src="https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit" async defer></script></head><body><div id="widget"></div><script>function ready(){if(window.turnstile){turnstile.render('#widget',{sitekey:\(quotedKey),callback:function(t){window.webkit.messageHandlers.turnstile.postMessage(t)},'expired-callback':function(){window.webkit.messageHandlers.turnstile.postMessage('')}})}else{setTimeout(ready,150)}}window.addEventListener('load',ready);</script></body></html>
            """
            web.loadHTMLString(html, baseURL: ManhweliaAPI.origin)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "turnstile", let value = message.body as? String else { return }
            token.wrappedValue = value.isEmpty ? nil : value
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if navigationAction.navigationType == .other { decisionHandler(.allow) } else { decisionHandler(.cancel) }
        }
    }
}
