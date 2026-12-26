import SwiftData
import SwiftUI

struct EntryDraft {
    var task: Todo?
    var block: WorkBlock?
    var isTask: Bool
    var title = ""
    var notes = ""
    var listKey: String
    var hasDue = false
    var timed = false
    var due: Date
    var start: Date
    var end: Date
    var linked: Todo?

    init(day: Date, listKey: String? = nil, gap: DateInterval? = nil) {
        let cal = Calendar.current
        isTask = listKey != nil
        self.listKey = listKey ?? ""
        let hour = cal.isDateInToday(day) ? min(23, cal.component(.hour, from: .now) + 1) : 9
        start = gap?.start ?? cal.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
        end = gap?.end ?? start.addingTimeInterval(3600)
        due = start
    }

    init(task: Todo) {
        self.init(day: task.due ?? .now, listKey: task.listKey)
        self.task = task
        title = task.title
        notes = task.notes
        hasDue = task.due != nil
        timed = task.hasTime
        due = task.due ?? due
    }

    init(block: WorkBlock) {
        self.init(day: block.start)
        self.block = block
        title = block.title
        start = block.start
        end = block.end
        linked = block.task
    }

    var name: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return !isTask && trimmed.isEmpty ? linked?.title ?? "" : trimmed
    }
}

struct EntryEditor: View {
    @State var draft: EntryDraft
    @State private var confirmDelete = false
    @Query(sort: \ImportedList.name) private var lists: [ImportedList]
    @Query(sort: \Todo.title) private var tasks: [Todo]
    @Environment(Planner.self) private var planner
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    private var creating: Bool { draft.task == nil && draft.block == nil }

    var body: some View {
        Form {
            if creating {
                Picker("Entry type", selection: $draft.isTask) {
                    Text("Task").tag(true)
                    Text("Calendar").tag(false)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            Section {
                TextField(draft.isTask ? "Title" : draft.linked?.title ?? "Title", text: $draft.title, axis: .vertical)
                    .accessibilityLabel("Title")
                if draft.isTask { taskFields } else { blockFields }
            }
            if draft.isTask, let task = draft.task {
                if task.recurringCopy {
                    Label("One-time copy · repeats in Reminders", systemImage: "repeat")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                let completed = task.blocks.filter(\.done).sorted { $0.start > $1.start }
                if !completed.isEmpty {
                    Section("Completed blocks") {
                        ForEach(completed) { block in
                            Label {
                                VStack(alignment: .leading) {
                                    Text(block.title)
                                    Text(block.start.formatted()).font(.caption)
                                }
                            } icon: { Image(systemName: "checkmark.circle") }
                        }
                    }
                }
            }
            if !creating {
                Button(draft.isTask ? "Delete task" : "Delete block") { confirmDelete = true }
                    .confirmationDialog("Delete this \(draft.isTask ? "task" : "block")?", isPresented: $confirmDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            if let task = draft.task { context.delete(task) }
                            if let block = draft.block { context.delete(block) }
                            if planner.save(context) { dismiss() }
                        }
                    } message: {
                        Text(draft.isTask ? "Scheduled blocks will be kept." : "Any linked task will be kept.")
                    }
            }
        }
        .navigationTitle(creating ? "New entry" : draft.isTask ? "Task" : "Time block")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .disabled(draft.name.isEmpty || (!draft.isTask && draft.end <= draft.start))
            }
        }
    }

    @ViewBuilder private var taskFields: some View {
        Toggle("Due date", isOn: $draft.hasDue)
        if draft.hasDue {
            DatePicker("Date", selection: $draft.due, displayedComponents: .date)
            Toggle("Due time", isOn: $draft.timed)
            if draft.timed { DatePicker("Time", selection: $draft.due, displayedComponents: .hourAndMinute) }
        }
        Picker("List", selection: $draft.listKey) {
            Text("Inbox").tag("")
            ForEach(lists) { list in Text(list.name).tag(list.key) }
        }
        .disabled(!creating)
        TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(2...8)
    }

    @ViewBuilder private var blockFields: some View {
        Picker("Link task", selection: $draft.linked) {
            Text("None").tag(nil as Todo?)
            ForEach(tasks.filter { !$0.done || $0 == draft.linked }) { task in
                let list = lists.first { $0.key == task.listKey }?.name ?? "Inbox"
                Text("\(task.title) · \(list)").tag(Optional(task))
            }
        }
        .pickerStyle(.navigationLink)
        DatePicker("Starts", selection: $draft.start)
            .onChange(of: draft.start) { previous, current in
                draft.end = current.addingTimeInterval(max(60, draft.end.timeIntervalSince(previous)))
            }
        DatePicker("Ends", selection: $draft.end)
        if draft.end <= draft.start {
            Label("End must be after start.", systemImage: "exclamationmark.triangle")
        }
    }

    private func save() {
        if draft.isTask {
            let task = draft.task ?? Todo(title: draft.name, listKey: draft.listKey)
            if draft.task == nil { context.insert(task) }
            task.title = draft.name
            task.notes = draft.notes
            task.setDue(draft.hasDue ? draft.due : nil, timed: draft.timed)
        } else {
            let block = draft.block ?? WorkBlock(title: draft.name, start: draft.start, end: draft.end)
            if draft.block == nil { context.insert(block) }
            block.title = draft.name
            block.start = draft.start
            block.end = draft.end
            block.task = draft.linked
        }
        if planner.save(context) { dismiss() }
    }
}
