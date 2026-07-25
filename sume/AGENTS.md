# AGENTS.md

## Project Overview

This repository contains a minimal macOS application that tracks internet usage:

- Per application.
- Per network, such as:
  - Home Wi-Fi.
  - `eduroam`.
  - Mobile hotspot.
  - Ethernet.
  - Unknown or unidentified networks.
- Separately for downloaded and uploaded data.
- Across predefined reporting periods.

The application is written in Swift and SwiftUI.

The working project name is **Sume**.

---

## Product Goal

Build the smallest functional MVP that can answer questions such as:

- How much data did Safari use today?
- How much data did I consume while connected to `eduroam`?
- Which applications used the most data this month?
- How much data have I downloaded since the beginning of the year?
- How much did a specific application use on a specific network?

The MVP is a local, privacy-preserving macOS application. It must not upload browsing activity or traffic metadata to an external server.

---

## Important Platform Constraint

Per-application network tracking cannot be implemented reliably from a normal SwiftUI process alone.

The intended implementation uses a macOS Network Extension content filter provider to observe network flows and associate them with their source applications.

The project therefore consists of at least two targets:

1. **SumeApp**
   - SwiftUI macOS application.
   - Displays statistics.
   - Manages settings and permissions.
   - Reads aggregated usage data.

2. **SumeFilter**
   - Network Extension or system extension.
   - Observes network flows.
   - Attributes flows to applications.
   - Records uploaded and downloaded byte counts.
   - Never blocks traffic in the MVP.

Do not replace the Network Extension implementation with shell commands such as `nettop`, `lsof`, or `netstat` in production code. Such commands may be useful for temporary experiments but are not the product architecture.

The project requires the appropriate Apple Network Extension entitlement. Agents must not pretend that the extension can be shipped or tested fully without correct signing, provisioning, entitlement configuration, and user approval.

---

## MVP Scope

### Required Features

The MVP must support:

1. Start and stop traffic monitoring.
2. Detect the currently active network.
3. Store usage by:
   - Application identifier.
   - Network identifier.
   - Calendar day.
   - Uploaded bytes.
   - Downloaded bytes.
4. Display:
   - Total usage.
   - Download usage.
   - Upload usage.
5. Group usage by:
   - Application.
   - Network.
6. Filter statistics using:
   - Today.
   - Current month to date.
   - Last 3 months.
   - Last 6 months.
   - Current year to date.
   - Last 12 months.
   - All time.
7. Show an application list sorted by total usage.
8. Show a network list sorted by total usage.
9. Preserve all collected data across application restarts.
10. Perform all storage locally.

### Explicitly Out of Scope

Do not implement these features unless the user expands the scope:

- Blocking applications.
- Firewall rules.
- VPN functionality.
- DNS filtering.
- Website or domain history.
- Packet payload inspection.
- Packet capture export.
- Cloud synchronization.
- User accounts.
- iPhone or iPad support.
- Bandwidth throttling.
- Usage limits and alerts.
- Menu-bar-only mode.
- Complex charts.
- Automatic cost calculation.
- Multiple-user synchronization.
- App Store production preparation.

---

## Technical Stack

Use:

- Swift 6 or the latest Swift version supported by the selected Xcode version.
- SwiftUI for the application interface.
- NetworkExtension for flow observation.
- Network framework and `NWPathMonitor` for connection-path changes.
- SwiftData for local persistence when compatible with the deployment target.
- App Groups for communication and shared storage between the host app and extension.
- Swift Testing for new unit tests, unless XCTest is required by a specific target or API.

Avoid third-party dependencies in the MVP.

Do not introduce a dependency-injection framework, networking library, analytics SDK, charting framework, or database wrapper.

---

## Deployment Target

Use a modern macOS deployment target that supports all selected APIs consistently.

Prefer:

```text
macOS 14.0+
```

Do not increase the deployment target without documenting the reason.

Do not use APIs introduced after the selected deployment target without availability checks.

---

## Repository Structure

Prefer the following structure:

