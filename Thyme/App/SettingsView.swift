import EventKit
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(Planner.self) private var planner
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("calendarChecks") private var calendarChecks = true
    @Query private var lists: [ImportedList]
    @State private var confirmImport = false
    private var apple: AppleData { planner.apple }

    var body: some View {
        Form {
            Section {
                Toggle("Calendar checkmarks", isOn: $calendarChecks)
            } footer: {
                Text("Show checkmarks on meetings and time blocks. Hiding them keeps your progress.")
            }
            Section {
                if apple.calendarAccess == .fullAccess {
                    if apple.calendars.isEmpty { Text("No calendars found.") }
                    ForEach(apple.calendars, id: \.calendarIdentifier) { calendar in
                        Toggle(isOn: Binding(get: { apple.includes(calendar) }, set: { _ in
                            apple.toggle(calendar, day: planner.day)
                        })) {
                            VStack(alignment: .leading) {
                                Text(calendar.title)
                                Text(calendar.source.title).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } else {
                    permission(.event, status: apple.calendarAccess)
                }
            } header: {
                Text("Apple Calendar")
            } footer: {
                Text("Thyme reads events from selected calendars. Your changes stay in Thyme.")
            }
            Section {
                if !lists.isEmpty {
                    Label("Imported \(lists.reduce(0) { $0 + $1.importedCount }) reminders", systemImage: "checkmark")
                } else if apple.importing {
                    ProgressView("Importing reminders")
                } else if apple.reminderAccess == .fullAccess {
                    Button("Import unfinished reminders") { confirmImport = true }
                } else {
                    permission(.reminder, status: apple.reminderAccess)
                }
            } header: {
                Text("Apple Reminders")
            } footer: {
                Text("A one-time copy of unfinished reminders and their lists. Recurring reminders are copied once. Changes never sync back.")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Done") { dismiss() }.disabled(apple.importing) }
        .interactiveDismissDisabled(apple.importing)
        .confirmationDialog("Copy all unfinished reminders once?", isPresented: $confirmImport, titleVisibility: .visible) {
            Button("Import") {
                Task {
                    do {
                        if try await apple.importReminders(into: context) == 0 {
                            planner.error = "No unfinished reminders found. You can try again later."
                        }
                    } catch { planner.error = "Import failed. \(error.localizedDescription)" }
                }
            }
        }
    }

    @ViewBuilder
    private func permission(_ type: EKEntityType, status: EKAuthorizationStatus) -> some View {
        let name = type == .event ? "Calendar" : "Reminders"
        if status == .denied || status == .restricted {
            Text("\(name) access is off. Local tasks and blocks are still available.")
            Link("Open iPhone Settings", destination: URL(string: UIApplication.openSettingsURLString)!)
        } else {
            Button("Allow \(name) access") {
                Task {
                    do { try await apple.request(type, day: planner.day) }
                    catch { planner.error = error.localizedDescription }
                }
            }
        }
    }
}
