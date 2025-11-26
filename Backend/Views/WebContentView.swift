import SwiftUI
import WebKit

struct WebContentView: NSViewRepresentable {
    let bridge: WebViewBridge

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> WKWebView {
        // DEBUG: Log file creation disabled in production
        // let msg = "🔨 WebContentView.makeNSView() called"
        // print(msg)
        // let logFile = "/tmp/farmer_debug.log"
        // if let data = "\(msg)\n".data(using: .utf8) {
        //     if FileManager.default.fileExists(atPath: logFile) {
        //         if let handle = FileHandle(forWritingAtPath: logFile) {
        //             handle.seekToEndOfFile()
        //             handle.write(data)
        //             handle.closeFile()
        //         }
        //     } else {
        //         try? data.write(to: URL(fileURLWithPath: logFile))
        //     }
        // }

        let config = WKWebViewConfiguration()
        let userContentController = WKUserContentController()

        // Register message handler for JS → Swift communication
        userContentController.add(bridge, name: "bridge")

        config.userContentController = userContentController

        // Allow local resources
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.setValue(true, forKey: "allowUniversalAccessFromFileURLs")

        let webView = WKWebView(frame: .zero, configuration: config)
        // DEBUG: Use visible background instead of transparent
        webView.setValue(true, forKey: "drawsBackground")

        // Enable Web Inspector for debugging
        if #available(macOS 13.3, *) {
            webView.isInspectable = true
        }

        // Set navigation delegate for debugging
        webView.navigationDelegate = context.coordinator

        // Set bridge webView reference
        bridge.webView = webView

        // DEBUG: Frame logging disabled in production
        // let frameMsg = "📏 WebView frame: \(webView.frame)"
        // print(frameMsg)
        // if let data = "\(frameMsg)\n".data(using: .utf8), let handle = FileHandle(forWritingAtPath: logFile) {
        //     handle.seekToEndOfFile()
        //     handle.write(data)
        //     handle.closeFile()
        // }

        // Load HTML file
        loadHTML(in: webView)

        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // No updates needed
    }

    private func loadHTML(in webView: WKWebView) {
        // Load the actual index.html from Resources
        guard let htmlPath = Bundle.main.path(forResource: "index", ofType: "html", inDirectory: "Resources") else {
            // print("❌ Could not find index.html in Resources")
            // Fallback: try loading without directory
            if let fallbackPath = Bundle.main.path(forResource: "index", ofType: "html") {
                let htmlURL = URL(fileURLWithPath: fallbackPath)
                webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
                // print("✅ Loaded index.html from fallback path: \(fallbackPath)")
            } else {
                // print("❌ index.html not found anywhere in bundle")
            }
            return
        }

        let htmlURL = URL(fileURLWithPath: htmlPath)
        webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        // print("✅ Loading index.html from: \(htmlPath)")
    }

    // MARK: - Coordinator for WKNavigationDelegate

    class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            // print("✅ WKWebView: Page loaded successfully")
            // Notify that the page is ready to be shown
            NotificationCenter.default.post(name: .WebViewDidFinishLoad, object: nil)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            // print("❌ WKWebView: Navigation failed: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            // print("❌ WKWebView: Provisional navigation failed: \(error.localizedDescription)")
        }
    }
}
