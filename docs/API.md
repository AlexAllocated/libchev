# API version 1

Load `libchev.lua` first, then `Debug.lua` and `DebugWindow.lua` for the common console, then optional `ReportWindow.lua` and `SelfTests.lua`, with the same addon loader namespace. Capture `namespace.LibChev` locally. All arguments described as owned below must be private addon values; passing a foreign table is outside the contract.

## Primitives, logs, and reports

- `CanAccess(value)` gates available client accessibility/secret queries. Failed or nonboolean queries deny access. Absent queries support older clients; this is not a restriction-policy decision.
- `IsSlashAliasAvailable("/alias"[, env])` checks secure commands, emotes, chat types, and pending and imported slash commands, case-insensitively. Call once at login before registering an optional shortcut. The caller owns its full command and handler. The optional environment is for isolated tests. No table is written or command executed.
- `Text(value, fallback)` accepts accessible primitive values; other types get a type marker or owned string fallback. It never invokes foreign `__tostring`.
- `Number(value)` returns accessible finite numbers; other inputs return nil.
- `Category(value, fallback)` normalizes an accessible string to a bounded uppercase identifier.
- `NewLog()` returns an owned dense history. `AppendLog(store, text, category, elapsed, limits)` records a monotonic sequence and drops oldest entries to honor line/character bounds. Limits: `maxLines`, `maxChars`, `maxEntry`. `FormatEntry(entry)` formats an owned entry.
- `NewCounters()`, `Count(store, reason, maxReasons, maxCount)`, `CounterSnapshot(store)` provide bounded reasons/counts and sorted detached snapshots. Reasons are owned static identifiers, never names, GUIDs, or arbitrary API text. Sampling policy belongs to the consumer.
- `NewReport(maxChars)` returns `Add(label, value)` and `Text()` methods, bounded by total characters. `DiagnosticReport(addon, version, environment)` adds common addon/library/client headers.
- `ReadEnvironment(api)` calls owned `GetBuildInfo` and `GetLocale` adapters and sanitizes only their primitive results. Pass an owned adapter table, not a Blizzard API table.

## Callback and lifetime utilities

`GuardCall(callback, onError, ...)` preserves argument/result nil holes and returns the `xpcall` success flag and results. Errors are sanitized and bounded; an available `debugstack` is appended. It never installs an error handler. Consumers whose diagnostics prohibit error payloads should discard detail and record a static reason in `onError`.

`WeakKeys()` returns an owned weak-key table. `Advance(owner, key)` advances an owned generation. `Fence(owner, keys, callback)` snapshots multiple generation fields and silently rejects stale invocations; its key list is copied. Consumers advance generations at their own lifecycle boundaries.

## Deferred work

`NewWorkState()` creates private `entries` and `generations` tables. `WorkKey(workClass, key)` uses an owned nonempty string class and an owned nil/string/boolean/finite-number key. Other key types are rejected. Numeric keys preserve double precision; separator and primitive-type collisions are avoided.

The owned policy contains:

| Field | Contract |
| --- | --- |
| `getState()` | Return current owned work store. Replace the store to invalidate old callbacks. |
| `enabled()` | Return true only when background work is enabled. |
| `blocked(workClass)` | Return true for restricted, unknown, or failed restriction checks. |
| `invoke(class, key, reason, callback)` | Perform domain checks and contain callback errors, commonly with `GuardCall`. |
| `delay(seconds, callback)` | Optional injected scheduler. |
| `defaultDelay(workClass)` | Optional finite delay. |
| `allowImmediateWhenDisabled` | Explicit opt-in for immediate user actions only; never enables parked/background work. Use a separate policy for that work class. |

Adapters are trusted, synchronous policy functions: they must not throw or mutate the work store during a query. The library does not guess engine safety or retry indefinitely.

`ScheduleWork(policy, class, key, callback, delay, reason)` replaces prior work for the same key. A callback runs only while both the original store and original entry remain current, enabled, and unblocked. The injected timer marks delayed work due only when its callback fires. Due work that is blocked or disabled parks until the consumer flushes it. A flush before that timer fires leaves the original timer and entry untouched. Completed entries remove generation bookkeeping.

`RunOrDeferWork(...)` invokes immediately when allowed, otherwise parks work and returns false. An immediate invocation supersedes pending work for that key. `FlushWork(policy, reason)` snapshots pending entries, skips replaced/consumed entries, and stops if the store or enabled state changes. Queue capacity and flush triggers belong to consumers; this is not an unbounded input ingestion API.

## Diagnostic copy window

`OpenReportWindow(owner, text, policy)` uses `owner.diagnosticsWindow` for a single unnamed owned window. Reserve this field for the library. Its policy supplies `restricted()`, `canMutate(region)`, `createFrame(...)`, `parent`, and `title`. Policy callbacks must remain valid for the lifetime of the window and reflect current restrictions.

A restriction answer must be exactly false, and mutation permission exactly true; failures/unknown answers deny. Guards run before initializing every child and during callbacks after opening. Only the parent reference is passed to frame creation; it is never modified. Text is bounded to 32,768 characters, selected for copying, and scrollable. The function returns false when denied; the consumer chooses its fallback. The window may remain visible while restrictions prevent mutation or closing.

## Tests

