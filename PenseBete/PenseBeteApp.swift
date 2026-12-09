import SwiftUI

@main
struct PenseBeteApp: App {
    @StateObject private var store = Store.shared
    @StateObject private var updates = UpdateService.shared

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
                .task {
                    await updates.check()
                }
                .alert(
                    "Mise à jour disponible",
                    isPresented: Binding(
                        get: { updates.pending != nil },
                        set: { if !$0 { updates.skipPending() } }
                    )
                ) {
                    Button("Installer") {
                        if let pending = updates.pending {
                            updates.install(pending)
                        }
                        updates.pending = nil
                    }
                    Button("Plus tard", role: .cancel) {
                        updates.skipPending()
                    }
                } message: {
                    Text("Installer la version \(updates.pending?.version ?? "") te redirigera vers AltStore.")
                }
        }
    }
}
