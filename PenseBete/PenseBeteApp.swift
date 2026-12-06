import SwiftUI

@main
struct PenseBeteApp: App {
    @StateObject private var store = Store.shared

    init() {
        NotificationManager.shared.setup()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(store.settings.theme.scheme)
                .tint(Color(red: 0.21, green: 0.31, blue: 0.91))
                .onAppear {
                    NotificationManager.shared.requestAuthorization()
                    store.commit()
                }
        }
    }
}
