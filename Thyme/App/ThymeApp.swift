import SwiftUI
import SwiftData
import EventKit

@main
struct ThymeApp: App {
    var body: some Scene {
        WindowGroup {
            PlannerView()
                .modelContainer(for: [Todo.self, WorkBlock.self, ImportedList.self, EventCheck.self])
                .tint(Color(red: 0.06, green: 0.52, blue: 0.46))
        }
    }
}

enum Sheet: Identifiable {
    case settings, meeting(Meeting), editor(EntryDraft)

    var id: String {
        switch self {
        case .settings: "settings"
        case .meeting(let event): event.id
        case .editor: "editor"
        }
    }
}

@MainActor @Observable
final class Planner {
    var day = Date.now
    var sheet: Sheet?
    var error: String?
    let apple = AppleData()

    @discardableResult
    func save(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            context.rollback()
            self.error = "Unable to save changes. \(error.localizedDescription)"
            return false
        }
    }
}

private struct PlannerView: View {
    @State private var planner = Planner()
    @Environment(\.scenePhase) private var phase
    @State private var lastActive = Date.now

    var body: some View {
        TabView {
            NavigationStack { DayView() }
                .tabItem { Label("Day", systemImage: "calendar.day.timeline.left") }
            NavigationStack { TaskLists() }
                .tabItem { Label("Tasks", systemImage: "checklist") }
        }
        .plannerAlert(planner)
        .sheet(item: $planner.sheet) { sheet in
            NavigationStack {
                switch sheet {
                case .settings: SettingsView()
                case .meeting(let event): MeetingDetails(event: event)
                case .editor(let draft): EntryEditor(draft: draft)
                }
            }
            .plannerAlert(planner)
        }
        .environment(planner)
        .onChange(of: planner.day, initial: true) { planner.apple.refresh(planner.day) }
        .onChange(of: phase) {
            if phase == .active { refresh() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            refresh()
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            planner.apple.refresh(planner.day)
        }
    }

    private func refresh() {
        if !Calendar.current.isDateInToday(lastActive),
           Calendar.current.isDate(lastActive, inSameDayAs: planner.day) {
            planner.day = .now
        }
        lastActive = .now
        planner.apple.refresh(planner.day)
    }
}

extension View {
    func plannerAlert(_ planner: Planner) -> some View {
        alert("Thyme", isPresented: Binding(get: { planner.error != nil }, set: { _ in planner.error = nil })) {
            Button("OK") {}
        } message: { Text(planner.error ?? "") }
    }
}

struct PlannerTools: ToolbarContent {
    @Environment(Planner.self) private var planner
    var listKey: String?

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button("Settings", systemImage: "gearshape") { planner.sheet = .settings }
        }
        ToolbarItem(placement: .primaryAction) {
            Button("New entry", systemImage: "plus") {
                planner.sheet = .editor(EntryDraft(day: planner.day, listKey: listKey))
            }
        }
    }
}
