import SwiftUI

enum Tab: String, CaseIterable, Identifiable {
    case today, next, done

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "Aujourd’hui"
        case .next: return "À venir"
        case .done: return "Fait"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State private var tab: Tab = .today
    @State private var text = ""
    @State private var showSettings = false
    @State private var toDelete: Reminder?
    @FocusState private var focused: Bool

    private let examples = ["dentiste jeudi 15h", "ce soir 20h appeler maman", "dans 1 min tester l’alerte"]

    private var startOfTomorrow: Date {
        let cal = Calendar.current
        return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date()
    }

    private func reminders(for t: Tab) -> [Reminder] {
        let limit = startOfTomorrow
        switch t {
        case .today: return store.items.filter { !$0.done && $0.due < limit }.sorted { $0.due < $1.due }
        case .next: return store.items.filter { !$0.done && $0.due >= limit }.sorted { $0.due < $1.due }
        case .done: return store.items.filter { $0.done }.sorted { $0.due > $1.due }
        }
    }

    private func tabLabel(_ t: Tab) -> String {
        let n = reminders(for: t).count
        return n > 0 ? "\(t.title) (\(n))" : t.title
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = DateText.fr
        f.dateFormat = "EEEE d MMMM"
        return DateText.capitalized(f.string(from: Date()))
    }

    private var emptyText: String {
        switch tab {
        case .today: return "Rien à faire aujourd’hui.\nÉcris un rappel en bas, comme tu le dirais à voix haute."
        case .next: return "Aucun rappel à venir."
        case .done: return "Rien de terminé pour l’instant."
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { toDelete != nil }, set: { if !$0 { toDelete = nil } })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Picker("Liste", selection: $tab) {
                ForEach(Tab.allCases) { t in
                    Text(tabLabel(t)).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.bottom, 8)

            listView
            composer
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .sheet(isPresented: $showSettings) {
            SettingsView().environmentObject(store)
        }
        .confirmationDialog("Supprimer ce rappel ?",
                            isPresented: deleteBinding,
                            titleVisibility: .visible,
                            presenting: toDelete) { r in
            Button("Supprimer", role: .destructive) {
                store.delete(r)
                toDelete = nil
            }
            Button("Annuler", role: .cancel) {
                toDelete = nil
            }
        } message: { r in
            Text(r.title)
        }
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pense-bête")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text(dateText)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .padding(10)
            }
            .accessibilityLabel("Paramètres")
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var listView: some View {
        let shown = reminders(for: tab)
        List {
            if shown.isEmpty {
                Text(emptyText)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                    .listRowBackground(Color.clear)
            }
            ForEach(shown) { r in
                ReminderRow(r: r,
                            onToggle: { store.toggle(r) },
                            onMinus: { store.shift(r, hours: -1) },
                            onPlus: { store.shift(r, hours: 1) },
                            onDelete: { toDelete = r })
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            toDelete = r
                        } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        if !r.done {
                            Button {
                                store.toggle(r)
                            } label: {
                                Label("Fait", systemImage: "checkmark")
                            }
                            .tint(Color.green)
                        }
                    }
            }
        }
        .listStyle(.insetGrouped)
        .scrollDismissesKeyboard(.interactively)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            preview
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)

            HStack(spacing: 8) {
                TextField("dentiste jeudi 15 h", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .submitLabel(.done)
                    .focused($focused)
                    .onSubmit { add() }
                Button("Ajouter") { add() }
                    .buttonStyle(.borderedProminent)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(examples, id: \.self) { e in
                        Button(e) { text = e }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                    }
                }
            }
        }
        .padding()
        .background(.bar)
    }

    @ViewBuilder
    private var preview: some View {
        let v = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.isEmpty {
            Text("Dis-moi quoi et quand.")
                .foregroundColor(.secondary)
        } else if let p = Parser.parse(v, defaultHour: store.settings.defaultHour) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DateText.label(p.due))
                    .font(.title3.bold())
                    .foregroundColor(.accentColor)
                Text(p.title)
            }
        } else {
            Text("Ajoute un jour ou une heure, par exemple « demain 15 h ».")
                .foregroundColor(.secondary)
        }
    }

    private func add() {
        let v = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let p = Parser.parse(v, defaultHour: store.settings.defaultHour) else { return }
        store.add(title: p.title, due: p.due)
        text = ""
        tab = p.due < startOfTomorrow ? .today : .next
    }
}

struct ReminderRow: View {
    let r: Reminder
    let onToggle: () -> Void
    let onMinus: () -> Void
    let onPlus: () -> Void
    let onDelete: () -> Void

    private var late: Bool { !r.done && r.due < Date() }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: r.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Marquer comme fait")

            VStack(alignment: .leading, spacing: 4) {
                Text(r.title)
                    .font(.headline)
                    .strikethrough(r.done)
                Text(DateText.label(r.due) + (late ? " (en retard)" : ""))
                    .font(.subheadline)
                    .foregroundColor(late ? .orange : .secondary)

                if !r.done {
                    HStack(spacing: 6) {
                        Button("−1 h", action: onMinus)
                        Button("+1 h", action: onPlus)
                        Button("Supprimer", role: .destructive, action: onDelete)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .padding(.top, 4)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
