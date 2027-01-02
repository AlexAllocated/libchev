# libchev

Private, embedded Lua utilities for World of Warcraft addons. Each addon loads its own copy into its loader namespace. There is no global registry, shared mutable state, or runtime replacement of another addon's library.

libchev provides bounded structured logs, capped counters, diagnostic reports and a copy window, local chat tips, welcome announcements with feedback links, callback error containment, generation fences, deferred work with injected policies, and a fixture-based test runner. Quest, poison, nameplate, secure-boundary, and lifecycle decisions belong to consumers.

`NewWelcomeController(policy)` announces once per controller lifetime. Consumers supply their version reader, chat writer, supported-client text, settings command, fixed CurseForge/GitHub URLs, unique link type, public link-registration adapter and UI restriction/ownership policy. `Announce()` emits clickable labels only after successful registration; otherwise it prints full URLs. `HandleLink(link)` accepts only the two exact registered link strings, never arbitrary URL payloads or foreign link/context tables. Each controller owns a separate compact copy window, and denied UI falls back to the fixed URL in chat. Registration and login timing remain consumer decisions. Recreate the controller for a new login/UI session; no SavedVariables are used.

## Embed an immutable revision

From a libchev checkout:

```sh
python3 scripts/vendor.py /path/to/YourAddon --ref HEAD
python3 scripts/vendor.py /path/to/YourAddon --check
```

For a verified provisional `Libs/LibTogether` embed, add `--migrate-legacy` to compare its bytes with its exact historical Git revision before migration. Edited or unverified legacy copies are preserved and refused.

The vendor tool records the exact Git revision and SHA-256 of every embedded file. It refuses changed files and unsafe destinations. Commit the generated manifest with the consumer. Tags are immutable; fixes receive new versions.

Place these entries before your own modules in the addon's TOC:

```text
Libs\libchev\libchev.lua
Libs\libchev\Runtime.lua
Libs\libchev\Debug.lua
Libs\libchev\DebugWindow.lua
Libs\libchev\ReportWindow.lua
Libs\libchev\DiagnosticWizard.lua
Libs\libchev\AddonShowcase.lua
Libs\libchev\PortfolioCatalog.lua
Libs\libchev\PortfolioFilms.lua
Libs\libchev\Presets.lua
Libs\libchev\VideoPlayer.lua
Libs\libchev\TiledFilm.lua
Libs\libchev\ReleaseFilm.lua
Libs\libchev\SelfTests.lua
Core.lua
```

```lua
local _, namespace = ...
local LibChev = assert(namespace.LibChev)
local log = LibChev.NewLog()
LibChev.AppendLog(log, "Addon initialized", "CORE")
```

The core exports `VERSION = "1.18.1"` and `API_VERSION = 1`. Optional modules extend only that same private object. Never load the library via a separate addon or publish the object in a global registry. Different embedded versions may coexist in either addon load order.

## More Addons by Chev

Use `NewPortfolioWindow(UIParent, options)` for the fullscreen browser. The screen anchors stay fixed and the reader reflows on size changes without a polling loop. Provide `dismiss` and `scale` callbacks for a managed host with its own close action and preferred zoom. Embed `CreateAddonPortfolio(parent, options)` at x,y with an explicit width and height for a bounded panel. Provide the host ID, locale, UI factory, loaded-state adapter, localized title, loaded, copy and hint labels, local media directory, play and stop callbacks. Standalone hosts can pass a named child of the portfolio window as `options.escape` and register that child in `UISpecialFrames`. The fullscreen browser dims the background, draws a gold line and reveals the reader from the center over 350 ms. Close and Escape reverse the effect over 220 ms. The reader stays at full size inside a temporary clipping region. Only the reader root runs an update script during transitions. Rapid reopening reverses the current animation. Direct hides and combat teardown stay immediate. The game’s motion sickness setting, a host `reduceMotion()` callback or unavailable child clipping skip both transitions. Use `PortfolioCinema` for the standard player. Keep the window and player local to each host. Open on the first other project and keep explicit selections on reopen. The project tabs page independently of the feature list. The introduction, film and copy controls stay in view while the list scrolls. Adding a listing requires an ID, command and slug in AddonShowcase.lua, a spec and localized articles in PortfolioCatalog.lua and a local icon. Omit poster and duration for projects without a film.

