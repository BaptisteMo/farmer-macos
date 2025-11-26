import SwiftUI

struct SplashScreenView: View {
    @State private var logoScale: CGFloat = 0.8
    @State private var logoOpacity: Double = 0

    var body: some View {
        ZStack {
            // Background
            Color(red: 0.012, green: 0.027, blue: 0.071) // #030712
                .ignoresSafeArea()

            // Logo
            if let image = NSImage(named: "AppIcon") {
                Image(nsImage: image)
                    .resizable()
                    .frame(width: 128, height: 128)
                    .scaleEffect(logoScale)
                    .opacity(logoOpacity)
                    .shadow(color: Color(red: 0, green: 0.737, blue: 1).opacity(0.3), radius: 30)
                    .onAppear {
                        // Animate logo
                        withAnimation(.easeOut(duration: 0.6).delay(0.2)) {
                            logoScale = 1.0
                            logoOpacity = 1.0
                        }
                    }
            }
        }
    }
}