```text
Sume/
├── AGENTS.md
├── README.md
├── Sume.xcodeproj/
├── Shared/
│   ├── Models/
│   │   ├── AppIdentity.swift
│   │   ├── NetworkIdentity.swift
│   │   ├── TrafficDelta.swift
│   │   ├── UsageRecord.swift
│   │   └── UsagePeriod.swift
│   ├── Persistence/
│   │   ├── UsageStore.swift
│   │   └── SharedContainer.swift
│   ├── Services/
│   │   ├── UsageAggregator.swift
│   │   └── DateRangeCalculator.swift
│   └── Utilities/
│       ├── ByteCountFormatter.swift
│       └── Logger+Sume.swift
├── SumeApp/
│   ├── App/
│   │   └── SumeApp.swift
│   ├── Models/
│   │   └── DashboardViewModel.swift
│   ├── Services/
│   │   ├── FilterManager.swift
│   │   ├── NetworkIdentityService.swift
│   │   └── ApplicationMetadataService.swift
│   └── Views/
│       ├── DashboardView.swift
│       ├── ApplicationUsageView.swift
│       ├── NetworkUsageView.swift
│       ├── PeriodPicker.swift
│       └── PermissionView.swift
├── SumeFilter/
│   ├── FilterDataProvider.swift
│   ├── FlowTracker.swift
│   ├── FlowIdentityResolver.swift
│   └── FilterConfiguration.swift
└── SumeTests/
    ├── DateRangeCalculatorTests.swift
    ├── UsageAggregatorTests.swift
    └── UsageStoreTests.swift
```

The exact names may change, but preserve separation between:

- UI.
- Domain models.
- Persistence.
- Network-extension code.
- Aggregation logic.

---

## Architecture

Use a straightforward layered architecture.

```text
SwiftUI Views
      ↓
View Models
      ↓
Usage Query and Aggregation Services
      ↓
Shared Local Persistence
      ↑
Network Extension Flow Tracker
```

The host application must not depend directly on concrete Network Extension provider classes.

Shared code must not import SwiftUI unless it is specifically presentation code.

### Responsibilities

#### Host Application

The host application is responsible for:

- Requesting activation of the extension.
- Enabling and disabling filtering.
- Explaining permissions and setup state.
- Reading persisted usage.
- Resolving application names and icons.
- Resolving and naming networks.
- Filtering data by reporting period.
- Rendering the dashboard.

#### Network Extension

The extension is responsible for:

- Receiving flow events.
- Determining the source application when available.
- Tracking each active flow.
- Calculating byte deltas.
- Associating deltas with the current network.
- Writing compact usage records.
- Returning allow verdicts for all traffic.

The MVP extension must be observational. It must not intentionally interrupt, delay, redirect, or block traffic.

#### Shared Persistence

Shared persistence is responsible for:

- Atomic writes.
- Deduplicating records when appropriate.
- Aggregating small traffic deltas.
- Preventing one database row per packet.
- Supporting host-app reads while the extension writes.
- Recovering safely after crashes.

---

## Domain Model

### AppIdentity

Represent the application responsible for traffic.

```swift
struct AppIdentity: Codable, Hashable, Sendable {
    let bundleIdentifier: String
    let displayName: String?
}
```

Rules:

- Use the bundle identifier as the stable key when available.
- Do not use the display name as a primary identifier.
- Unknown applications must use a stable fallback identifier.
- Do not discard traffic merely because application metadata is incomplete.

Example fallback:

```text
unknown.process
```

### NetworkIdentity

Represent the network on which traffic occurred.

```swift
struct NetworkIdentity: Codable, Hashable, Sendable {
    let stableID: String
    let displayName: String
    let interfaceType: InterfaceType
}
```

Example interface types:

```swift
enum InterfaceType: String, Codable, Sendable {
    case wifi
    case ethernet
    case wired
    case other
    case unknown
}
```

For Wi-Fi, use the SSID as the display name when it can be retrieved legally and reliably.

Do not assume the SSID will always be available. The app must continue working using an interface-based fallback such as:

