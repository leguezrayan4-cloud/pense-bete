import Foundation
import SwiftUI

struct Reminder: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var due: Date
    var done = false
}

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case auto, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto: return "Auto"
        case .light: return "Clair"
        case .dark: return "Sombre"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct AppSettings: Codable, Equatable {
    var insistant = true
    var everyMinutes = 10
    var defaultHour = 9
    var sound = true
    var theme: AppTheme = .auto
}

enum DateText {
    static let fr = Locale(identifier: "fr_FR")

    static func capitalized(_ s: String) -> String {
        guard let first = s.first else { return s }
        return String(first).uppercased() + String(s.dropFirst())
    }

    static func label(_ d: Date) -> String {
        let cal = Calendar.current
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
        let day: String
        switch n {
        case 0: day = "Aujourd’hui"
        case 1: day = "Demain"
        case -1: day = "Hier"
        default:
            let f = DateFormatter()
            f.locale = fr
            f.dateFormat = "EEEE d MMM"
            day = capitalized(f.string(from: d))
        }
        let t = DateFormatter()
        t.locale = fr
        t.dateFormat = "HH 'h' mm"
        return day + " à " + t.string(from: d)
    }
}
