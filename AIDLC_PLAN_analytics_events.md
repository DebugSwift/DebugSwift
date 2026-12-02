# AIDLC Plan: Analytics events in the Event Timeline

Source: "DebugSwift contribution: analytics events in the Event Timeline" (claude.ai artifact JZhXyfWWy8WJ8SLpbM39bX).
Checked against local `main`: `DebugDomain` has 6 cases, `DebugEvent` has id/timestamp/domain/summary, `EventBusSubscriber` is internal, `EventBusTests.swift` and `PULL_REQUEST_TEMPLATE.md` exist.

---

## Inception

**Intent:** Apps can send their own analytics events into DebugSwift's Event Timeline, and any event can be opened in a detail screen. An opt-in capture for common SDKs follows.

**Gate 0 (before anything else):** Get the lead's / Portonics' approval to contribute. Do this before the issue is posted.

### User stories
- **US1:** As a developer, I call `DebugSwift.Events.log(...)` and see the event in the timeline.
- **US2:** As QA, I filter by an Analytics chip and search by name or property value.
- **US3:** As QA, I tap an event and see its source, time and JSON payload, and can copy it.
- **US4:** As a developer, I enable `captureSDKs` and get events without changing my code.

### Risks to settle with the maintainer in the issue
- Adding `case analytics` to the public, `CaseIterable` `DebugDomain` can break consumers' exhaustive `switch` statements. The doc calls the change "source-compatible", which is only true for `DebugEvent`. Name this risk in the issue.
- Swizzling third-party SDKs (part 2) is a stronger change. The Facebook selector is private and may break on SDK updates. Offer it as a separate PR.
- Upstream issue #467 (iOS 15/16 launch crash): add no new SwiftData types.
- Confidentiality: nothing in the issue, PR or code may contain company names, event names or tokens.

### Units of work (each shippable on its own)

| Unit | Scope | Doc steps |
|---|---|---|
| U1 | Model: `.analytics` domain, optional `title`, `source`, `properties` on `DebugEvent` | 1 |
| U2 | Thread-safe publish, listeners notified on main, public `DebugSwift.Events.log` and `isEnabled` | 2, 3 |
| U3 | Timeline UI: Analytics colour and chip, tap to open the detail screen | 4 |
| U4 | `EventDetailViewController`, JSON highlighter, copy button | 5 |
| U5 | Opt-in SDK capture (separate PR if the maintainer prefers) | 6 |
| U6 | Example app button, README section, PR template | 7 |

**Gate 1 (human approval):** Post the issue and wait for the maintainer's answer on the API and the PR split. No construction before this.

---

## Construction

Each unit is one short "bolt": tests first, then implementation, then review.

1. **Bolt U1+U2**
   - Tests first: old init still compiles; sorted and stringified properties (including nil, NSNull, nested dictionaries); no-op when disabled; concurrent logging from many queues; buffer capacity.
   - Then implement. Write the code fresh; do not copy files from the app.
2. **Bolt U3+U4**
   - Tests for filtering and search, plus highlighter tests for quotes, backslashes, newlines, numbers, bools and null.
   - Then the UIKit screens, using the same 12 pt monospace style as the network body viewer.
3. **Bolt U6:** Example app button, README with a screenshot taken from the Example app, PR template filled in.
4. **Bolt U5** (only if the maintainer agrees): tests use a fake ObjC class with the same selector; a missing class must be skipped without a crash.
5. **Quality gates per bolt:** SwiftLint, `make` targets and Example tests pass locally. Add the `// MARK: - Event Timeline` header. UIKit only.
6. **Gate 2 (human review):** Review the diff for brand leaks and the personal-email commit setup before pushing.

---

## Operations

- Open PR 1 (U1–U4, U6) with "Closes #issue", then PR 2 (U5) if wanted. Watch CI and respond to review.
- After the upstream release:
  1. Check #467 is fixed (our minimum is iOS 16).
  2. Bump DebugSwift from 1.19.0 in `project.pbxproj` and `Package.resolved`; update `AI/dependencies.md`.
  3. Set `captureSDKs` in `DebugToolingManager`.
  4. Delete local `AnalyticsEventLog`, `AnalyticsEventsViewController` and their tests; update `AI/integrations.md` and `AI/WORK_LOG.md`.
- If the SDK part is rejected, keep our own `AnalyticsEventCapture`.