```text
Wi-Fi
Ethernet
Unknown Network
```

A network identity must not contain passwords, BSSIDs, router credentials, packet contents, or other unnecessary sensitive data.

### TrafficDelta

A small increment produced by the extension.

```swift
struct TrafficDelta: Codable, Sendable {
    let appID: String
    let networkID: String
    let timestamp: Date
    let uploadedBytes: Int64
    let downloadedBytes: Int64
}
```

Requirements:

- Byte counts must never be negative.
- Use `Int64`.
- Timestamp records in absolute `Date` values.
- Interpret date boundaries using the user’s current calendar and time zone when querying.

### UsageRecord

Persist aggregated daily totals.

```swift
struct UsageRecord: Identifiable, Codable, Sendable {
    let id: UUID
    let appID: String
    let networkID: String
    let dayStart: Date
    var uploadedBytes: Int64
    var downloadedBytes: Int64

    var totalBytes: Int64 {
        uploadedBytes + downloadedBytes
    }
}
```

The preferred logical uniqueness constraint is:

```text
appID + networkID + local calendar day
```

Do not persist one row for every callback or packet.

---

## Flow Tracking

Create a `FlowTracker` actor or another concurrency-safe component.

Its responsibilities are:

1. Register a new flow.
2. Resolve its application identity.
3. Record its network identity.
4. Track previously observed byte counters.
5. Calculate positive deltas.
6. Batch writes to shared persistence.
7. Remove completed or expired flows.

Suggested interface:

```swift
actor FlowTracker {
    func begin(flow: ObservedFlow) async
    func record(
        flowID: UUID,
        uploadedBytes: Int64,
        downloadedBytes: Int64
    ) async
    func end(flowID: UUID) async
    func flush() async
}
```

Never add cumulative byte counts repeatedly.

For example, if the provider reports:

```text
Previous uploaded count: 1,000
Current uploaded count: 1,400
```

persist only:

```text
400 uploaded bytes
```

Protect against counter resets:

```swift
let delta = max(0, current - previous)
```

---

## Byte-Counting Limitation

Before implementing flow accounting, verify exactly which Network Extension callbacks and flow properties expose usable inbound and outbound byte information on the selected macOS target.

Do not invent API properties.

If Network Extension provides flow identity but does not directly provide reliable byte totals in the chosen provider configuration, document the limitation and isolate the accounting mechanism behind a protocol:

```swift
protocol FlowByteCounting: Sendable {
    func beginTracking(flow: ObservedFlow) async
    func sample(flowID: UUID) async throws -> ByteSnapshot
    func stopTracking(flowID: UUID) async
}
```

This allows the implementation to change without rewriting persistence or UI code.

A prototype that only records flows or connection counts must not label those numbers as data usage.

---

## Network Detection

Use `NWPathMonitor` to detect path and interface changes.

The network service should publish a simple value:

```swift
struct ActiveNetwork: Equatable, Sendable {
    let identity: NetworkIdentity
    let connectedAt: Date
}
```

Required behavior:

- Update when the active interface changes.
- Update when Wi-Fi changes from one network to another.
- Treat Ethernet separately from Wi-Fi.
- Handle temporary disconnection.
- Use an explicit unknown-network fallback.
- Avoid assigning traffic to the next network after a network transition.

When a flow begins, capture the active network identity for that flow.

For the MVP, a flow remains associated with the network on which it began. More sophisticated splitting of long-lived flows across network changes is out of scope.

---

## Reporting Periods

Use this enum:

```swift
enum UsagePeriod: String, CaseIterable, Identifiable, Sendable {
    case today
    case monthToDate
    case lastThreeMonths
    case lastSixMonths
    case yearToDate
    case lastTwelveMonths
    case allTime

    var id: Self { self }
}
```

Interpret periods as follows:

### Today

From the beginning of the current local calendar day through now.

### Month to Date

From the first day of the current local calendar month through now.

### Last Three Months

A rolling interval starting three calendar months before now.

### Last Six Months

A rolling interval starting six calendar months before now.

