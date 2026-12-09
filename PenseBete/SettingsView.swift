import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var updates = UpdateService.shared
    @State private var confirmDone = false
    @State private var confirmAll = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Apparence") {
                    Picker("Thème", selection: $store.settings.theme) {
                        ForEach(AppTheme.allCases) { t in
                            Text(t.title).tag(t)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    LabeledContent("Version installée", value: UpdateService.installedVersion)
                    if updates.updateAvailable, let latest = updates.latest {
                        LabeledContent("Version disponible", value: latest.version)
                        Button("Installer la mise à jour") {
                            updates.install(latest)
                        }
                    }
                    if let error = updates.installError {
                        Text(error)
                            .font(.footnote)
                            .foregroundColor(.orange)
                    }
                } header: {
                    Text("Mise à jour")
                } footer: {
                    Text("L’installation passe par AltStore.")
                }

                Section {
                    Toggle("Mode insistant", isOn: $store.settings.insistant)
                    if store.settings.insistant {
                        Picker("Intervalle", selection: $store.settings.everyMinutes) {
                            Text("5 min").tag(5)
                            Text("10 min").tag(10)
                            Text("30 min").tag(30)
                        }
                    }
                    Toggle("Son", isOn: $store.settings.sound)
                } header: {
                    Text("Alertes")
                } footer: {
                    Text("Le mode insistant renvoie la notification jusqu’à 6 fois, tant que tu n’as pas touché Fait.")
                }

                Section {
                    Picker("Heure par défaut", selection: $store.settings.defaultHour) {
                        Text("8 h").tag(8)
                        Text("9 h").tag(9)
                        Text("12 h").tag(12)
                    }
                } footer: {
                    Text("Pour un rappel sans heure, comme « demain ».")
                }

                Section("Notifications") {
                    Button("Ouvrir les réglages iOS") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }

                Section {
                    Text("\(store.items.count) rappel(s) enregistré(s)")
                        .foregroundColor(.secondary)
                    Button("Vider les terminés", role: .destructive) { confirmDone = true }
                    Button("Tout effacer", role: .destructive) { confirmAll = true }
                } header: {
                    Text("Données")
                }
            }
            .navigationTitle("Paramètres")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Terminé") { dismiss() }
                }
            }
            .confirmationDialog("Vider les rappels terminés ?", isPresented: $confirmDone, titleVisibility: .visible) {
                Button("Vider", role: .destructive) { store.clearDone() }
                Button("Annuler", role: .cancel) {}
            }
            .confirmationDialog("Tout effacer ?", isPresented: $confirmAll, titleVisibility: .visible) {
                Button("Tout effacer", role: .destructive) { store.clearAll() }
                Button("Annuler", role: .cancel) {}
            }
        }
    }
}
