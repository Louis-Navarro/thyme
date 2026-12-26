import SwiftData
import SwiftUI

struct TaskLists: View {
    @Query(sort: \ImportedList.name) private var lists: [ImportedList]
    @Query(sort: \Todo.title) private var tasks: [Todo]

    var body: some View {
        TimelineView(.everyMinute) { clock in
            let overdue = tasks.filter { $0.overdue(at: clock.date) }
            List {
                if !overdue.isEmpty {
                    Section("Overdue") {
                        ForEach(overdue.sorted { $0.overdueFrom < $1.overdueFrom }) { task in
                            TaskRow(task: task, now: clock.date)
                        }
                    }
                }
                Section("Lists") {
                    link("Inbox", key: "")
                    ForEach(lists) { list in
                        link(list.name, key: list.key)
                    }
                }
            }
        }
        .navigationTitle("Tasks")
        .toolbar { PlannerTools(listKey: "") }
    }

    private func link(_ name: String, key: String) -> some View {
        NavigationLink {
            Checklist(name: name, key: key)
        } label: {
            LabeledContent {
                Text("\(tasks.filter { !$0.done && $0.listKey == key }.count)")
            } label: {
                Label(name, systemImage: key.isEmpty ? "tray" : "list.bullet")
            }
        }
    }
}

private struct Checklist: View {
    let name: String
    let key: String
    @Query(sort: \Todo.title) private var tasks: [Todo]

    var body: some View {
        let items = tasks.filter { $0.listKey == key }.sorted {
            if $0.done != $1.done { return !$0.done }
            return $0.overdueFrom < $1.overdueFrom
        }
        TimelineView(.everyMinute) { clock in
            List(items) { task in
                TaskRow(task: task, now: clock.date)
            }
            .overlay {
                if items.isEmpty {
                    ContentUnavailableView("No tasks", systemImage: "checklist", description: Text("Tap + to add a task."))
                }
            }
        }
        .navigationTitle(name)
        .toolbar { PlannerTools(listKey: key) }
    }
}

struct TaskRow: View {
    let task: Todo
    let now: Date
    @Environment(Planner.self) private var planner
    @Environment(\.modelContext) private var context

    var body: some View {
        HStack(spacing: 4) {
            CheckButton(title: task.title, done: task.done, square: true) {
                task.done.toggle()
                planner.save(context)
            }
            Button {
                planner.sheet = .editor(EntryDraft(task: task))
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(task.title).strikethrough(task.done)
                    if let due = task.due {
                        let late = task.overdue(at: now)
                        let date = due.formatted(date: .abbreviated, time: task.hasTime ? .shortened : .omitted)
                        Text(late ? "Overdue · \(date)" : "Due \(date)")
                            .font(.caption)
                            .foregroundStyle(late ? Color.red : Color.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(task.done ? 0.6 : 1)
        }
    }
}

struct CheckButton: View {
    let title: String
    let done: Bool
    var square = false
    let action: () -> Void

    var body: some View {
        let shape = square ? "square" : "circle"
        Button(action: action) {
            Image(systemName: done ? "checkmark.\(shape).fill" : shape)
                .font(.title2)
                .foregroundStyle(done ? Color.accentColor : Color.secondary)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Check off \(title)")
        .accessibilityValue(done ? "Completed" : "Incomplete")
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}
