import Foundation
import UIKit

struct UpdateInfo: Decodable, Equatable {
    let version: String
    let build: Int?
    let ipaUrl: String
}

// Vérifie la dernière version sur le PC. Si le PC est éteint, on ne fait rien :
// l'app continue avec la version installée.
@MainActor
final class UpdateService: ObservableObject {
    static let shared = UpdateService()

    @Published var pending: UpdateInfo?      // alerte au lancement
    @Published var latest: UpdateInfo?       // affiché dans Réglages
    @Published var installError: String?

    private let skippedKey = "skippedVersion"

    static var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    var updateAvailable: Bool {
        guard let latest else { return false }
        return Self.isNewer(latest.version, than: Self.installedVersion)
    }

    func check() async {
        guard let url = URL(string: AppConfig.serverURL + "/app/version") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 6
        req.setValue("true", forHTTPHeaderField: "ngrok-skip-browser-warning")

        guard let result = try? await URLSession.shared.data(for: req),
              let http = result.1 as? HTTPURLResponse, http.statusCode == 200,
              let info = try? JSONDecoder().decode(UpdateInfo.self, from: result.0) else {
            return
        }

        latest = info
        // Une version refusée avec « Plus tard » ne réapparaît pas
        if updateAvailable, info.version != UserDefaults.standard.string(forKey: skippedKey) {
            pending = info
        }
    }

    func skipPending() {
        if let pending {
            UserDefaults.standard.set(pending.version, forKey: skippedKey)
        }
        pending = nil
    }

    func install(_ info: UpdateInfo) {
        guard let encoded = info.ipaUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "altstore://install?url=\(encoded)") else {
            installError = "Adresse d'installation invalide."
            return
        }
        if UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else {
            installError = "AltStore n'est pas installé sur cet iPhone."
        }
    }

    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0
            let r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }
}
