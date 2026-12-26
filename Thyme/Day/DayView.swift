import EventKit
import SwiftData
import SwiftUI

struct DayView: View {
    @Environment(Planner.self) private var planner
    @Query(sort: \Todo.title) private var tasks: [Todo]
    @Query(sort: \WorkBlock.start) private var blocks: [WorkBlock]
    @Query private var checks: [EventCheck]

    var body: some View {
        let day = planner.day
        let cal = Calendar.current
        let span = cal.dateInterval(of: .day, for: day)!
        let due = tasks.filter { $0.due.map { cal.isDate($0, inSameDayAs: day) } ?? false }
            .sorted { $0.overdueFrom < $1.overdueFrom }
        let marks = Dictionary(uniqueKeysWithValues: checks.map { ($0.key, $0) })
        let meetings = planner.apple.meetings
        let allDay = meetings.filter(\.allDay)
        let local = blocks.filter { $0.start < span.end && $0.end > span.start }
        let entries = (local.map(DayEntry.init) + meetings.filter { !$0.allDay }.map(DayEntry.init))
            .sorted { $0.time.start < $1.time.start }
        VStack(spacing: 0) {
            WeekStrip()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if planner.apple.calendarAccess == .notDetermined {
                        Button("Choose calendars", systemImage: "calendar.badge.plus") { planner.sheet = .settings }
                            .font(.subheadline)
                    }
                    if !due.isEmpty {
                        DaySection("Due") {
                            TimelineView(.everyMinute) { clock in
                                VStack(spacing: 4) {
                                    ForEach(due) { task in TaskRow(task: task, now: clock.date) }
                                }
                            }
                        }
                    }
                    if !allDay.isEmpty {
                        DaySection("All day") {
                            ForEach(allDay) { meeting in
                                EntryRow(entry: DayEntry(meeting), check: marks[meeting.id])
                            }
                        }
                    }
                    if entries.isEmpty {
                        ContentUnavailableView("No time blocks", systemImage: "calendar",
                                               description: Text("Tap + to plan some time."))
                    } else {
                        DaySection("Timeline") { TimelineRows(entries: entries, marks: marks) }
                    }
                }
                .padding()
            }
            .id(span.start)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(day.formatted(.dateTime.month(.wide).year()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            PlannerTools()
            ToolbarItem(placement: .topBarLeading) {
                Button("Today") { planner.day = .now }
            }
        }
    }
}

private struct DaySection<Content: View>: View {
    let title: String
    let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.headline).padding(.leading, 6).accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }
                .padding(8)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

private struct WeekStrip: View {
    @Environment(Planner.self) private var planner
    @Environment(\.layoutDirection) private var direction
    private let cal = Calendar.current

    var body: some View {
        let start = cal.dateInterval(of: .weekOfYear, for: planner.day)!.start
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let date = cal.date(byAdding: .day, value: offset, to: start)!
                let selected = cal.isDate(date, inSameDayAs: planner.day)
                Button {
                    planner.day = date
                } label: {
                    VStack(spacing: 4) {
                        Text(date.formatted(.dateTime.weekday(.narrow))).font(.caption)
                        Text(date.formatted(.dateTime.day())).font(.body.bold())
                    }
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .foregroundStyle(selected ? Color.white : Color.primary)
                    .background(selected ? Color(red: 0.02, green: 0.41, blue: 0.36) : .clear, in: Capsule())
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .highPriorityGesture(DragGesture(minimumDistance: 14).onEnded { drag in
            let width = drag.translation.width
            if abs(width) > abs(drag.translation.height) {
                week((width < 0) == (direction == .leftToRight) ? 1 : -1)
            }
        })
        .accessibilityAction(named: "Next week") { week(1) }
        .accessibilityAction(named: "Previous week") { week(-1) }
    }

    private func week(_ amount: Int) {
        planner.day = cal.date(byAdding: .weekOfYear, value: amount, to: planner.day) ?? planner.day
    }
}

struct MeetingDetails: View {
    let event: Meeting
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                Text(event.title).font(.headline)
                Label(event.calendar, systemImage: "calendar")
                if event.allDay {
                    Text("All day")
                } else {
                    LabeledContent("Starts", value: event.time.start.formatted())
                    LabeledContent("Ends", value: event.time.end.formatted())
                }
                if !event.location.isEmpty { Text(event.location) }
                if !event.notes.isEmpty { Text(event.notes) }
            } footer: {
                Text("Read-only event from Apple Calendar")
            }
        }
        .navigationTitle("Event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Done") { dismiss() } }
    }
}