### Year to Date

From January 1 of the current local calendar year through now.

### Last Twelve Months

A rolling interval starting twelve calendar months before now.

### All Time

From the earliest stored record through now.

Implement all date calculations in one testable component:

```swift
protocol DateRangeCalculating {
    func range(
        for period: UsagePeriod,
        now: Date,
        calendar: Calendar
    ) -> DateInterval?
}
```

Do not scatter date arithmetic throughout view models.

---

## MVP User Interface

Use one main window with a sidebar or segmented control.

### Dashboard

Display:

- Selected period.
- Total data usage.
- Downloaded data.
- Uploaded data.
- Monitoring status.
- Current network.

Example:

```text
This Month

Total       84.2 GB
Downloaded  79.6 GB
Uploaded     4.6 GB

Current network: eduroam
Monitoring: Active
```

### Applications View

Display a table with:

```text
Application | Download | Upload | Total
```

Sort by total bytes descending by default.

Selecting an application may show its usage grouped by network.

### Networks View

Display a table with:

```text
Network | Download | Upload | Total
```

Sort by total bytes descending by default.

Selecting a network may show usage grouped by application.

### Permission State

When monitoring is unavailable, show:

- What permission or approval is needed.
- Whether the extension is installed.
- Whether it is enabled.
- A button to start the appropriate activation flow.
- A retry button.

Do not show an empty dashboard that could be mistaken for zero usage when the extension is inactive.

---

## UI Rules

Keep the MVP interface simple.

Use:

- Native SwiftUI controls.
- Native tables or lists.
- `ByteCountFormatter` for data sizes.
- A single period picker shared across screens.
- Clear empty states.
- Clear monitoring state.

Do not add:

- Custom design systems.
- Animated backgrounds.
- Excessive gradients.
- Multiple chart types.
- Onboarding carousels.
- Marketing pages.
- Decorative illustrations.

The app should look like a small macOS utility.

---

## Data Formatting

Use decimal byte formatting unless the product requirements later specify otherwise.

Examples:

```text
950 KB
1.4 MB
12.8 GB
1.2 TB
```

Centralize formatting:

```swift
enum UsageFormatting {
    static func bytes(_ value: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .decimal
        return formatter.string(fromByteCount: value)
    }
}
```

Never convert byte counts to `Double` before storage.

---

## Persistence Rules

Use a shared App Group container.

Example group identifier:

```text
group.com.example.Sume
```

Replace the example with the project’s actual reverse-domain identifier.

Both the application and extension must use the same App Group entitlement.

### Write Strategy

The extension should:

1. Accumulate deltas in memory.
2. Merge deltas with the same app, network, and day.
3. Flush periodically.
4. Flush when a flow ends.
5. Flush when the extension is stopping, when possible.

Do not write on every packet or tiny callback.

### Failure Strategy

When persistence fails:

- Log the error.
- Keep a bounded in-memory buffer.
- Retry later.
- Never block network traffic because usage persistence failed.
- Never crash intentionally.

---

## Concurrency

Prefer Swift concurrency.

Use:

- Actors for mutable shared state.
- `@MainActor` for UI view models.
- `Sendable` domain values.
- Structured concurrency.
- Explicit cancellation.

Avoid:

- Global mutable variables.
- Unprotected dictionaries shared across callbacks.
- Detached tasks unless necessary.
- Blocking the Network Extension callback thread.
- Performing database compaction or expensive aggregation inside a flow callback.

---

## Privacy

The MVP may store:

- Application bundle identifiers.
- Application display names.
- Network names.
- Interface types.
- Uploaded byte totals.
- Downloaded byte totals.
- Daily timestamps.

The MVP must not store:

- Packet payloads.
- URLs.
- Domain names.
- DNS queries.
- IP-address history.
- Usernames.
- Passwords.
- Cookies.
- Message content.
- Browser history.

Do not add telemetry or analytics.

All usage data remains on the Mac.

Include a visible “Delete All Usage Data” action in settings or the dashboard.

---

## Logging