Call NewAccountIntro(account, character) after legacy migration and before adding defaults. Only a host with its own introductory reel and empty saved settings receives a session ticket. On a safe first welcome, call intro:Start(env, resume) once. If it returns false, continue setup immediately. A finish or dismissal calls resume once. Call intro:Close() on teardown or combat. Keep the ticket separate from the preset and patch notes lifecycle. Never persist it or reconstruct it from a missing flag on an existing installation.

Only the selected film creates its timeline and player. To refresh local assets run `python3 scripts/portfolio.py --quest-master /path/to/approved/master.mp4` in this sibling checkout. This exports stills, local reel factories and a hashed inventory. All hosts use the same LibChev tiled player. QT supplies its localized sheets, captions, volume mixes and saved preferences. Other hosts include only the English data and one mix. The Lua 5.1 exporter reads the three generated data files, remaps referenced sprites and tiles and never reads feature code.

### Video appearance

The default player uses a neutral slate frame, white controls and a blue highlight. Each private embed can call `LibChev.SetVideoSkin({frame=p.deep, button=p.surface, text=p.ink, muted=p.muted, accent=p.accent, track=p.line})` with normalized RGB triples. Omitted roles use the defaults. Call it again on a theme change or pass nil to reset. Existing players and standard poster controls repaint immediately without restarting the film. A custom footer can use `LibChev.BindVideoColor(label, "text", "SetTextColor", ui)` with the same optional managed UI owner as its player. The skin never tints film frames or custom poster images. Rebuild the neutral masks with `python3 scripts/build_video_chrome.py`.

Use a trailing backslash on the host-local media directory in options.media. Supply options.audioAPI, locale and optional onVolume and onSubtitles callbacks to NewTiledVideoPlayer(options, reel). The reel contains picture, audio and captions tables. SetFilmLocale switches all three tracks together and falls back to enUS.

ChocolateBars supplies its existing QuestTogether reel to the shared player. Keep these independent from release films. Do not include MP4s in game packages.

### Legacy single cards and other optional components

For optional shorts in patch notes, see [Release films](docs/RELEASE_FILMS.md). Vendor the matching offline review tool with `--film-tool`. Each addon loads its own approved data after `ReleaseFilm.lua`.

Load `Presets.lua` for `NewPresetChooser(policy)`. Each consumer supplies ordered definitions, a default id, a localized custom label, scalar values and readers, plus its own pending, available, ready, open and commit callbacks. Bind host-styled cards once with optional previews and detail buttons. Begin each session with the current profile. Only Apply and deliberate first-run Dismiss commit settings. Retry Welcome from the host scheduler while it returns false.

Load `AddonShowcase.lua` to offer a settings card. Call `CreateAddonShowcase(parent, options)` once on demand. Supply a catalog `id`, host-local `icon`, translated `subtitle`, `loaded`, `hint`, up to three `features` pairs of icon path and copy, a styled single-line `link` edit box, a `label(role, text)` factory, and an `isLoaded(id)` adapter. Use an optional `canEdit()` to check host restrictions. The host provides the heading, action buttons and dismissal.

Use `card:Layout(x, y, width)` with at least 442 units of width and 283 of height for three rows. Call `card:Refresh()` when shown, `card:SelectLink()` for the copy action and `card:ClearFocus()` on hide. Only built-in project IDs have a CurseForge address. Selection leaves the clipboard and opening a browser to the player. The featured addon can be absent.

## One debug interface across addons

