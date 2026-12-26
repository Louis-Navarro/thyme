# Working on Thyme

Thyme is a free, open-source iPhone planner. It starts with the user's day: see what's already on the calendar, find time for something, and check it off when done. Read [plan.md](plan.md) for the agreed behavior and release boundaries.

## Project layout

- `Thyme.xcodeproj`: the Xcode project and shared `Thyme` scheme.
- `Thyme/App/`: app entry point and top-level navigation.
- `Thyme/Day/`: timeline, hourly grid, and time-block interactions.
- `Thyme/Tasks/`: task lists, task details, and task creation.
- `Thyme/Data/`: persisted models and Apple framework integrations.

Add files to the `Thyme` target in Xcode. Use native frameworks and keep the structure small until the code needs another boundary.

## Product rules

- A due date is a deadline. A block reserves time. Checking off a block never completes its linked task or measures time spent.
- Apple Calendar events are read-only. Track their checkmarks in Thyme. Apple Reminders import creates copies; editing them does not write back to Apple Reminders.
- The app must work offline and without an account. iCloud sync is optional. Do not introduce an app-operated backend.
- Keep the timeline compact. Overlaps are allowed, and only missed task deadlines use red. Make status and controls understandable without relying on color alone.
- Build the current milestone before adding later milestone features.

## Verification

Open `Thyme.xcodeproj` and run the `Thyme` scheme, or verify a simulator build from the repository root:

```sh
xcodebuild -project Thyme.xcodeproj -scheme Thyme \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO build
```

Verify calendar and Reminders permissions with populated data before the weekly test. Verify notifications and iCloud behavior on real devices when those features land.