Use `OSLog`.

Define categories such as:

```text
extension
flows
persistence
network
permissions
ui
```

Never log:

- Packet contents.
- Complete URLs.
- Credentials.
- Sensitive network configuration.
- High-volume per-packet messages in release builds.

Useful logs include:

- Extension activation state.
- Monitoring start and stop.
- Flow registration failures.
- Persistence failures.
- Network identity changes.
- Number of aggregated records flushed.

---

## Error Handling

Use typed errors where they improve clarity.

Example:

```swift
enum UsageStoreError: Error {
    case sharedContainerUnavailable
    case persistenceInitializationFailed
    case writeFailed
    case readFailed
}
```

Rules:

- Never use `try!`.
- Avoid force-unwrapping values obtained from system APIs.
- Do not silently discard failed writes.
- Show actionable UI messages for permission failures.
- Log technical context without exposing private data.

---

## Testing Requirements

At minimum, add unit tests for:

### DateRangeCalculator

Test:

- Today.
- Month-to-date.
- Year-to-date.
- Rolling three-month ranges.
- Rolling six-month ranges.
- Rolling twelve-month ranges.
- Leap years.
- Month boundaries.
- Year boundaries.
- Daylight-saving transitions where relevant.

Use fixed dates and calendars.

### UsageAggregator

Test:

- Combining download and upload counts.
- Grouping by application.
- Grouping by network.
- Filtering by date interval.
- Sorting by total usage.
- Unknown applications.
- Unknown networks.
- Empty input.
- Large `Int64` values.

### FlowTracker

Test:

- Initial counters.
- Positive counter changes.
- Counter reset.
- Duplicate samples.
- Flow termination.
- Batched flushes.
- Concurrent flows.

### Persistence

Test:

- Insert.
- Update existing daily aggregate.
- Query by date range.
- Delete all.
- Restart and reload.
- Concurrent reads and writes where practical.

Do not require an active Network Extension entitlement for ordinary domain-layer unit tests.

---

## Coding Style

Follow standard Swift naming conventions.

Prefer:

```swift
struct UsageSummary
func loadUsage(for period: UsagePeriod)
var downloadedBytes: Int64
```

Avoid abbreviated names such as:

```swift
struct USum
func ld(_ p: P)
var dl: Int64
```

Additional rules:

- Keep files focused.
- Prefer small value types.
- Use protocols at system boundaries, not for every type.
- Avoid unnecessary generic abstractions.
- Avoid huge view models.
- Add documentation comments for system-extension behavior and non-obvious platform constraints.
- Keep comments focused on why, not what.
- Run SwiftFormat or SwiftLint only if the project explicitly adopts it. Do not add either tool solely for the MVP.

---

## Build and Signing

Agents must treat signing and entitlements as first-class project requirements.

Expected capabilities include:

- Network Extension.
- System Extension when required by the distribution model.
- App Groups.

Both the host application and extension must use compatible:

- Bundle identifiers.
- Signing teams.
- Provisioning profiles.
- Entitlements.
- App Group identifiers.

Do not commit:

- Personal signing certificates.
- Provisioning profiles.
- Developer account credentials.
- Private keys.

Document manual Apple Developer account steps in `README.md`.

---

## Implementation Order

Follow this order unless there is a concrete reason not to:

### Phase 1: Pure Domain Layer

Implement:

- Models.
- Date-range calculation.
- Usage aggregation.
- Byte formatting.
- In-memory usage store.
- Unit tests.

### Phase 2: Persistence

Implement:

- Shared-container resolution.
- SwiftData or another local persistence implementation.
- Daily aggregation.
- Delete-all behavior.
- Persistence tests.

### Phase 3: Basic UI

Implement:

- Dashboard.
- Application table.
- Network table.
- Period picker.
- Empty states.
- Mock data previews.

At this stage, the UI must run without the Network Extension.

### Phase 4: Network Identification

Implement:

- `NWPathMonitor`.
- Interface detection.
- Network identity fallback.
- Network-change observation.

