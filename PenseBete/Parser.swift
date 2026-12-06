import Foundation

// Lit une phrase en français (« dentiste jeudi 15h ») et en tire une date et un titre.
enum Parser {
    struct Result {
        var due: Date
        var title: String
    }

    static let jours = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"]
    static let mois = ["janvier", "fevrier", "mars", "avril", "mai", "juin", "juillet", "aout", "septembre", "octobre", "novembre", "decembre"]
    static let nombres: [String: Int] = ["un": 1, "une": 1, "deux": 2, "trois": 3, "quatre": 4, "cinq": 5, "dix": 10, "quinze": 15, "trente": 30]

    static func parse(_ raw: String, now: Date = Date(), defaultHour: Int = 9) -> Result? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)

        func addDays(_ d: Date, _ n: Int) -> Date {
            return cal.date(byAdding: .day, value: n, to: d) ?? d.addingTimeInterval(Double(n) * 86400)
        }

        var s = raw.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "fr_FR"))
        let aligned = (s as NSString).length == (raw as NSString).length
        let keep = NSMutableString(string: aligned ? raw : s)

        // Cherche un motif, le « efface » du texte et renvoie ses groupes.
        func take(_ pattern: String) -> [String]? {
            guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
            let ns = s as NSString
            guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
            var groups: [String] = []
            for i in 0..<m.numberOfRanges {
                let r = m.range(at: i)
                groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
            }
            let blank = String(repeating: " ", count: m.range.length)
            s = ns.replacingCharacters(in: m.range, with: blank)
            keep.replaceCharacters(in: m.range, with: blank)
            return groups
        }

        var day: Date? = nil
        var wd: Int? = nil
        var h: Int? = nil
        var mi = 0
        var exact: Date? = nil
        var per: Character? = nil
        var explicitDay = false

        if let m = take(#"\bdans\s+(\d+|un|une|deux|trois|quatre|cinq|dix|quinze|trente)\s*(minutes?|min|heures?|h|jours?|semaines?)\b"#) {
            let n = Int(m[1]) ?? nombres[m[1]] ?? 1
            switch m[2].first ?? "m" {
            case "m": exact = now.addingTimeInterval(Double(n) * 60)
            case "h": exact = now.addingTimeInterval(Double(n) * 3600)
            case "j":
                day = addDays(today, n)
                explicitDay = true
            default:
                day = addDays(today, 7 * n)
                explicitDay = true
            }
        }

        if exact == nil {
            if let m = take(#"\b(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))?\b"#) {
                var comps = DateComponents()
                comps.day = Int(m[1])
                comps.month = Int(m[2])
                var y = cal.component(.year, from: now)
                if !m[3].isEmpty {
                    y = Int(m[3]) ?? y
                    if y < 100 { y += 2000 }
                }
                comps.year = y
                if var d = cal.date(from: comps) {
                    if m[3].isEmpty && d < today {
                        comps.year = y + 1
                        d = cal.date(from: comps) ?? d
                    }
                    day = d
                    explicitDay = true
                }
            } else if let m = take("\\b(\\d{1,2})(?:er)?\\s+(" + mois.joined(separator: "|") + ")\\b") {
                var comps = DateComponents()
                comps.day = Int(m[1])
                comps.month = (mois.firstIndex(of: m[2]) ?? 0) + 1
                comps.year = cal.component(.year, from: now)
                if var d = cal.date(from: comps) {
                    if d < today {
                        comps.year = (comps.year ?? 0) + 1
                        d = cal.date(from: comps) ?? d
                    }
                    day = d
                    explicitDay = true
                }
            } else if take(#"\bapres[- ]?demain\b"#) != nil {
                day = addDays(today, 2)
                explicitDay = true
            } else if take(#"\bdemain\b"#) != nil {
                day = addDays(today, 1)
                explicitDay = true
            } else if take(#"\baujourd['’]?\s?hui\b"#) != nil {
                day = today
                explicitDay = true
            } else if let m = take("\\b(" + jours.joined(separator: "|") + ")\\b") {
                wd = jours.firstIndex(of: m[1])
                explicitDay = true
            }

            if let m = take(#"\b(matin|apres[- ]?midi|soir|nuit)\b"#) {
                per = m[1].first
            }

            if take(#"\bmidi\b"#) != nil {
                h = 12
            } else if take(#"\bminuit\b"#) != nil {
                h = 0
            } else if let m = take(#"\b(\d{1,2})\s*(?:h(?:eures?)?|:)\s*(\d{2})?(?![a-z0-9])"#) {
                h = Int(m[1])
                mi = Int(m[2]) ?? 0
                if (h ?? 0) > 23 || mi > 59 { return nil }
            }

            if day == nil && wd == nil, let m = take(#"\ble\s+(\d{1,2})(?:er)?\b"#) {
                var comps = cal.dateComponents([.year, .month], from: now)
                comps.day = Int(m[1])
                if var d = cal.date(from: comps) {
                    if d < today { d = cal.date(byAdding: .month, value: 1, to: d) ?? d }
                    day = d
                    explicitDay = true
                }
            }
        }

        var due: Date
        if let e = exact {
            due = e
        } else {
            if h == nil, let p = per {
                h = (p == "m") ? 9 : (p == "a") ? 15 : (p == "s") ? 20 : 22
            } else if let hh = h, let p = per, p != "m", hh < 12 {
                h = hh + 12
            }
            if day == nil && wd == nil && h == nil { return nil }
            if let w = wd {
                let cur = cal.component(.weekday, from: now) - 1
                day = addDays(today, (w - cur + 7) % 7)
            }
            let base = day ?? today
            let hour = h ?? defaultHour
            due = cal.date(bySettingHour: hour, minute: mi, second: 0, of: base) ?? base
            if due <= now {
                if wd != nil {
                    due = addDays(due, 7)
                } else if !explicitDay {
                    due = addDays(due, 1)
                }
            }
        }

        var t = (keep as String)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        t = t.replacingOccurrences(of: #"^rappelle(?:[- ]moi)?\s+(?:de\s+|d['’]\s*)?"#, with: "", options: [.regularExpression, .caseInsensitive])
        var previous = ""
        while previous != t {
            previous = t
            t = t.replacingOccurrences(of: #"^(?:à|a|le|la|ce|cet|cette|vers|pour|de|du|et|dans|,)\s+"#, with: "", options: [.regularExpression, .caseInsensitive])
            t = t.replacingOccurrences(of: #"\s+(?:à|a|le|la|ce|cet|cette|vers|pour|de|du|et|dans|,)$"#, with: "", options: [.regularExpression, .caseInsensitive])
        }
        t = t.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { t = "Rappel" }
        return Result(due: due, title: DateText.capitalized(t))
    }
}
