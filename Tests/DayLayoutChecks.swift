// swiftc Thyme/Day/DayLayout.swift Tests/DayLayoutChecks.swift -o DerivedData/check && DerivedData/check
import Foundation

@main
struct DayLayoutChecks {
    static func main() {
        func slot(_ start: Int, _ end: Int) -> DateInterval {
            DateInterval(start: Date(timeIntervalSince1970: Double(start * 60)), duration: Double((end - start) * 60))
        }
        let pair = DayLayout([slot(0, 30), slot(20, 50), slot(30, 60)])
        assert(pair.groups == [[0, 1], [1, 2]] && pair.gaps.isEmpty)
        let nested = DayLayout([slot(0, 80), slot(15, 30), slot(20, 40), slot(100, 110), slot(200, 220)])
        assert(nested.groups == [[0, 1, 2]])
        assert(nested.suggestion(before: 3) == slot(80, 100))
        assert(nested.suggestion(before: 4) == slot(110, 170))
        let adjacent = DayLayout([slot(0, 30), slot(30, 60)])
        assert(adjacent.groups.isEmpty && adjacent.gaps.isEmpty)
        assert(DayLayout([]).gaps.isEmpty)
        print("PASS: chained, common and adjacent overlaps; nested gaps, short and capped suggestions, empty day")
    }
}
