// swiftc Thyme/Data/Models.swift Tests/ModelChecks.swift -o DerivedData/models && DerivedData/models
import Foundation
import SwiftData

@main
struct ModelChecks {
    @MainActor static func main() throws {
        let container = try ModelContainer(for: Todo.self, WorkBlock.self, ImportedList.self, EventCheck.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = container.mainContext
        let today = Calendar.current.startOfDay(for: .now)
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today)!
        let noon = today.addingTimeInterval(43200)
        let task = Todo(title: "Plan", listKey: "")
        context.insert(task)
        assert(task.due == nil && !task.overdue(at: tomorrow))
        task.setDue(noon, timed: false)
        assert(!task.overdue(at: noon) && task.overdue(at: tomorrow))
        task.setDue(noon, timed: true)
        assert(!task.overdue(at: noon.addingTimeInterval(-1)) && task.overdue(at: noon))
        let block = WorkBlock(title: task.title, start: today, end: noon)
        context.insert(block)
        block.task = task
        block.done = true
        try context.save()
        assert(!task.done && task.blocks.first?.done == true)
        task.done = true
        assert(!task.overdue(at: tomorrow))
        context.delete(task)
        try context.save()
        let remaining = try context.fetch(FetchDescriptor<WorkBlock>())
        assert(remaining.count == 1 && remaining[0].task == nil && remaining[0].done)
        print("PASS: optional, date-only and timed deadlines; independent completion; deleted task retains block")
    }
}
