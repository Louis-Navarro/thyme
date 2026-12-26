import Foundation

struct DayLayout {
    let times: [DateInterval]
    private(set) var groups: [[Int]] = []
    private(set) var gaps: [Int: DateInterval] = [:]

    // Input is in start order. Capture a common overlap just before a member leaves.
    init(_ times: [DateInterval]) {
        self.times = times
        var active: [Int] = []
        var occupiedUntil = Date.distantPast
        for (index, time) in times.enumerated() {
            if index > 0, occupiedUntil < time.start {
                gaps[index] = DateInterval(start: occupiedUntil, end: time.start)
            }
            occupiedUntil = max(occupiedUntil, time.end)
            active.removeAll { times[$0].end <= time.start }
            active.append(index)
            let nextStart = times.indices.contains(index + 1) ? times[index + 1].start : .distantFuture
            if active.count > 1, active.contains(where: { times[$0].end <= nextStart }) {
                groups.append(active)
            }
        }
    }

    func suggestion(before index: Int) -> DateInterval? {
        gaps[index].map { DateInterval(start: $0.start, duration: min(3600, $0.duration)) }
    }
}
