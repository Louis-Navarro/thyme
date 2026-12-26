import SwiftData
import SwiftUI

struct DayEntry: Identifiable {
    let id: String
    let time: DateInterval
    let title: String
    let block: WorkBlock?
    let meeting: Meeting?

    init(_ block: WorkBlock) {
        id = String(describing: block.persistentModelID)
        time = DateInterval(start: block.start, end: block.end)
        title = block.title
        self.block = block
        meeting = nil
    }

    init(_ meeting: Meeting) {
        id = meeting.id
        time = meeting.time
        title = meeting.title
        self.meeting = meeting
        block = nil
    }
}

struct EntryRow: View {
    let entry: DayEntry
    let check: EventCheck?
    var overlaps: [String] = []
    @AppStorage("calendarChecks") private var showChecks = true
    @Environment(Planner.self) private var planner
    @Environment(\.modelContext) private var context

    var body: some View {
        let done = showChecks && (entry.block?.done ?? (check != nil))
        HStack(spacing: 6) {
            if showChecks {
                CheckButton(title: entry.title, done: done) {
                    if let block = entry.block {
                        block.done.toggle()
                    } else if let check {
                        context.delete(check)
                    } else {
                        context.insert(EventCheck(key: entry.id))
                    }
                    planner.save(context)
                }
            } else {
                Image(systemName: "circle.fill").font(.caption2).foregroundStyle(.secondary)
                    .frame(width: 44).accessibilityHidden(true)
            }
            Button {
                if let block = entry.block { planner.sheet = .editor(EntryDraft(block: block)) }
                if let event = entry.meeting { planner.sheet = .meeting(event) }
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.title).font(.body.weight(.medium))
                    HStack(spacing: 4) {
                        if entry.meeting?.allDay != true {
                            Text(timeLabel).monospacedDigit()
                        }
                        if let event = entry.meeting {
                            Label(event.calendar, systemImage: "calendar")
                        } else if let linked = entry.block?.task {
                            Label(linked.title, systemImage: "link")
                        }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                .contentShape(Rectangle())
            }
            .accessibilityHint(overlaps.isEmpty ? "" : "Overlaps: " + overlaps.joined(separator: ", "))
            .buttonStyle(.plain)
            .opacity(done ? 0.55 : 1)
        }
        .padding(.vertical, 5)
    }

    private var timeLabel: String {
        let time = entry.time
        let date: Date.FormatStyle.DateStyle = Calendar.current.isDate(time.start, inSameDayAs: time.end) ? .omitted : .abbreviated
        return time.start.formatted(date: date, time: .shortened) + " – " + time.end.formatted(date: date, time: .shortened)
    }
}

struct TimelineRows: View {
    let entries: [DayEntry]
    let marks: [String: EventCheck]
    @Environment(Planner.self) private var planner
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        let layout = DayLayout(entries.map(\.time))
        VStack(spacing: 0) {
            ForEach(entries.indices, id: \.self) { index in
                if let gap = layout.gaps[index], let suggestion = layout.suggestion(before: index) {
                    Button {
                        planner.sheet = .editor(EntryDraft(day: planner.day, gap: suggestion))
                    } label: {
                        Label("\(Duration.seconds(gap.duration).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))) free",
                              systemImage: "plus.circle")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .padding(.leading, 50)
                            .contentShape(Rectangle())
                    }
                    .accessibilityHint("Schedule a block starting at \(gap.start.formatted(date: .omitted, time: .shortened))")
                }
                let members = Set(layout.groups.filter { $0.contains(index) }.flatMap { $0 }).subtracting([index])
                EntryRow(entry: entries[index], check: marks[entries[index].id],
                         overlaps: members.sorted().map { entries[$0].title })
                    .anchorPreference(key: RowCenters.self, value: .center) { [index: $0] }
            }
        }
        .backgroundPreferenceValue(RowCenters.self) { anchors in
            GeometryReader { proxy in
                let centers = anchors.mapValues { proxy[$0].y }
                let x = direction == .leftToRight ? 22.0 : proxy.size.width - 22
                if let first = centers[0], let last = centers[entries.count - 1] {
                    Path { p in
                        p.move(to: CGPoint(x: x, y: first))
                        p.addLine(to: CGPoint(x: x, y: last))
                    }
                    .stroke(.tertiary, lineWidth: 1.5)
                }
                overlapPath(layout.groups, centers: centers, x: x)
                    .stroke(.tint, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }

    private func overlapPath(_ groups: [[Int]], centers: [Int: CGFloat], x: CGFloat) -> Path {
        Path { path in
            for (i, group) in groups.enumerated() {
                let ys = group.compactMap { centers[$0] }
                guard let first = ys.first, let last = ys.last else { continue }
                let sharesRow = groups.enumerated().contains { $0.offset != i && !Set(group).isDisjoint(with: $0.element) }
                if !sharesRow {
                    path.addRoundedRect(in: CGRect(x: x - 17, y: first - 17, width: 34, height: last - first + 34),
                                        cornerSize: CGSize(width: 17, height: 17))
                } else {
                    let side: CGFloat = i.isMultiple(of: 2) ? -1 : 1
                    let edge = x + side * 20
                    path.move(to: CGPoint(x: edge, y: first))
                    path.addLine(to: CGPoint(x: edge, y: last))
                    for y in ys {
                        path.move(to: CGPoint(x: edge, y: y))
                        path.addLine(to: CGPoint(x: x + side * 15, y: y))
                    }
                }
            }
        }
    }
}

private struct RowCenters: PreferenceKey {
    static var defaultValue: [Int: Anchor<CGPoint>] { [:] }
    static func reduce(value: inout [Int: Anchor<CGPoint>], nextValue: () -> [Int: Anchor<CGPoint>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
