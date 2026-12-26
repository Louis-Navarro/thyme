import Foundation
import SwiftData

@Model
final class ImportedList {
    var key: String
    var name: String
    var importedCount: Int

    init(key: String, name: String, importedCount: Int) {
        self.key = key
        self.name = name
        self.importedCount = importedCount
    }
}

@Model
final class Todo {
    var title: String
    var notes = ""
    var listKey: String
    var recurringCopy = false
    var done = false
    var hasTime = false
    private var deadline: Date?
    private var year: Int?
    private var month: Int?
    private var day: Int?
    @Relationship(deleteRule: .nullify, inverse: \WorkBlock.task)
    var blocks: [WorkBlock] = []

    init(title: String, listKey: String) {
        self.title = title
        self.listKey = listKey
    }

    // Date-only deadlines follow the local day when the user changes time zones.
    var due: Date? {
        guard let year, let month, let day else { return deadline }
        return Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day))
    }

    func setDue(_ date: Date?, timed: Bool) {
        hasTime = date != nil && timed
        deadline = hasTime ? date : nil
        let parts = hasTime ? nil : date.map { Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: $0) }
        year = parts?.year
        month = parts?.month
        day = parts?.day
    }

    var overdueFrom: Date {
        guard let due else { return .distantFuture }
        return hasTime ? due : Calendar.current.dateInterval(of: .day, for: due)?.end ?? .distantFuture
    }

    func overdue(at now: Date) -> Bool {
        !done && now >= overdueFrom
    }
}

@Model
final class WorkBlock {
    var title: String
    var start: Date
    var end: Date
    var done = false
    var task: Todo?

    init(title: String, start: Date, end: Date) {
        self.title = title
        self.start = start
        self.end = end
    }
}

@Model
final class EventCheck {
    @Attribute(.unique) var key: String

    init(key: String) {
        self.key = key
    }
}