`RunTests(cases, options)` accepts an owned array of `{name, run}` records (`fn` is also accepted). It snapshots registration and options, runs optional `setup(case)` and `run(callback, fixture)`, and always attempts `teardown(fixture, case)`, including failed setup/body. Options also include `reverse`, `include(case)`, and `onFailure(failure)`. The selection predicate receives a shallow copy of each registration, including consumer metadata, and false/nil excludes that case. Teardown must tolerate a nil fixture. Results contain `total` (selected cases), `passed`, `failed`, `completed`, `skipped`, `status`, and detached `failures`. `AssertEqual` and `TestSummary` standardize assertions and reporting. The synchronous API remains synchronous regardless of scheduler options.

`NewTestRun(cases, options)` (1.3.0) provides the same mechanism incrementally. Its `result` starts with `status="running"`; `Step()` runs one complete setup/body/teardown and returns `executed,result`. It never yields inside a fixture. After the last selected case, status becomes `"complete"` and further steps do nothing. `Cancel()` sets `"cancelled"`, retains completed outcomes, and records how many selected cases remain in `result.cancelled`. Reentrant steps are ignored. Registration and options are copied before execution; nested consumer metadata is not deep-copied. Consumers that need live scheduling should normally use the shared debug controller rather than duplicating lifecycle and presentation logic.

`SelfTests()` returns fresh private cases. Consumers can register them alongside safe addon checks. Engine mocks, global replacement, live addon state resets, and offline library tests are forbidden in in-game loaders.

## Shared debug console

Version 1.1.0 adds `NewDebugController` and one guarded console view used by all three consumers. See [the complete controller contract](DEBUG_CONTRACT.md). The older `OpenReportWindow` remains available for standalone bounded copy windows; it is no longer the addon debug console. Shared tests include three extra controller checks when `Debug.lua` is loaded (13 pure checks total).

## Optional localization

Version 1.2.3 accepts an optional plain `policy.translate(text)` on debug, report and welcome controllers. Missing, throwing, inaccessible or non-string translations fall back to the original English. `Translate(policy, text)` and `TranslateFormat(policy, format, ...)` are available for consumers; `TestSummary(result, policy)` also accepts this policy. Internal categories, protocols, diagnostic keys and raw logs are unchanged. See [the callback contract and complete English catalog](LOCALIZATION.md).

Version 1.2.4 adds `CanDismissOwnedRegion(region, policy)` for Hide/ClearFocus only. It still requires an accessible, nonprotected, nonforbidden region, an explicit consumer `canMutate` approval, and a readable boolean restriction result. A known active restriction blocks opening and layout, but does not trap an already-open owned window.


## Owned native scrollbars (1.3.1)

`GuardOwnedScrollBar(scrollBar, canMutate)` is supplied by `DebugWindow.lua`.
Call it once, immediately after creating an addon-owned `MinimalScrollBar`, while
creation/mutation is permitted. Never pass a Blizzard-owned or shared frame.
`canMutate(region)` must return exactly true only when each supplied owned region
is currently safe to mutate; failed/unknown queries fail closed. The predicate
owns lifecycle and restriction decisions, but must allow hidden geometry updates.

The function returns `canUse(), stop()`. Check `canUse()` before your native
programmatic scrollbar updates; call `stop()` when hiding or retiring the control.
`stop()` cancels held scrolling immediately when allowed or records cancellation
for the next permitted update/event. Native mouse input and held-scroll updates
are independently gated on visibility. Normal percentage synchronization and
layout remain available while hidden.

The adapter preserves native scripts and guards the owned instance's event
dispatch, including EventButton intrinsic postcalls and dynamically installed
track release/update handlers. It also releases pressed artwork after deferred
cancellation. Shared Blizzard mixins and global frames are never modified.

## Local chat tips

Call `LibChev.UseTips(owner, policy)` once per addon before login. The library creates no frames, events or global links. Each addon supplies its own icon texture path, translated label and catalog. Each catalog row needs a unique stable string `id` and translated plain `text`. Optional `feature` and `menu` requirements are checked against the caller's capabilities.

- The adapters `catalog`, `label`, `active`, `startup`, `store` and optional `capabilities` take the calling instance. `active` permits manual draws. `startup` adds the automatic login preference. `store` returns that addon's account table. Optional `random` receives the instance and maximum index.
- `post` receives the instance and formatted text. Return true after a successful local print to advance `hintPool` in the store. A refill avoids the last ID if possible. Existing progress survives catalog additions and locale changes.
- Call `owner:ScheduleStartupHint()` on login. `schedule` receives the instance, cancellation owner, callback and delay in seconds. Queue zero delay for the next frame and return whether the queue accepted it. Up to two retries follow two seconds apart. Manual `owner:ShowHint()` uses the same rotation even with automatic tips disabled.
- For navigation, supply `actions`, a unique lowercase `linkType`, and `canOpen`. Each fixed action has a label callback, a run callback and an optional feature. Register your own local click handler. Pass only the action ID to `HandleHintActionLink`. `ParseHintActionLink` checks a full link payload. Unknown, inaccessible or restricted actions cannot run. Optional `canAccess`, `tooltip` and `onError` adapters support client-specific guards and diagnostics.

## Patch notes without Discord

Omit discordURL when using UsePatchNotes without a support invite. No Discord callbacks are needed. CreatePatchNotesDiscordButton returns nil and OpenDiscordSupport returns false. Configured invites still require a valid discord.gg URL and the host access policy.
