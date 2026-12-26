@preconcurrency import EventKit
import SwiftData
import SwiftUI

struct Meeting: Identifiable {
    let id: String
    let title: String
    let time: DateInterval
    let allDay: Bool
    let calendar: String
    let location: String
    let notes: String

    init?(_ event: EKEvent) {
        guard let start = event.startDate, let end = event.endDate, end >= start else { return nil }
        let item = event.calendarItemExternalIdentifier ?? event.calendarItemIdentifier
        var key = "\(event.calendar.calendarIdentifier)/\(item)"
        if event.hasRecurrenceRules || event.isDetached {
            let original = event.occurrenceDate ?? start
            let stamp = event.isAllDay ? original.formatted(Date.ISO8601FormatStyle(timeZone: .current).year().month().day()) :
                String(original.timeIntervalSince1970)
            key += "/\(stamp)"
        }
        id = key
        time = DateInterval(start: start, end: end)
        title = event.title ?? "Untitled event"
        allDay = event.isAllDay
        calendar = event.calendar.title
        location = event.location ?? ""
        notes = event.notes ?? ""
    }
}

private struct ReminderCopy: Sendable {
    let listKey: String
    let list: String
    let title: String
    let notes: String
    let due: Date?
    let timed: Bool
    let recurring: Bool

    init(_ reminder: EKReminder) {
        listKey = reminder.calendar.calendarIdentifier
        list = reminder.calendar.title
        title = reminder.title ?? "Untitled reminder"
        notes = reminder.notes ?? ""
        recurring = reminder.hasRecurrenceRules
        var parts = reminder.dueDateComponents
        timed = parts?.hour != nil
        if !timed { parts?.timeZone = .current }
        due = parts.flatMap { ($0.calendar ?? Calendar.current).date(from: $0) }
    }
}

@MainActor @Observable
final class AppleData {
    private let store = EKEventStore()
    private(set) var calendars: [EKCalendar] = []
    private(set) var meetings: [Meeting] = []
    private(set) var calendarAccess = EKEventStore.authorizationStatus(for: .event)
    private(set) var reminderAccess = EKEventStore.authorizationStatus(for: .reminder)
    private(set) var importing = false
    private var selected = UserDefaults.standard.stringArray(forKey: "selectedCalendars")

    func includes(_ calendar: EKCalendar) -> Bool {
        selected?.contains(calendar.calendarIdentifier) ?? true
    }

    func toggle(_ calendar: EKCalendar, day: Date) {
        var ids = Set(selected ?? calendars.map(\.calendarIdentifier))
        let id = calendar.calendarIdentifier
        if ids.remove(id) == nil { ids.insert(id) }
        selected = Array(ids)
        UserDefaults.standard.set(selected, forKey: "selectedCalendars")
        refresh(day)
    }

    func refresh(_ day: Date) {
        calendarAccess = EKEventStore.authorizationStatus(for: .event)
        reminderAccess = EKEventStore.authorizationStatus(for: .reminder)
        calendars = calendarAccess == .fullAccess ? store.calendars(for: .event) : []
        let visible = calendars.filter { includes($0) }
        guard !visible.isEmpty, let interval = Calendar.current.dateInterval(of: .day, for: day) else {
            meetings = []
            return
        }
        let predicate = store.predicateForEvents(withStart: interval.start, end: interval.end, calendars: visible)
        meetings = store.events(matching: predicate)
            .filter { $0.status != .canceled }
            .compactMap(Meeting.init)
            .filter { $0.time.start < interval.end && ($0.time.end > interval.start || $0.time.start == interval.start) }
            .sorted { $0.time.start < $1.time.start }
    }

    func request(_ type: EKEntityType, day: Date) async throws {
        defer { refresh(day) }
        if type == .event {
            try await store.requestFullAccessToEvents()
        } else {
            try await store.requestFullAccessToReminders()
        }
    }

    func importReminders(into context: ModelContext) async throws -> Int {
        guard !importing, try context.fetchCount(FetchDescriptor<ImportedList>()) == 0 else { return 0 }
        importing = true
        defer { importing = false }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let copies: [ReminderCopy]? = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { @Sendable reminders in
                continuation.resume(returning: reminders?.filter { !$0.isCompleted }.map(ReminderCopy.init))
            }
        }
        guard let copies else { throw CocoaError(.fileReadUnknown) }
        for (key, items) in Dictionary(grouping: copies, by: \.listKey) {
            context.insert(ImportedList(key: key, name: items[0].list, importedCount: items.count))
            for item in items {
                let todo = Todo(title: item.title, listKey: key)
                todo.notes = item.notes
                todo.recurringCopy = item.recurring
                todo.setDue(item.due, timed: item.timed)
                context.insert(todo)
            }
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        return copies.count
    }
}