### Phase 5: Extension Setup

Implement:

- Extension target.
- Entitlements.
- Activation manager.
- Permission-state UI.
- Pass-through filter behavior.

At the end of this phase, all traffic must still work normally.

### Phase 6: Flow Attribution and Accounting

Implement:

- Flow application identity.
- Flow lifecycle.
- Byte accounting.
- Batched persistence.
- Host-app refresh.

### Phase 7: MVP Validation

Verify:

- Safari download appears under Safari.
- Another application appears separately.
- Traffic on home Wi-Fi is separated from `eduroam`.
- Restarting the host application preserves totals.
- Switching networks does not overwrite earlier data.
- Disabling the extension produces an explicit unavailable state.
- Network traffic continues if storage fails.

---

## Definition of Done

The MVP is complete when:

1. The app builds without warnings introduced by project code.
2. The extension can be installed and activated on a development Mac.
3. All observed flows are allowed.
4. Usage is attributed to applications when the system provides an application identity.
5. Usage is associated with the active network.
6. Download and upload totals persist locally.
7. The dashboard supports all required reporting periods.
8. Application and network summaries are available.
9. Data survives application restarts.
10. The user can delete all collected data.
11. Core date and aggregation logic has unit tests.
12. The README explains entitlement and permission requirements.
13. The UI clearly distinguishes:
    - No usage.
    - Monitoring disabled.
    - Permission missing.
    - Extension error.
14. The app does not store traffic contents, URLs, or domain history.

---

## Agent Operating Rules

When modifying this repository:

1. Read this file before making architectural changes.
2. Inspect existing code before creating replacement implementations.
3. Keep the project buildable after each meaningful change.
4. Make the smallest change that completes the requested behavior.
5. Do not expand the product beyond the MVP scope.
6. Do not invent Network Extension APIs.
7. Verify API availability against Apple documentation and the deployment target.
8. Clearly document any capability that cannot be implemented due to entitlement or API limitations.
9. Do not simulate working byte accounting and present it as real data.
10. Preserve user privacy.
11. Add tests for new aggregation or date logic.
12. Avoid adding external dependencies.
13. Never block traffic due to a monitoring or storage error.
14. Do not modify signing-team values unless explicitly requested.
15. Do not commit secrets or machine-specific provisioning data.

---

## Commands

After the Xcode project exists, agents should use commands equivalent to:

```bash
xcodebuild \
  -project Sume.xcodeproj \
  -scheme SumeApp \
  -destination 'platform=macOS' \
  build
```

For tests:

```bash
xcodebuild \
  -project Sume.xcodeproj \
  -scheme SumeApp \
  -destination 'platform=macOS' \
  test
```

List schemes when uncertain:

```bash
xcodebuild \
  -project Sume.xcodeproj \
  -list
```

Do not claim the project builds unless the relevant command succeeds.

---

## MVP Acceptance Scenario

A successful manual test should look like this:

1. The user launches Sume.
2. The app explains that a network-monitoring extension must be enabled.
3. The user approves and starts monitoring.
4. The current network appears as `eduroam`.
5. The user downloads a test file in Safari.
6. Safari appears in the application list with increased downloaded bytes.
7. `eduroam` appears in the network list with the same increase.
8. The user switches to home Wi-Fi.
9. New usage is recorded under the home network without changing the earlier `eduroam` total.
10. The user selects:
    - Today.
    - Month to date.
    - Last three months.
    - Last six months.
    - Year to date.
    - Last twelve months.
    - All time.
11. The displayed totals match the stored daily records.
12. The user restarts the application and the values remain available.

---

## Future Features

These ideas may be documented but must not be implemented as part of the MVP:

- Menu-bar widget.
- Usage notifications.
- Monthly data budgets.
- Export to CSV.
- Charts and trends.
- Per-hour statistics.
- Domain-level aggregation.
- iCloud synchronization.
- Multiple Mac synchronization.
- Cost estimation.
- Automatic network aliases.
- Application categories.
- Launch at login.
- Historical data import.
- Traffic blocking.