`NewDebugController` owns the shared log/search/category model, test execution and results, diagnostic exports, command dispatch, and one console implementation. Every addon gets the same draggable, resizable UI with copy, clear, reload, run tests, diagnostics, category selection, fuzzy/quoted search, and scroll-to-latest behavior. Adapters supply owned stores/settings, isolated tests, domain diagnostics, and restriction policies. The library never chooses quest, nameplate, or poison behavior.

Call `controller:HandleCommand(command, ...)` for debug commands and `controller:Append(text, category)` for events. Programmatic `RunTests(reverse)` remains headless; user commands and the Run Tests button explicitly present results. See the [shared debug contract](docs/DEBUG_CONTRACT.md) for every adapter field and method.

To keep in-game tests responsive, return a `schedule(callback)` adapter from `policy.testOptions(reverse,present)`. Presented runs then execute one complete isolated case per later frame, show bounded progress, and retain a final summary. Keep individual live cases short and select expensive simulations only for offline runs with `include(case)`. `RunTests` without this opt-in remains synchronous. Suite hooks must not keep fixtures or temporary live-state changes installed between frames.

Shared user-facing strings can use the consumer's optional `policy.translate(text)` callback. English remains the fallback, and internal category/diagnostic keys and raw logs stay unchanged. See the [localization contract and source catalog](docs/LOCALIZATION.md).

## Ownership and safety

All stores, configuration tables, keys, fixtures, adapters, and callbacks must belong to the calling addon. Foreign values may enter primitive sanitizers (`CanAccess`, `Text`, `Number`, `Category`); no foreign table traversal, recursive dump, or `__tostring` is supported. `CanMutateOwnedRegion` applies only to a region the addon created and owns; it does not establish ownership.

The library never patches Blizzard globals, frames, mixins, shared API tables, or global error handlers. `pcall` and `GuardCall` contain errors; they are not taint barriers. Consumers supply fail-closed restriction checks and decide when observed data or engine operations are safe.

See [API contracts](docs/API.md) and [validation and release checklist](docs/VALIDATION.md).

## Tests

```sh
lua tests/test.lua
lua tests/test.lua . reverse
lua tests/test_runtime.lua
python3 -m unittest discover -s tests -p 'test_*.py'
find . -name '*.lua' -exec luac -p {} \;
git diff --check
```

Lua 5.1 is supported. CI checks 5.1 and 5.2. `tests/` contains offline engine simulations and must never appear in an addon TOC. `SelfTests.lua` supplies detached pure checks suitable for a consumer's in-game runner; it creates no frames, timers, hooks, saved variables, or live-state mutations.

Offline success does not establish Retail or Classic/Forever runtime safety. Live client validation is tracked separately.

MIT licensed.

## Feature runtime

Load Runtime.lua after libchev.lua. Each consumer constructs its own
`NewRuntime(policy, definitions, host)`. Definitions declare a name, a list of
dependencies and a start function receiving a private scope and the host.
The host supplies now() in seconds and optionally wake(absoluteDeadlineOrNil),
profile() in ms, budget in ms, maxJobs and error(feature, error, key).
Wake must arrange a later Flush(), never call back inline. Stop() cancels
jobs and releases Own(cleanup) callbacks in reverse dependency order.

Keep mutable data in the owning closure. Store(topic, initial) returns its
only writer. Expose scalars or immutable projections through Select(source,
topic, project). Changed(topic) invalidates derived values and queues On
subscribers in dependency order. Batch combines synchronous edits. At(key,
deadline, effect) keeps the earliest deadline, After(key, delay, effect)
replaces it, and Cancel(key) retires it. Effects receive scope and current
time. Immediate work scheduled during a drain runs on the next drain.
A subscription cannot repeat within its own notification chain, including
across drains. An independent change starts a fresh chain. Test the same
feature definitions against two independent clocks before introducing a
new shared facility.
No Blizzard data or mutable tables should be exchanged between addons.
