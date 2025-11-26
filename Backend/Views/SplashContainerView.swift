import SwiftUI
import Combine

class SplashViewModel: ObservableObject {
    @Published var showWebView = false

    func transitionToWebView() {
        withAnimation(.easeOut(duration: 0.5)) {
            showWebView = true
        }
    }
}

struct SplashContainerView: View {
    @ObservedObject var viewModel: SplashViewModel
    let webView: WebContentView

    var body: some View {
        ZStack {
            // WebView (always visible, loads in background)
            webView

            // Splash Screen (on top, fades out when ready)
            SplashScreenView()
                .opacity(viewModel.showWebView ? 0 : 1)
        }
    }
}
