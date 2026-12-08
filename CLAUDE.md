# Buddr

Buddr is a small native macOS desktop buddy: a pixel-art character – the buddy, so far a sheep – sitting in a corner
of the screen that reacts to the state of AI coding agents running in [herdr](https://herdr.dev), in herdr-core (`hc`, the terminal runtime behind
herdr-app) or in [Rex](https://www.superlogical.com/rex). One character shows the aggregated state of all agents. It is information only – it never focuses,
attaches to, or sends anything to agents.

## Commands

```bash
make build    # xcodebuild Debug build into build/DerivedData
make test     # Swift Testing unit tests (hosted by the app)
make coverage # tests + line coverage report of the app target (result bundle build/Test.xcresult)
make run      # build, kill a running instance, open the app
make install  # Release build into ~/Applications (INSTALL_DIR=…), restart it; make uninstall removes it
make release  # signed, notarized zip in build/release from a commit tagged v<version> (see "Releasing")
make publish  # that zip as a draft GitHub release of the pushed tag
make measure  # CPU, wakeups, power and memory of the running app (scripts/measure.swift; ARGS="…")
make screenshots # the README images in docs/images, rendered from the app's code (scripts/screenshots.swift)
make previews BUDDY=<id> # every clip of a buddy as GIFs in build/previews (scripts/previews.swift; VARIANTS=…)
make format   # xcrun swift-format, in place
make lint     # xcrun swift-format lint --strict
make clean    # rm -rf build
```

Run `make lint test` after every change. `CONFIG=Release make build` builds Release.

CI (`.github/workflows/ci.yml`, GitHub Actions on pushes to `main` and pull requests) runs `make lint`,
`make coverage` and `CONFIG=Release make build` in one job; the steps run even after an earlier one fails, and the
result bundle is uploaded when something fails. It uses the `xcode-27` runner image (a preview; `macos-26` only has
Xcode 26). `.github/workflows/homebrew.yml` updates the Homebrew cask when a release is published (see "Releasing").

## Toolchain and project

- Xcode 27 / Swift 6.4, deployment target macOS 14, Swift 6 language mode (complete strict concurrency).
- `Buddr.xcodeproj` is hand-written (`objectVersion = 77`) with file-system synchronized root groups for `Buddr/` and
  `BuddrTests/`: new files are picked up automatically, do not add file references to `project.pbxproj`. Edit the
  pbxproj only for build settings / targets; keep object IDs in the `B0DD…` scheme.
- Shared scheme `Buddr` (`xcshareddata/xcschemes/Buddr.xcscheme`) so `xcodebuild -scheme Buddr` works.
- Bundle ID `cz.jsyrovy.buddr`, `LSUIElement = YES` (no Dock icon), generated Info.plist, App Sandbox off (the app
  runs `herdr`/`ssh`), ad-hoc signing ("Sign to Run Locally", no team) for everything but `make release`, which signs
  with Developer ID. Hardened runtime is on in Release only (see "Releasing").
- Version: `MARKETING_VERSION` (`major.minor`) of the app target, the same in Debug and Release; the test target has
  none. `CURRENT_PROJECT_VERSION` stays 1; a release sets the build number.
- Commit: `make` passes `BUDDR_COMMIT` (the short hash, `-dirty` with uncommitted changes, untracked files too;
  `release.sh` its own from the clean tree); `Config/Info.plist`, merged into the generated Info.plist, puts it under
  `BuddrCommit`. `RuntimeEnvironment.versionDescription` ("0.4 (4ceb8b3)") shows it in the menu bar list ("Version …"
  above "Check for Updates Daily") and the `app` log at launch. A build from Xcode has none.
- Nothing may be installed on the dev machine (no XcodeGen, SwiftLint, xcbeautify, …). Formatting is `swift-format`
  from the toolchain, configured in `.swift-format` (4 spaces, 120 columns).

## Structure

```
Buddr/
  App/        @main entry (BuddrMain → BuddrApp with MenuBarExtra, or an empty app under tests), AppDelegate
              wiring, Preferences (menu bar settings in UserDefaults), RuntimeEnvironment
  Window/     FloatingPanel (shared NSPanel setup), BuddyPanel, BuddyPanelController (creation, placement, the name
              plate window), ScreenAnchor + PanelPositions (pure: the position on every display) +
              PanelPositionStore (in UserDefaults, display UUIDs), BuddyView (root SwiftUI view),
              ScreenGeometry (screen choice, clamping), FullscreenDetector + FullscreenDebounce (pure) +
              FullscreenMonitor (notifications, polling), EscapeRoute (pure) + BuddyEscape (runs off the screen and
              back), HideMode (pure) + BuddyHiding (hides the buddy after a while of calm), BuddyChoice + BuddyTurns
              (which buddy is on the screen, taking turns), Countdown (the restartable timer of both),
              HoverMode + HoverFade (pure) + BuddyHover (fades the buddy under the pointer),
              NamePlatePanel (child panel) + NamePlateLayout (pure: plate scale, reserved room, placement)
  Sprite/     PixelSprite / SpriteFrame models, SpriteCanvas renderer, Buddy (a character's clips) + BuddyID (every
              buddy there is), BuddyCanvas (shared canvas), SheepSprites (all of the sheep's data: palette, grids,
              frame composition, clip timing, the menu bar icon), RainbowCatSprites (a cat of its own, with the
              sheep's effects), UFOSprites (a flying saucer, likewise), EarthSprites (a planet, likewise),
              CorgiSprites (a dog, likewise), SnakeSprites (a rattlesnake, likewise), DinoSprites (a stegosaurus,
              likewise), NamePlateSprite (the plate's look), PixelFont (glyphs, marks, truncation)
  Animation/  AnimationClip / ClipID, AnimationMode, BuddyAnimator (pure state machine), BuddyAnimationDriver
              (@Observable timer that plays it), SplitMix64
  Backends/   AgentMonitor (one SourcePoller per kind of source; combines, filters remote sources and logs changes),
              SourcePoller (periodic loop on the main actor)
    Herdr/      HerdrLocator (binary lookup), HerdrClient (typed CLI calls + parsing), HerdrModels (Decodable output
                shapes), HerdrStatusFetcher (one snapshot of local sessions or of saved machines, sources queried
                concurrently)
    HerdrCore/  HerdrCoreSocket (HerdrCoreTransport, HerdrCoreSocketTransport: one JSON-RPC line over herdr-core's
                socket), HerdrCoreClient (HerdrCoreError, HerdrCoreLocator: socket path, typed calls + parsing),
                HerdrCoreModels, HerdrCoreStatusFetcher (herdr-core's terminals on this Mac and on its machines as
                agents, one call)
    Rex/        RexClient (RexError, RexRequest, RexConnection / RexConnector, RexSocketConnector: Rex's control
                connection, RexLocator: socket paths), RexModels, RexTunnels (Rex.app's SSH tunnels from `ssh` command
                lines, ProcessTable), RexStatusFetcher (Rex's terminals with a status as agents, this Mac or the hosts)
    Transport/  ProcessRunner (subprocess with timeout) + OneShotSignal, UnixSocket (connected non-blocking socket with
                deadlines), WebSocket (WebSocketProtocol: pure framing and upgrade; WebSocketConnection over a
                UnixSocket), JSONDecoder.snakeCase (the decoder of every backend and of the update check)
  State/      AgentStatus (+ priority aggregation), AgentSnapshot / AgentRecord / AgentSource (herdr, herdr-core, Rex) /
              HerdrSource / SourceFailure, Backend (a tool whose agents are read),
              AgentOverview (pure: snapshot grouped by source and workspace for the menu bar list), AttentionTracker
              (pure: agents newly blocked / done, which one the plate names) + NamePlate (the plate's parts)
  Menu/       SnapshotStore (@Observable latest snapshot), AgentListView (content of the menu bar window)
  Updates/    AppVersion (pure: parsing, comparison), LatestRelease (UpdateError, GitHub's latest release: request,
              parsing, fetch), UpdateChecker (@Observable: check now, daily loop), HomebrewCask (is it installed, looked
              up once)
  Debug/      Debug builds only (`#if DEBUG`): DebugControls (play any clip, send the buddy away, override the
              status, a long name plate), DebugSection (its orange box in the menu bar list)
BuddrTests/   Swift Testing tests, mirroring the app folders
  Fixtures/   herdr CLI JSON outputs, herdr-core API answers (`core-*`)
  Support/    fixture loader, FakeCommandRunner, FakeHerdrCoreTransport, FakeRexConnector, WebSocketServer, ManualSleeper,
              ScriptedFetch + SnapshotRecorder, AgentRecord.stub,
              AgentSnapshot init that derives the queried sources
scripts/      measure.swift (resource usage of the running app, see "Measuring resource usage"), screenshots.swift
              (`make screenshots`, see "README images"), previews.swift (`make previews`, see "Buddies"),
              ImageFiles.swift (the image writing of both), release.sh (`make release`) and publish.sh
              (`make publish`), see "Releasing"
.claude/skills/new-buddy/  the process of designing and adding a buddy with the user, and drawing advice
Config/       Info.plist (the commit, merged into the generated one)
docs/images/  the README images, generated by `make screenshots`
CHANGELOG.md  one section per released version
```

## Conventions

- Everything in the repo (code, comments, docs, commit messages) is in English.
- Names: what serves every backend is named for agents and sources (`AgentSnapshot`, `AgentMonitor`,
  `SourcePoller`, folder `Backends/`); a backend's own types carry its prefix – `Herdr…` (herdr), `HerdrCore…`
  (herdr-core; `Backend.hc` and `hc` in the UI are its CLI's name), `Rex…` – and live in its folder under
  `Backends/`. Shared plumbing (subprocesses, sockets, WebSocket, JSON) is in `Backends/Transport/`.
- No third-party dependencies. No image assets: all graphics are drawn in code from pixel grids.
- All sprite pixel data of a buddy lives in one file (`SheepSprites.swift`), so a buddy can be added or redesigned
  in one place (see "Buddies").
- Swift 6 strict concurrency: UI types are `@MainActor`; data crossing actors is `Sendable`. Default actor isolation
  is left at `nonisolated` (no `SWIFT_DEFAULT_ACTOR_ISOLATION`), and functions that must run off the main actor are
  marked `@concurrent`. Locks: `OSAllocatedUnfairLock` (`Mutex` needs macOS 15).
- The UI never waits on a subprocess or a socket: all `herdr`, herdr-core and Rex calls are async, off the main actor,
  with timeouts.
- `herdr`, herdr-core and Rex are used read-only (state queries only). Never run commands that change sessions, panes,
  terminals or agents, and never start herdr-core (every `hc` command does when it isn't running, see "herdr-core")
  or Rex's server (`rex` does unless `--autostart=false`, see "Rex").

## Design decisions

- The character is an own sheep (one of the "herd"), not any agent's mascot – Buddr is tied to herdr, not to a
  specific agent, and it avoids trademark issues. The current sheep is a placeholder; before settling on the final
  design, propose a few pixel-art variants to the user. More buddies can join it, any character (a robot, a car, …),
  so code and docs say "buddy" for the character in general and "sheep" only for the sheep (see "Buddies").
- Sprites are drawn with SwiftUI `Canvas` at an integer scale without smoothing. Default scale 6; S/M/L (4/6/8) later.
  Sprites are character grids (`.` = transparent, other characters = palette colors); a frame is a stack of sprites
  placed on a fixed canvas (`BuddyCanvas.width` × `height`, the same for every buddy) with room for effects above
  the buddy.
  Effect glyphs can be drawn without an outline and get one from `PixelSprite.outlined(with:)`.
- Window: borderless, transparent, non-activating `NSPanel` (`FloatingPanel`, never steals focus), `level = .floating`,
  on all Spaces (`.canJoinAllSpaces`, `.stationary`). Dragging: `BuddyPanel.sendEvent` turns every left mouse down into
  `performDrag(with:)`, which does not depend on how the SwiftUI hosting view handles the event (unlike
  `isMovableByWindowBackground`). A click is a drag that ended with the panel moved by at most
  `BuddyPanel.clickTolerance` points (`onClick`); it pets the buddy (see below). After a drag (the button is released)
  the panel is moved back into the `visibleFrame` of its screen, so it can't be dragged out of sight. Menu bar: SwiftUI
  `MenuBarExtra` in `.window` style (a popover; the `.menu` style can't lay out columns or color the rows) with the
  agent list, the settings ("Buddy" while there is more than one, "Animation", "Hide" and "On Hover" pop-ups,
  "Agents from" and "Name Plate" checkboxes, "Watch Remote Machines", "Check for Updates Daily" with "Check Now") and
  "Quit Buddr". A segmented "Off | On Change | Always" control plus the duration doesn't fit the 360 pt width. A separate Settings window is not worth it until there are more settings (an `LSUIElement` app has to activate
  itself to show one).
- Agent list (`AgentListView`, grouping in `AgentOverview`): a summary ("1 blocked · 2 working"), then one section per
  source – "This Mac" (herdr with the session name when several local sessions run, then herdr-core, then Rex), then the
  machines by label (herdr's, Rex's) or name (herdr-core's) – in the order of discovery (`AgentSnapshot.sources`, so sources without
  agents and failed ones show up too). While sources of several backends are read, every section header shows its backend
  (`herdr` / `hc` / `rex`) on the right. The same machine in several backends stays two sections: herdr's label and SSH target and
  herdr-core's name and host can't be matched reliably (aliases, `user@host`). A failed source shows only its error, no
  stale agents. Within a source, workspaces in herdr's sidebar order (`number`; Rex's sessions in the server's order;
  herdr-core has none, so its workspaces are in the order of their first agent); agents in `agent list` /
  `terminal.list` / block ID order. Order never depends on status,
  so rows don't jump while the list is open. More than `WorkspaceGroup.idleFoldLimit` idle agents in a workspace are
  folded into one "N idle" row that unfolds on click. Status icons are SF Symbols differing in shape and color. Rows are
  information only (no focusing).
- The list reads `SnapshotStore`, which `AppDelegate` updates with every changed combined snapshot of
  `AgentMonitor`, so an open list updates live, and disabled machines disappear from it like from the buddy's state.
  Opening the list (`onAppear`, which a `MenuBarExtra` window calls on every opening) calls `AgentMonitor.refresh()`:
  every enabled poller that sleeps between polls polls right away (`SourcePoller.refresh()` replaces the sleeping loop
  with a new one, which starts with a poll); one whose poll runs is left alone, so repeated openings never stack up
  `--machine` calls. No "updated … ago" label for now (the user didn't like a ticking age).
- Position: the buddy remembers where it was dragged on every display (`PanelPositions`, at most 10 displays, the
  most recent drag first), saved in `UserDefaults` as JSON (`panelPositions`, `PanelPositionStore`). A display is
  named by its UUID (`CGDisplayCreateUUIDFromDisplayID`; its `CGDirectDisplayID` may change when it is connected
  again; a display without one is not remembered); two identical displays without a serial number may be taken for
  one. After every drag the position is anchored to the nearest corner of the display's `visibleFrame`
  (`ScreenAnchor`: the corner and the distances of the panel's edges from it), so it survives a change of the
  resolution or the Dock, and that display becomes the preferred one. At launch (`placedOrigin()`) the buddy goes to
  the most recently used display that is connected – the preferred one when it is – at its anchor; with none of them
  connected, the preferred display's anchor is used on the primary screen (the first of `NSScreen.screens`, with
  the menu bar); without any saved position, the bottom-right corner of the primary screen. So the buddy comes back to
  a display that was disconnected and connected again, unless it was dragged meanwhile. Only drags are saved, not
  clicks (petting), escapes, hiding or other moves. The single origin saved by older versions (`panelOrigin`) is
  taken over once as the anchor on the screen showing it and removed (a downgrade then starts in the default corner);
  it is kept for the next launch while no screen with a UUID can take it.
  When the displays change while Buddr runs (`didChangeScreenParametersNotification`), the buddy moves by the same
  rule once they have stayed unchanged for 1 s (`BuddyPanelController.screenChangeDelay`, `onScreensChanged`: the
  notification comes several times after connecting a display or waking up, and a display may vanish for a moment).
  It jumps there (`BuddyEscape.moveHome(to:)`); while it is away or on the way, only its home changes, and it comes
  back there. While the buddy is held (a drag), the move waits for its release.
  Room for the name plate is always kept below the panel (`NamePlateLayout.reservedHeight`): clamping
  (`BuddyPanelController.onScreenOrigin`) and the default corner use the panel frame extended by it, so the buddy
  doesn't jump up when a plate appears. A saved position that is too low moves up at the next launch or drag.
- Fullscreen: while a fullscreen window covers the display with the buddy, the buddy runs off the screen and comes
  back when it is gone. Details in "Fullscreen escape" below.
- Hiding: the buddy can leave the screen on its own after a while of calm. Details in "Hiding" below.
- Hover: the buddy can fade while the pointer is over it, and let clicks through. Details in "Hover" below.
- Name plate: while the buddy is `blocked` or `done`, a plate under it names the agent. Details in "Name plate" below.
- Data sources: running local herdr sessions and all *enabled* saved herdr machines, both discovered on every poll
  (nothing hardcoded), herdr-core on this Mac with the machines added to it, and Rex's server on this Mac and those of
  the hosts Rex.app has an SSH tunnel to. `AgentMonitor` polls every kind of source (`AgentMonitor.SourceKind`:
  `herdrSessions`, `herdrMachines`, `herdrCore`, `rex`, `rexMachines`) in an independent loop – herdr locally every 2 s, its
  machines every 15 s, herdr-core with its machines every 2 s, Rex and its hosts every 2 s each – so a slow machine or
  backend never delays the others, and shows the combined snapshot (`AgentSnapshot.combining`: the sources of this Mac first, then the
  machines). Sources are queried concurrently. A part that didn't change since its last poll is not combined again. Logs: category
  `agents` (the status, the number of agents and failures as they change).
- The backends are chosen in the menu bar ("Agents from:" with a checkbox per backend, herdr / hc / rex, any
  combination; `Preferences.backends`, key `agentBackends`, an array of the names, all by default). The last checked
  one can't be unchecked (`Preferences.setBackend(_:read:)`, the checkbox is disabled), so agents are always read from
  somewhere. Before the checkboxes, one choice was saved as a string (`herdr` / `hc` / `rex` / `all`, `both` before
  Rex); it still reads, `all` and `both` as all. A chosen backend that is missing or not running is a failed source
  (⚠) – the user asked for it.
- Remote machines can be switched off in the menu bar (`Preferences.watchesRemoteMachines`, `UserDefaults` key
  `watchesRemoteMachines`, on by default) for every backend. `AgentMonitor.configure(backends:watchesRemoteMachines:)`
  applies both settings: it enables the kinds they ask for (`SourceKind.isEnabled(by:watchesRemoteMachines:)`,
  `setEnabled(_:_:)`) and leaves every remote source, with its agents and failures, out of the combined snapshot at
  once (`AgentSnapshot.withoutRemoteSources()`). Off stops herdr's and Rex's machine pollers – no `--machine` calls
  or tunnel connections at all, a running one is cancelled; herdr-core's machines come in the same call as this Mac, so
  they are only filtered out. On polls the machines right away.
- Animation can be set in the menu bar (`Preferences.animationMode`, key `animationMode`: `off` / `onChange` /
  `always`, default `always`; `Preferences.animationSeconds`, key `animationDurationSeconds`, one of 5 / 10 / 30 /
  60 s, default 10). See "Animation modes" below.
- Updates are only reported, never installed: details in "Update check" below.
- A failed source is reported as a failure (⚠ + error in the menu bar list); it never blocks the others.
  A machine that can't be reached or would need authentication is just a failed source: Buddr doesn't gate machine
  queries by `herdr machine status` (see "herdr CLI").
- Debug builds (`#if DEBUG`, set in the Debug configuration) show an orange "DEBUG" box in the menu bar list
  (`DebugSection`, `DebugControls`): a button for every clip of the buddy (`Buddy.allClips`), played once over whatever
  plays (`endScript()` + `interject`) or looped until "Stop Clip", optionally mirrored; "Run Away" / "Wander Off" /
  "Come Back" (`BuddyEscape.Reason.debug(startled:)`); a status override that replaces the agents' status for the
  animation, hiding and the name plate (not for the list) – overridden to `blocked` / `done` without an agent in it,
  the plate shows `debug · blocked`; and "Long Name", a long sample on the plate (shortening, screen edges). Release
  builds contain none of it; check with `CONFIG=Release make build` after touching it.
- Out of scope: sounds and notifications, focusing / replying to agents, one character per agent, sources other than
  herdr, herdr-core and Rex.

## herdr CLI

Resolve the binary from `PATH`, falling back to `/opt/homebrew/bin/herdr` and `/usr/local/bin/herdr` – GUI apps
don't inherit the shell `PATH`. Commands print JSON (verified with herdr 0.9.3):

```bash
herdr session list --json            # {"sessions":[{"name":"default","default":true,"running":true,
                                     #   "session_dir":"…","socket_path":"…/herdr.sock"}]}
herdr --session <name> agent list    # {"id":"cli:agent:list","result":{"type":"agent_list","agents":[…]}}
herdr --session <name> workspace list  # {"id":"cli:workspace:list","result":{"type":"workspace_list","workspaces":[…]}}
herdr machine list --json            # [{"id":"…","label":"Devel","target":"…","session":"default","enabled":true,…}]
herdr machine status --json          # checks saved machines without prompting for authentication
herdr --machine <id> agent list      # same as above, on a saved SSH machine
herdr api schema --json              # full JSON schema of the socket API (requests, responses, events)
```

- `agent list` entries: `agent` (optional, e.g. `"claude"`), `agent_status`, `pane_id`, `tab_id`, `workspace_id`,
  `terminal_id`, `focused`, `revision`, optional `cwd`, `foreground_cwd`, `terminal_title`,
  `terminal_title_stripped`, … Only `workspace_id` is given – join `workspace list` (`workspace_id` → `label`).
- Read-only extras of `agent list` entries (herdr 0.9.3, `herdr api schema --json`, `AgentInfo`); there are no
  timestamps:
  - `state_change_seq` (integer, default 0): a counter of status changes, increasing across the whole herdr server,
    so it orders agents of one source but can't be compared between sources. Buddr reads it
    (`AgentRecord.stateChangeSeq`, `nil` when missing in older versions) only to order agents that arrive in one poll.
  - `completion_seq` (integer or `null`): set when the current idle state followed finished work, whether or not the
    user has seen it. Unused.
  - `agent_session` (object or `null`): the agent's own session, e.g. `{"agent":"claude","kind":"id",
    "source":"herdr:claude","value":"<uuid>"}`. Unused (it could locate a transcript; out of scope).
- `agent_status` is one of `idle`, `working`, `blocked`, `done`, `unknown` (`done` = finished and not yet seen by the
  user). Decode unknown future values as `unknown`.
- `agent list` / `workspace list` print JSON without `--json`; `session list` and `machine list` need `--json`.
  `machine list --json` is pretty-printed, the others are single-line.
- Errors use the envelope `{"error":{"code":"…","message":"…"},"id":"…"}` instead of `result`. The CLI prints it to
  **stderr** with exit status 1 (stdout stays empty).
- `--machine` must not be combined with `--session` / `--remote`; it uses the session saved in the machine profile.
  Use the profile `id` (labels may be ambiguous). Only query machines with `enabled: true`. An unknown machine is a
  plain-text error on stderr with exit status 2 (`Error: unknown machine '…'`), not an envelope.
- `--machine` forwards the API request to the herdr server on the machine; Buddr never runs `ssh` itself. The
  `agent list` output has the same shape as locally. herdr's own SSH connections (seen from the TUI client) use
  `BatchMode=yes`, `NumberOfPasswordPrompts=0`, `ConnectTimeout=10` and a shared `ControlMaster` socket with
  `ControlPersist=600`; with an open master, a `--machine` call took ~0.3 s and started no new `ssh` process. Whether
  a call without a master uses the same options is unverified – the machine timeout covers a hang either way.
- Buddr polls `session list --json`, then `agent list` and `workspace list` of every running session concurrently
  (`HerdrStatusFetcher.fetchSessions`); likewise `machine list --json` (local, doesn't connect) and the same two
  commands with `--machine <id>` of every enabled machine (`fetchMachines`). A failing `workspace list` only loses
  the labels (workspace IDs are shown instead); a failing `agent list` makes the source a `SourceFailure`. The binary
  is looked up again on every poll.
- Every subprocess gets a timeout (5 s local, 15 s for `--machine`; `HerdrSource.timeout`), `stdin = /dev/null`, and
  is terminated on timeout. One slow or unreachable source must never block the others or the UI.
- A timeout watcher must not hold the output pipe of the command being read, otherwise every call waits for the full
  timeout (lesson from the shell prototype). Likewise, a grandchild (e.g. `ssh`) can keep the pipe open after the
  direct child exits – stop waiting for EOF shortly after the process exits. Foundation starts the child as a process
  group leader, so `ProcessRunner` signals the whole group (`kill(-pid, …)`) on timeout and cancellation.
- Later (phase 4): event-driven updates over the socket instead of polling. Newline-delimited JSON over the Unix
  socket from `socket_path` (`~/.config/herdr/herdr.sock`, named sessions `~/.config/herdr/sessions/<name>/herdr.sock`).
  Request `{"id":"req_1","method":"agent.list","params":{}}`; `events.subscribe` answers with an ack line, then pushes
  events (`pane.agent_status_changed` needs a `pane_id`, so subscribe per pane; `pane.created`, `pane.closed`,
  `pane.exited`, `pane.agent_detected`). Events don't replay history – bootstrap with `agent.list`.

## herdr-core

herdr-core (CLI `hc`, verified with 0.1.16; `hc --skill` is its manual, `hc schema` the full API as OpenRPC) runs
programs in terminals that outlive their clients; herdr-app shows them. Agents report their status into the terminal
(OSC 7501), and the core keeps it per terminal.

- Buddr does not run `hc`: **every `hc` command, including `hc ls` and `hc server status`, starts the core when it is
  not running** (checked with a scratch `HC_SESSION`). Buddr talks to the core's Unix socket instead
  (`HerdrCoreSocketTransport`): JSON-RPC 2.0, one message per line, no `hello` needed for a plain call. Nothing listening
  (no socket file – the core removes it when it stops – or a stale one: `ENOENT` / `ECONNREFUSED`) is
  `HerdrCoreError.notRunning`, a failed source (This Mac, `hc`). No subprocess is started either.
- Socket path (`HerdrCoreLocator`, mirrors `hc`): `HC_SOCKET`, else `$XDG_RUNTIME_DIR/herdr-core/<session>.sock`, else
  `$XDG_STATE_HOME/herdr-core/<session>/<session>.sock` (state home `~/.local/state`), session `HC_SESSION` or
  `default`. The app normally sees none of these variables: `~/.local/state/herdr-core/default/default.sock`. Only
  the default session is read; a `socket` in `~/.config/herdr-core/config.toml` is not.
- One call: `{"jsonrpc":"2.0","id":1,"method":"terminal.list","params":{}}` → `{"id":1,"jsonrpc":"2.0","result":
  {"hidden_finished":…,"machines":[…],"terminals":[…]}}`, or `{"error":{"code":…,"message":"…","data":{"kind":"…",
  "hint":"…"}},…}` (`HerdrCoreError.api`). It lists the live terminals of this Mac, then of every connected machine
  (address `machine/t7`); `machines` (missing when none was added) lists every added machine with `name`, `state`
  (`connecting`, `connected`, `needs_login`, `unreachable`) and `why`. The core doesn't wait for a machine that is not
  connected; with two connected machines a call took ~30 ms. Timeout 5 s (`HerdrCoreClient.timeout`).
- Terminal fields Buddr reads: `address`, `status` (`{"app":"claude-code","state":"working","msg":"…"}`, `null` for
  programs that never reported – shells; only terminals with a status are agents), `status_ms` (when the status was
  reported, by the machine's clock → `AgentRecord.statusOrder`), `title`, `cwd` / `foreground.cwd`, `turn`, `labels`.
  herdr-app labels its terminals `where` (`"buddr / 1"`: workspace / tab) and `herdr.space` (workspace ID); terminals
  started with `hc run` have none and are grouped by the last component of their working directory.
- `state` is `idle`, `working`, `done`, `blocked` or `error`; there is no `unknown`. `error` (the program stopped on an
  error and needs a person) counts as `blocked` (`AgentStatus(herdrCoreState:turn:seenTurn:)`), so the buddy, plate and
  hiding treat it like a question; the list shows it as blocked too. Unknown future words decode as `unknown`.
- `done` from the core only means the program finished its turn (Claude Code keeps it until the next prompt); it is
  not "unseen" as in herdr. herdr clients share what a person has seen in the label `herdr.seen` (herdr-app ≥ 0.1.12,
  `docs/labels.md` in `herdrdev/herdr-app`): the last `turn` (the core's counter, up each time the program stops
  working) a person looked at, a decimal string, written within a fraction of a second, also on machines' terminals.
  With it, an agent that reported `idle` or `done` is `done` while `turn > herdr.seen`, else `idle` – what herdr-app
  shows. Without it (older clients, terminals no client has shown yet), the word decides. herdr-app's own per-screen
  memory (`attention` in `~/.config/herdr-app/view.json`) is not read.
- `HerdrCoreStatusFetcher.fetch()` makes one `terminal.list` call per poll: the sources are this Mac and every added
  machine. A machine that is not connected is a failed source (`state[: why]`) without agents; a core that can't be
  asked is a failure of this Mac only.
- Later: `events.subscribe` (a snapshot, then every change of any terminal, also on the machines, a heartbeat every
  15 s, `missed` + a fresh snapshot for a subscriber that fell behind) could replace polling; it needs a feed that
  pushes snapshots instead of `SourcePoller.Feed`.

## Rex

[Rex](https://www.superlogical.com/rex) (Superlogical, verified with 0.1.0-preview.19, API revision 14 locally and 19
on Linux hosts) is a terminal multiplexer with a server per machine. Agents report their status into the terminal
with OSC 7501 (the protocol herdr-core reads too; Claude Code and Codex send it on their own), and the server keeps it
per terminal ("block"). The server's own documentation: `GET /llms.txt` on its socket, `rex api describe <method>`.

- Buddr doesn't run `rex`: **`rex` starts a missing local server** (`--autostart`, on by default). It talks to the
  server's Unix socket instead, `~/Library/Application Support/rex/server.sock` (`RexLocator`; `REX_SERVER`, set in
  Rex's terminals as `unix://<percent-encoded path>`, wins). Nothing listening is `RexError.notRunning`.
- The control API is a WebSocket at `GET /api/control` on that socket, subprotocol `rex.control.v1` – not a line
  protocol: `URLSessionWebSocketTask` can't use a Unix socket, so `WebSocketConnection` implements the client side of
  RFC 6455 on `UnixSocket` (masked frames, fragments, answering pings, no compression offered). The client sends a
  `hello` (`api_revision` 14, `kind: other`, name Buddr) and gets a `welcome`; then `{"type":"request","id":…,
  "method":…,"payload":…}` and `{"type":"response","id":…,"payload"|"error":{"code","message","status"}}`. Responses
  may come in any order and `event` messages in between; both are handled (`RexSocketConnection.call`). A connection
  is closed with a close frame: without one the server keeps the client for 60 s.
- One connection per poll and server (`RexStatusFetcher`), four rounds of requests, each sent at once:
  `session.attach_all` with `event_scope: session` (methods that name a session need an attachment; it lists the
  sessions without joining them, so Buddr doesn't show up among a session's clients), `session.list_blocks` per
  session, `block.method` `program_status` per terminal (`creator_name` `com.superlogical.terminal`), and `title` +
  `pwd` of the terminals with a status record – the agents. A session or block gone in between (`not_found`,
  `session_not_found`) is skipped; another error fails the server. ~50 ms locally, ~100 ms per host over SSH.
- `program_status` records: `id` (`build/test`, none for the root), `state` (`idle`, `working`, `done`, `blocked`,
  `error`; an unknown word counts as `idle`, as Rex asks), `kind` of blocked (`permission`, `question`, `auth`),
  `app`, `effective_app`, `msg`, `updated_at` (RFC 3339 with nanoseconds, by the server's clock →
  `AgentRecord.statusOrder`), `owner`. A terminal can hold several records; the agent's status is the most urgent one.
  `error` counts as `blocked` (as in herdr-core). `done` means a result the user hasn't seen; Rex decides when to drop
  it. `working` and `blocked` go away when the program exits, `idle`, `done` and `error` stay.
- Mapping: the session is the workspace (`label`, its ID when empty; `workspaceNumber` = the session's position), the
  block the pane, `title` the title, `pwd` (`file://host/path` from OSC 7, or a plain path) the working directory.
- Hosts: Rex.app connects to the server of each SSH host (`hosts.list`: `label`, `endpoints` such as `ssh://studio`)
  through `rex __internal ssh-tunnel ssh://studio`, which runs `ssh -N … -L <tunnel directory>/<hash>.sock:<remote
  socket> -- ssh://studio` (tunnel directory `ssh/` next to the server socket; `askpass-<pid>.sock` there are ssh's
  password prompts, never connect to them). The API doesn't say which socket is which host and the hash isn't
  derivable, so `RexTunnels` reads the user's `ssh` processes (`sysctl` `KERN_PROC_UID`, `KERN_PROCARGS2`; no
  permission needed) – how Rex.app works today, not a documented interface. The label comes from `hosts.list` of the
  local server by endpoint, else the endpoint's host name; it is asked for again only when the set of tunnels
  changes (`RexStatusFetcher.hostLabels`), so polling the hosts doesn't connect to the local server too. Hosts are watched only while Rex.app keeps a tunnel open;
  hosts reached over Tailscale (TCP/TLS) are not read. Buddr never runs `ssh` itself.
- Every connection is a client on the server for its moment (`client.list`), and Rex.app may see `client_joined` /
  `client_left` events. A persistent connection with `events.subscribe`-like push (`attach_all` with
  `event_scope: all` delivers `terminal.program_status_changed`) could replace polling later.

## Buddies

The character on the screen is a buddy (`Buddy`): every clip it plays – the state machine's (`Buddy.clips`, one per
`ClipID`), the escape's (`Buddy.escape`, one per `EscapeClipID`) and the petting reaction. Every buddy is a case of
`BuddyID`; the sheep is the default.

- Each buddy's pixels live in a file of its own (`SheepSprites.swift`), which builds its `Buddy`: a `ClipSet` of each
  kind is made from a function with an exhaustive `switch` over the keys, so no clip can be missing.
- The rainbow cat (`RainbowCatSprites.swift`) has grids of its own: a grey cat (head, legs, tail) on a pop-tart, flying
  on a rainbow with twinkling stars while agents work and when it runs off. Its chin rests on the bottom row with its
  legs, so its head can't move down. The state's signs ("!", ✔ bubble, "?", "zzz", hearts) are the sheep's
  (`SheepSprites.Effect`), so they look the same on every buddy.
- The UFO (`UFOSprites.swift`) is a grey flying saucer with a green alien in its glass dome (its face is the dome's
  two lowest rows) and four lights on the hull; it stands on landing legs. While agents work it hovers high and its
  beam (stripes moving up, transparent between them – the palette has no alpha) lifts a little sheep of the sheep's
  colors into the hull, one per cycle. The sheep rises out of the bottom edge a pixel at a time (cut-off sprites,
  since no layer may reach past the canvas), so the next one never pops up. There is no take-off clip: it jumps 5 px
  up when the state turns `working` and back down after. It uses the sheep's signs too.
- The Earth (`EarthSprites.swift`) is a globe with a face. Its surface is not drawn frame by frame: `Grid.globe(turn:)`
  projects a map of the world (32 × 14, a column per 11.25°) onto the disc, so turning by whole columns spins the
  continents eastwards like on a sphere; the lower right edge is in shade. While agents work it spins a whole turn
  and the Moon circles it once (in front on the lower half of the orbit, below the face); asleep it shows the night
  side with city lights; it rolls off spinning. Running right mirrors the continents too. Its signs are the sheep's.
- The corgi (`CorgiSprites.swift`) is an orange and white corgi with its big head turned to the viewer (two eyes, the
  nose in the middle) on a body facing left. While agents work it digs: clods fly from under it in an arc over its
  back onto a heap behind its back paws, drawn behind the body so they never look like spots on the fur. When the
  state is unknown it tilts its head (`Grid.headTilt`, a larger grid drawn one pixel up and left). Its signs are the
  sheep's.
- The snake (`SnakeSprites.swift`) is a green rattlesnake coiled in two rings, its head raised over them and the rattle
  sticking up behind. At rest its neck is hidden under the head; raising the head adds a row of neck per pixel
  (`snake(raised:)`). While agents work it rears up 2 px and swallows eggs: one comes in at the top edge (a cut-off
  grid with its outline), it catches it in its open mouth and a bulge slides down its neck. When blocked it rears up,
  hisses and shakes the rattle; it runs off in spring-like hops. Its signs are the sheep's.
- The dino (`DinoSprites.swift`, "Dino" in the menu) is a teal stegosaurus with four plates on its back and spikes at
  the tip of its tail. The plates are drawn behind the body and recolored per `DinoSprites.Glow`. While agents work
  they light up from the neck to the tail like a progress bar and go out in the same order; `done` keeps them lit,
  `blocked` turns them red like the "!". Its signs are the sheep's.
- Shared by every buddy: the canvas (`BuddyCanvas`, 22 × 20 px, so a switch never changes the panel size, the saved
  position, the room for the plate or the escape route), the name plate (`NamePlateSprite`) and the menu bar icon
  (Buddr's own, the sheep).
- `BuddyID` lists every buddy with its name (`BuddyID.name`, so the menu doesn't build a buddy it doesn't show);
  `BuddyID.buddy` gives its `Buddy`. The order of its cases doesn't matter: `BuddyID.menuOrder` sorts them by name, so
  a new buddy needs no place in it.
- Chosen in the menu bar ("Buddy": every buddy by name, then "Take Turns" with "every 15 / 30 / 60 min";
  `Preferences.buddyChoice`, `BuddyChoice`, key `buddy`: a `BuddyID` or `takeTurns`, default `sheep`; a saved buddy
  that isn't there falls back to the sheep; `Preferences.buddyTurnMinutes`, key `buddyTurnMinutes`, default 30). The
  pop-up shows only while there is more than one buddy. The menu bar icon stays the sheep.
- Taking turns (`BuddyTurns`): after every turn (real time) the next buddy in the order of the menu comes, the first
  after the last. A turn ends only while no agent needs the user (`AgentStatus.needsAttention`, the statuses the plate
  names): a change of buddies must never cover a `blocked` or `done` buddy, so an ended turn waits for calm.
  Choosing "Take Turns" or another turn length starts a whole turn of the buddy on the screen.
- The buddy on the screen (or on its way there) is `Preferences.shownBuddy` (key `shownBuddy`, written at launch and
  on every change, not a setting): the menu bar list names it, and after a restart the turns go on with it. Logs:
  category `buddies`.
- Switching (`BuddyEscape.switchBuddy(to:)`): the current buddy leaves like when it hides (a yawn, a slow walk), is
  replaced once the panel is hidden, and the new one comes back running. While the buddy is away for another reason
  (fullscreen, hiding), it is replaced at once and the new one comes back with that reason gone. With the animation
  `off` the panel is just hidden and shown again.
- What every buddy has to do is listed in the doc comment of `Buddy` and checked for every `BuddyID` in
  `BuddyClipsTests` (face left, stay on the canvas, stand at rest on the bottom row and centered, clips ≤ 1.6 s, …).
  Every buddy's grids are checked against its palette (`<Name>SpritesTests`).
- `BuddyAnimationDriver.setBuddy(_:)` switches right away: the running clip starts again with the new buddy's
  frames, a running script keeps its own. It cuts the animation, so it is meant for a buddy that is off the screen.
- Adding a buddy or changing how one looks: the `new-buddy` skill (`.claude/skills/new-buddy`) – the process with
  the user, the checklist and the pitfalls met so far. `make previews BUDDY=<BuddyID>` renders every clip into
  `build/previews/<id>/` (`VARIANTS=` for drafts side by side); the header of `scripts/previews.swift` explains it.

## Agent states → buddy behaviour

Aggregated state priority: **blocked > done > working > idle > unknown**. No agents (or herdr unavailable) counts as
`unknown`.

| State | Buddy behaviour |
|---|---|
| `working` | busy: trotting in place / bouncing, little bits flying around |
| `blocked` | pronounced: jumping, blinking "!" above the head |
| `done` | happy jump, "✔" in a small bubble |
| `idle` | calm: occasional blink, looks around; falls asleep ("zzz") after a while |
| `unknown` / no agents | dimmed / semi-transparent, "?" |

A running animation finishes its cycle before the state machine switches to another one.

Implementation (`BuddyAnimator`):

- The poller sets the target status (`snapshot.status`); the animator picks the next clip only when the current clip
  has played its last frame. Keep every clip cycle short (tests enforce ≤ 1.6 s) so state changes show promptly.
- `idle` picks `idleRest` / `idleBlink` / `idleLook` at random (seeded `SplitMix64`, deterministic in tests) and
  switches to `sleeping` after 60 s of continuous `idle`. Any status change resets the idle timer.
- `done` plays `doneJump` when it starts and then every 4th cycle, `doneHold` otherwise.
- `unknown` is drawn at `BuddyCanvas.unknownOpacity`.
- Petting: a click on the buddy interrupts the current clip right away (unlike a state change) with
  `Buddy.petted` – for the sheep eye closed, blushing, a rising heart, a small hop. `BuddyAnimationDriver.interject` plays it
  once and hands back to the state machine; it is ignored while a script (escape) or another interjection plays, and a
  script replaces it.
- The sheep is composed of a body sprite and a head sprite drawn on top (offset `headX`/`headY`), so leg and head
  variants combine freely; effects (`!`, `?`, `z`, ✔ bubble, dust, hearts) are separate layers placed on the canvas.

Animation modes (`AnimationMode`, set with `BuddyAnimator.setAnimation(_:for:)`):

- `always`: as above. `off`: a still pose of the state instead of its clip (`idleStill`, `sleepingStill` after the
  usual 60 s, `workingStill`, `blockedStill`, `doneStill`, `unknownStill`) – one picture made of the clip's pictures,
  so the state's sign ("!", ✔, "?", "zzz", flecks) still shows. `onChange`: animated until `animatesFor` has been
  played since the last change, then the running clip finishes and still poses follow.
- A change is a status change (`setStatus`) or `replay()`, which plays the current status from its start again
  (`done` jumps again). `AppDelegate` calls it when an agent is newly `blocked` or `done`, which matters when the
  aggregated status stays the same (`AttentionTracker.hasNewArrivals`, agents keyed by source, pane and status –
  agents of a source that comes back count as new). A newly working agent doesn't count.
- Time is counted from played frames, so it pauses during scripts (escape, petting). Changing the mode or duration
  takes effect when the clip ends; the time already played since the last change counts towards a new duration.
- A still pose is one 500 ms frame, so a state change still shows within half a second.
- Petting plays in every mode and hands back to the still pose. Without animation (`off`) the fullscreen escape
  doesn't run: the panel is just hidden and shown again (`BuddyEscape` reads `BuddyAnimationDriver.animationMode`).

## Fullscreen escape

Detection (`FullscreenDetector`, `FullscreenDebounce`, `FullscreenMonitor`):

- No public API tells whether a display shows a fullscreen app. `CGWindowListCopyWindowInfo` (on-screen windows,
  no desktop elements) is used instead: the display counts as fullscreen when a visible window of another app in
  layer 0 covers it completely. Owner, layer, bounds and alpha need no Screen Recording permission (titles would).
  This also catches borderless "fake fullscreen" windows (games, video); a zoomed window doesn't count, it leaves
  the menu bar (and the Dock, if shown) uncovered. Nor does a window that sticks out of the display: when a larger
  display is disconnected, its zoomed windows are moved over at their size and cover the remaining one for a few
  seconds until their apps shrink them (seen with PyCharm: 2560×1410 on a 1512×982 display), which made the buddy run
  off. Private CGS Space APIs were rejected.
- Window bounds are in global display coordinates (top-left origin, y down, same as `CGDisplayBounds`); screen frames
  are AppKit coordinates. The display is chosen by the AppKit frame, the windows are compared with its CG bounds.
- Notched displays: fullscreen windows start below the menu bar, which is 33 points tall while the top safe area
  inset is 32 (14" MacBook Pro). The top `safeAreaInsets.top + notchMenuBarAllowance` band may stay uncovered. The
  menu bar window stays on screen there even in fullscreen, so it can't serve as a signal. A zoomed window next to an
  auto-hidden Dock on a notched display can't be told apart and counts as fullscreen.
- The Dock owns a full-display window in layer 20 (27 during transitions); only layer 0 counts.
- Checks run on `NSWorkspace.activeSpaceDidChangeNotification` and screen parameter changes, again after 250 ms (the
  window list lags behind), and every second as a fallback (one query costs ~0.6 ms). Fullscreen ends only after it
  has been gone for 600 ms (`FullscreenDebounce`): during transitions the fullscreen window shrinks or vanishes for a
  moment.
- The notification arrives after the Space slide animation, and the panel (`.canJoinAllSpaces`) is shown on the new
  fullscreen Space at once – the buddy is briefly visible over the fullscreen app. That is where its escape starts.
  Faster polling would catch the window during the slide, but then nobody would see the escape.
- The display is the one of the buddy's home (`BuddyEscape.homeFrame`), not of the panel, which moves off the screen.
- Logs: category `fullscreen` (on with the window's owner and layer, off).

Escape (`BuddyEscape`, `EscapeRoute`, `Buddy.escape`):

- Away: the current clip plays to its end (`BuddyAnimationDriver.waitForCycleEnd`), a startled hop, the buddy turns
  to the nearer of the left and right screen edges (tie: right) and gallops until the panel is completely past it;
  then the panel is hidden. Back: the panel appears past the same edge and the buddy runs home with an ease-out,
  catches breath and continues with the state machine. Neighbouring displays are deliberately ignored.
- Speed (`EscapeRoute.Pace`): running 150 pt/s, but one way never takes longer than 1.2 s (longer distances are run
  faster); walking (hiding) 45 pt/s, at most 3 s. The panel moves ~60 times a second in whole sprite pixels (`scale`
  points) to keep the pixel-art look.
- Each way plays to its end; if fullscreen ends before the clip does, the buddy doesn't leave at all. The panel
  ignores the mouse during the escape. If the home screen is gone, the buddy returns to the nearest one.
- The home can change during the escape when the displays change (`moveHome(to:)`): the buddy comes back to the new
  one; if it changes while the buddy runs back, the panel jumps there on arrival. The panel's frame is read after the
  startle or yawn, so a jump during them is where the run starts.
- The buddy faces left; running right uses mirrored frames (`SpriteFrame.mirrored(canvasWidth:)`). Escape clips are
  played as scripts by `BuddyAnimationDriver` (`play` once, `loop`, `endScript`), outside the state machine, which
  keeps its target status and continues where it stopped.
- With the animation mode `off` (`BuddyAnimationDriver.animationMode`, read at the start of each way) the panel is
  hidden right away, without waiting for the clip, and shown again at home.

## Hiding

Set in the menu bar (`Preferences.hideMode`, key `hideMode`: `never` / `whenIdle` / `unlessNeeded`, default `never`;
`Preferences.hideMinutes`, key `hideAfterMinutes`, one of 1 / 5 / 15 / 30 min, default 5).

- Calm (`HideMode.isCalm`): `whenIdle` – the aggregated status is `idle` or `unknown`; `unlessNeeded` – it is not
  `blocked` or `done` (agents may work). `unknown` (no agents, herdr not running) counts as calm, so a hidden buddy
  doesn't show "?" when herdr goes away.
- `BuddyHiding` hides the buddy after `hideMinutes` of continuous calm and brings it back as soon as the status isn't
  calm. The countdown (real time) starts again on every status change, settings change, petting and `show()`; at
  launch the buddy is visible and the countdown runs from the start. While hidden, a change between two calm statuses
  (e.g. `idle` → `working` in `unlessNeeded`) keeps it hidden.
- The buddy can't be clicked while hidden; the menu bar list then shows "Show Sheep" (the buddy's name,
  `BuddyHiding.show()`), which calls it back until another `hideMinutes` of calm.
- Moving uses `BuddyEscape` with the same route as the fullscreen escape. When hiding is the only reason, the buddy
  leaves bored instead of startled: a yawn (`EscapeClipID.yawn`; if the reason is gone by its end, it stays),
  then a slow walk (`Escape.walk`, `EscapeRoute.Pace.walk`). It comes back running, like after a fullscreen window.
  `off` animation just hides the panel.
- `BuddyEscape.setAway(_:for:)` keeps a set of reasons (`fullscreen`, `hiding`); the buddy is away while there is any.
- Logs: category `hiding`.

## Hover

So the buddy doesn't stand in the way of text or buttons below it, without being dragged away and back. Set in the
menu bar ("On Hover": `Preferences.hoverMode`, key `hoverMode`: `stay` / `fade` / `fadeAndClickThrough`, default
`stay`); with click-through, "⌥ to grab" next to the pop-up.

- `HoverFade` (pure, driven with the pointer, the ⌥ key, the mouse button and the time): the pointer coming over the
  buddy fades it and its name plate linearly over 0.5 s to `fadedOpacity` (0.2); only once faded completely do clicks
  go through (`fadeAndClickThrough`). The fade is visible on purpose: a click or drag during it (or on a faded buddy
  that still takes clicks, `fade`) pets or drags it as usual, and it stays solid until the pointer leaves (`touch()`)
  – the delay is what tells petting from clicking what is below. Pressing ⌥ over it does the same as a touch, so ⌥
  needn't be held while dragging: a window dragged with ⌥ held shows the system's tiling zones, the buddy panel too.
  The pointer gone, it stays faded (and lets clicks through) for 0.7 s, so passing over it again doesn't flicker,
  then comes back over 0.2 s; the pointer coming back meanwhile fades it from where it is. The durations are tuned
  on the running app, not settings.
- `BuddyHover` plays it: a tracking area of the buddy panel (`BuddyPanel.trackPointer(in:)`, `.activeAlways`) reports
  the pointer coming; a click, switching fading on, the buddy being back from an escape and its jump after a change of
  the displays (the pointer may be over it without an event) start it too. From then on it reads
  `NSEvent.mouseLocation` and `NSEvent.modifierFlags` itself (no permission needed) – every 16 ms while the opacity
  changes, every 40 ms while a press of ⌥ would keep it solid
  (a short tap must not slip between two reads), every 100 ms (30 ms tolerance) otherwise, and exactly at the end of
  the return delay – since a panel that ignores mouse events gets no events at all. It stops
  once the buddy is solid with the pointer away, so nothing runs while the pointer is elsewhere. The pointer counts as
  over the buddy within the panel and, while shown, the plate; only the panel reports it coming, so a pointer that
  comes to the plate alone (it ignores the mouse) doesn't fade the buddy. While the button pressed on the buddy is
  held (a drag), the pointer counts as over it: a fast drag leaves `panel.frame` behind the pointer. ⌥ is read with
  the pointer, so a ⌥-click within ~40 ms of pressing ⌥ may still go through a faded buddy, and a tap shorter than
  that may be missed (a global key monitor would need a permission).
- `BuddyPanelController` applies it: `alphaValue` of the panel and the plate, `ignoresMouseEvents` while the escape
  makes the buddy non-interactive or it lets clicks through. A non-interactive buddy (escape, away) is reset to solid.
  Hovering multiplies with `unknown`'s dimming.

## Name plate

A dark plate with light pixel text under the buddy's feet, naming the agent the buddy reports.

- Shown only while the aggregated (or debug-overridden) status is `blocked` or `done` – the statuses that are not calm
  in `HideMode.unlessNeeded`. It names one agent in that status, the one that got into it last, and adds `+N` for the
  others in it; agents in a lower status are not counted. Text: `[machine label · ]workspace · title` – the machine
  label (herdr's label, herdr-core's name) only for remote sources; the title is `AgentRecord.displayTitle`, dropped
  when it equals the workspace label.
- Set in the menu bar: "Name Plate" turns it on and off (`Preferences.showsNamePlate`, key `showsNamePlate`, on by
  default), and while on, a checkbox per part – Machine, Workspace, Title (`Preferences.namePlateFields`,
  `NamePlate.Field`, key `namePlateFields`, an array of the names, all by default) – picks what it shows. `+N` is
  always shown. Unchecking the last part turns the plate off and checks all parts for the next time
  (`Preferences.setNamePlate(_:shown:)`), so the plate is never on without parts. The room below the buddy is
  reserved even while the plate is off, so switching it never moves the buddy. The row is 329 of the 336 pt
  available – no room for a longer label.
- `AttentionTracker` names the agent with all its parts (`NamePlate`); the parts are chosen where the plate is shown
  (`BuddyPanelController.setNamePlateFields`, `NamePlate.label(showing:)`), so a settings change applies at once
  without re-running the status. The title repeating the workspace is dropped only when the workspace is shown. When
  the chosen parts have no text for the agent (only Machine for a local agent), there is no plate.
- Order without clocks (`AttentionTracker`, which also tells `replay()` about new arrivals): every agent keyed by
  source, pane and status gets an increasing arrival number when it first shows up as `blocked` / `done` and loses it
  once it is gone, so an agent that leaves and comes back is new. Ties within one poll (e.g. at launch):
  `AgentRecord.statusOrder` (herdr's `state_change_seq`, herdr-core's `status_ms`), then the order in the snapshot.
- Font (`PixelFont`): 5×7 px, proportional, 2 rows for descenders, 1 px between glyphs, glyphs taken from the mockup
  (`1` redrawn so it doesn't read as `l`). Lowercase letters with a caron, acute or ring get the mark in the two rows
  above the x-height (`í` without its dot); after an ascender a caron becomes an apostrophe to the right (`ď`, `ť`,
  `ľ`). Capitals and other marks are drawn without the mark; characters without a glyph become `?`. The font lives in
  its own file (not part of a buddy); the plate's colors (the sheep's outline and wool, the same for every buddy),
  padding, gap, pixel size and `maxTextWidth` (100 px) are in `NamePlateSprite`.
- Truncation by pixel width (`NamePlateSprite.text(for:maxWidth:)`, on `PixelFont.shortened`, one pass over the
  text): only the title is shortened, ending in `…`; the prefix and `+N` are kept. If even those don't fit, the whole
  text is cut at the end.
- A separate child window (`NamePlatePanel`), not a bigger buddy panel: the plate is wider than the buddy, and growing
  `BuddyPanel` would break the clamping, `EscapeRoute` distances, the saved position and the click / drag area. The
  plate panel is borderless, transparent, non-activating, `ignoresMouseEvents`, with the buddy panel's level and
  collection behaviour, added with `addChildWindow(_:ordered: .above)` so it moves with the buddy (also while
  dragging). `BuddyPanelController` adds and removes it explicitly (`updatePlate`) instead of relying on how AppKit
  orders child windows with their parent.
- Placement (`NamePlateLayout`): centered under the buddy (the body is centered on the canvas),
  `NamePlateSprite.gap` below the feet, moved horizontally into the `visibleFrame` of the buddy's screen; never
  mirrored or moved above the buddy. Re-laid out on every `setOrigin`, after a drag and on screen parameter changes.
  Plate pixel: the buddy's scale divided by `NamePlateSprite.pixelDivisor`, at least one point (2 at the default
  scale 6).
- The text follows the snapshot right away, without waiting for the running clip (≤ 1.6 s of mismatch). The plate is
  redrawn only when its text changes. It stays in every animation mode and while petted, leaves with the buddy
  (fullscreen, hiding), and is hidden during the escape run itself (`BuddyEscape` suppresses it once the startle or
  yawn is over and lifts it after the arrival). The menu bar list is unchanged.

## Update check

`UpdateChecker` asks GitHub for the latest release and tells whether it is newer than the running app
(`CFBundleShortVersionString`). It is the app's only connection to the internet besides what the backends do.

- One request: `GET https://api.github.com/repos/jsyrovy/buddr/releases/latest` (`LatestRelease`), headers `Accept:
  application/vnd.github+json`, `X-GitHub-Api-Version`, user agent `Buddr/<version>` (GitHub refuses requests without
  one), ephemeral `URLSession`, timeout 15 s. It answers the latest *published* release only – never a draft (`make
  publish` leaves one) or a prerelease – so the app offers what the Homebrew cask offers. Read: `tag_name` (`v0.4`,
  compared number by number by `AppVersion`, so 0.10 > 0.9) and `html_url` (the release page). Without a login GitHub
  allows 60 requests an hour per IP address; another status than 200 is a failure (`UpdateError.status`).
- Set in the menu bar: "Check for Updates Daily" (`Preferences.checksForUpdates`, key `checksForUpdates`, **off** by
  default – the user's choice, the request reveals the IP address) checks at once when switched on or at launch, then
  every 24 h (`UpdateChecker.setDaily`); "Check Now" (`checkNow()`) checks once in any case. A check while one runs is
  skipped; a cancelled one (the loop switched off) leaves the previous result. Nothing is persisted: after a restart
  the result is unknown until the next check.
- Above the checkbox the running version with its commit ("Version 0.4 (4ceb8b3)", see "Toolchain and project").
- The list shows the last result under the checkbox: checking, up to date, a failure (⚠ + message), or "Buddr 0.4 is
  available" with "Download" (opens the release page) and, when the Homebrew cask is installed
  (`HomebrewCask.isInstalled`: `Caskroom/buddr` under `/opt/homebrew` or `/usr/local`, looked up once), the
  `brew upgrade` command, since an update outside Homebrew leaves the cask's version behind. No notifications, nothing
  on the buddy, no download or installation (Sparkle was rejected: a third-party dependency and its tools on the dev
  machine).
- Logs: category `updates`.

## Testing

- Swift Testing (`import Testing`, `@Test`, `#expect`). The test bundle is hosted by the app (`TEST_HOST`), so
  `@testable import Buddr` works. Under tests the `@main` entry point (`BuddrMain`) runs an empty `TestHostApp`
  instead of `BuddrApp` (`RuntimeEnvironment.isRunningTests`), so no panel, polling or menu bar item starts and the
  real app code needs no test guards.
- Checking the running app: `screencapture` needs the Screen Recording permission (without it: "could not create
  image from display"). Without it, render views offscreen with SwiftUI `ImageRenderer` in a throwaway test (it
  draws neither the content of a `ScrollView` nor AppKit-backed controls such as `.link` buttons), and
  inspect the panel with `CGWindowListCopyWindowInfo` (owner `Buddr`, layer 3 = `.floating`) – check that its
  bounds lie inside a screen, not just that it exists. Note that `NSScreen.main` is the screen with keyboard focus,
  not necessarily the built-in display.
- Fixtures in `BuddrTests/Fixtures` are real herdr 0.9.3 outputs, anonymized (home directory `/Users/me`, workspace
  labels, session UUID, machine IDs, labels and SSH targets): `session-list`, `agent-list`, `workspace-list`, `error`,
  `machine-list`. Edited variants derived from the same shapes: `session-list-multiple`, `agent-list-mixed` (all
  statuses, missing optional fields including `state_change_seq`, a future status), `agent-list-empty`,
  `machine-list-mixed` (a disabled machine). herdr-core: `core-terminal-list` (edited from a real herdr-core 0.1.16
  answer: shells, agents in herdr-app workspaces with `herdr.seen` labels – `t8` done with an unseen turn – an `hc run`
  agent without labels in `error`, a connected and an unreachable machine), `core-terminal-list-empty` and
  `core-error` (real). Never commit personal paths or names. Synchronized groups copy the JSON files flat into the
  test bundle's `Resources/`; load them with `Fixture.data("name")`.
- herdr logic is tested through `FakeCommandRunner` (canned output keyed by the joined arguments); `ProcessRunner` is
  tested with real `/bin/sh` processes (timeouts, SIGTERM-ignoring children, grandchildren holding the pipe).
  herdr-core logic is tested through `FakeHerdrCoreTransport` (one canned answer, records the request lines);
  `HerdrCoreSocketTransport` with real Unix sockets (`LineServer`: answers in chunks, a missing and a stale socket, a
  silent server, a closed connection, cancellation). Never point tests at the user's running core.
  Rex logic is tested through `FakeRexConnector` (a payload or an error code per `RexRequest`, records every round of
  requests and closed connections; answers are inline JSON in Rex 0.1.0-preview.19's shapes); `RexSocketConnector` and
  `WebSocketConnection` with `WebSocketServer` (a real Unix socket that speaks WebSocket: hello, out-of-order answers,
  events, pings, fragments, a refused upgrade, a close frame, a silent server, cancellation); `WebSocketProtocol` and
  the tunnel and `KERN_PROCARGS2` parsing as pure functions. Never point tests at the user's Rex servers.
- Logs: `os.Logger` subsystem `cz.jsyrovy.buddr`. Watch with
  `/usr/bin/log stream --level info --predicate 'subsystem == "cz.jsyrovy.buddr"'` – in zsh, plain `log` is a shell
  builtin.

### Test coverage

`make coverage` runs the tests and prints line coverage of the app target (collection is enabled in the scheme, so
Xcode shows it too). Line-level detail: `xcrun xccov view --archive --file <absolute path> build/Test.xcresult`. The
per-file summary of `xccov` can report wrong line counts for small files (seen with `OneShotSignal.swift`); trust the
line-level output.

Coverage is a tool for finding untested behaviour, not a goal. Writing tests is cheap, maintaining and reviewing them
is not: every test is a constraint on future changes. A test must assert observable behaviour (results, state
transitions, the commands that were run), not just execute lines – a test that only raises the number makes
refactoring harder and proves nothing. There is no global percentage target; the total is dominated by the UI layer,
which is deliberately not unit-tested.

Aim for ~100 %, every branch covered by a meaningful test – this is pure, deterministic logic where bugs hide and
tests are cheap and stable:

- `State/` – status decoding (including unknown future values), priority aggregation, `AgentOverview` grouping and
  ordering, `AttentionTracker` arrivals and order, `NamePlate` text.
- `Backends/` except `SourcePoller` and `AgentMonitor` – output parsing, the error envelope, binary lookup, concurrent
  fetching and failure isolation between sources, `ProcessRunner` timeouts / process groups / pipes held by
  grandchildren; herdr-core's answers, terminals as agents, machine states, the socket path and
  `HerdrCoreSocketTransport` (not running, timeouts, cancellation); Rex's WebSocket framing and handshake, the control
  connection, status records as agents, hosts and their tunnels.
- `Animation/` except `BuddyAnimationDriver` – the `BuddyAnimator` state machine, clip timing, `SplitMix64`.
- `Sprite/` data and models – the sheep's grids, every buddy's clips and what every buddy has to do (`Buddy`, checked for every
  `BuddyID`), `SheepSprites` frame composition, `PixelSprite`, `SpriteFrame`, the `PixelFont` glyphs, marks and
  truncation, the `NamePlateSprite` sprite.
- Placement math in `BuddyPanelController` (including the room reserved for the plate), `ScreenGeometry`,
  `EscapeRoute`, `NamePlateLayout`; `ScreenAnchor` and `PanelPositions` – corners, the choice of the display, the
  limit, the migration of the old origin.
- `HideMode` – which statuses are calm in each mode.
- `HoverFade` – fading, click-through, touching, ⌥, the delayed return.
- `Updates/` – `AppVersion` parsing and order, `LatestRelease` request and answers (through a fake transport; never
  ask the real GitHub in tests), `UpdateChecker` results and its daily loop (`ManualSleeper`, `ScriptedRelease`).
- `FullscreenDetector` – window list parsing and the covering rules (notch, zoomed windows, other displays, layers);
  `FullscreenDebounce` – on right away, off only after the delay.

Also aim high, but these need a seam or a rendering step – never real-time waiting:

- `SourcePoller`, `AgentMonitor`, `BuddyAnimationDriver`, `BuddyHiding` – timer-driven loops. They take injectable
  `sleep` (and the pollers `fetch`) closures, `AgentMonitor` one `SourcePoller.Feed` per kind of source; tests pass
  `ManualSleeper` (one per loop), which reports every sleep and suspends until `wake()`, so the loop is driven step by
  step, and `ScriptedFetch`. Tests that sleep are slow and flaky, which is worse than no test. `stop()` is async and
  returns once the loop has ended, so tests can check that nothing happens after it. `SourcePoller.cancel()` stops at
  once without waiting (nothing is reported after it); a restarted loop waits for the cancelled one, so two never
  overlap. `refresh()` is checked the same way: a sleep reported by `ManualSleeper` ends without `wake()`.
- `SpriteCanvas` – rendered with `ImageRenderer` and compared pixel by pixel with the grid (integer scale, no
  smoothing, transparency, layer order, opacity). This checks the actual output, which line coverage of a `Canvas`
  closure cannot.

Fine to leave uncovered:

- `App/` – `BuddrMain`, `BuddrApp`, `AppDelegate` and the non-test branch of `RuntimeEnvironment`. Covering them
  means starting the real panel, menu bar and herdr polling under tests, which defeats `TestHostApp` and makes tests
  depend on the machine. Keep these files pure wiring instead: logic that needs a test moves into a testable type.
- `Window/` SwiftUI / AppKit glue – `BuddyView`, `BuddyPanel` event handling, `FullscreenMonitor` (notifications, window
  server queries), `BuddyHover` (reads the real pointer), `BuddyEscape` (moving the real panel in real time), `NamePlatePanel` and showing the plate in
  `BuddyPanelController`. Check them by running the app.
- `Menu/` – `AgentListView` (layout only; the logic is in `AgentOverview`). Check it with `ImageRenderer` or the app.
- Defensive fallbacks that can only be reached by faking system calls, e.g. the `kill(pid, …)` fallback in
  `ProcessRunner.signalProcessGroup`, or failing `socket` / `poll` / `read` in `UnixSocket`; reading real `ssh`
  processes in `RexTunnels.find` (check it with Rex.app connected to a host).

Do not add abstractions to production code just to cover lines. A seam is justified when it makes meaningful behaviour
testable (a clock for the poller), not to reach one more branch.

## Measuring resource usage

`scripts/measure.swift` measures the running app from outside – there is no measuring code in the app. Run it with
`make -s measure ARGS="…"`: it is compiled once into `build/measure`, while running it through its shebang makes
`xcrun swift` compile it every time and keep ~300 MB for the whole measurement. `--help` lists the options.

- Every `--interval` (default 5 s) it reads the kernel's counters of the process (`proc_pid_rusage`, no root needed):
  CPU of the app, CPU of its exited child processes (the herdr calls, which Activity Monitor and `top` don't show),
  interrupt and idle wakeups, energy (the kernel's estimate in nJ, shown as mW) and `phys_footprint` (Activity
  Monitor's "Memory"). `avg` is over the whole run, `p95` / `max` over the samples; CPU is in % of one core.
- By default it runs until Ctrl-C (or `SIGTERM`) and prints a line per sample; `--duration` stops it. `--json` prints
  JSON on stdout (messages on stderr) and requires `--duration`, so an agent never waits for a Ctrl-C – agents always
  run it with `--json --duration …`.
- Every run is saved as `build/measurements/<time>-<release|debug>[-<label>].json` (snake_case keys with the units in
  the names, the summary before the samples). `show <file>` prints a saved run, `compare <a> <b>` a table with the
  deltas; it refuses Release vs. Debug and warns when the settings, the power source or profiling differ or a run is
  shorter than a minute.
- Measure the Release build (`make install`) for absolute numbers; Debug (`-Onone`) only against other Debug runs. The
  configuration is detected by `Buddr.debug.dylib` next to the executable and flagged in the output. A run also
  records the menu bar settings as the app uses them (backends, animation and remote machines change the cost a lot;
  the script mirrors the keys, choices and defaults of `Preferences`; runs saved before the backend choice show it as
  `–` and read herdr only) and warns when the app was built before the last commit,
  started less than a minute ago, or the settings changed during the run.
- `--profile` also records a Time Profiler trace (`xctrace`) next to the JSON; measuring starts once xctrace records
  (it takes a few seconds to attach).
- Several Buddr processes (a dev build next to the installed one, a test host) need `--pid`.

## README images

`scripts/screenshots.swift` renders the README images (`docs/images`) with the app's own code: `make screenshots`
compiles it together with every source file of `Buddr/` but `BuddrApp.swift` (the `@main` entry point), without
`DEBUG`. Run it after changing the sprites, the name plate or the menu bar list, and commit the images. The script
explains each image. It fails when README.md shows an image at another width than half its pixels (blurry pixel art)
or when the sample plate reads differently from `plateText` (the alt text of `blocked.gif` quotes it).

## Releasing

Releases are distributed outside the Mac App Store (the sandbox rules it out, see README): signed with Developer ID,
hardened runtime, notarized by Apple and stapled, so Gatekeeper opens a downloaded copy without warnings. The format is
a zip of `Buddr.app`, published as a GitHub release of the version's tag, and the Homebrew cask `buddr` in the tap
[`jsyrovy/homebrew-tap`](https://github.com/jsyrovy/homebrew-tap) (`brew install --cask jsyrovy/tap/buddr`). Not in
`homebrew/cask`: a self-submitted cask needs 90 forks, 90 watchers or 225 stars on GitHub.

- A release is made only by hand, never by a push. Between releases the version stays the last released one.
- Steps: set `MARKETING_VERSION` to the new `major.minor` (Xcode: target → General → Version, or both configurations in
  the pbxproj), add a section `## <version> – <YYYY-MM-DD>` to `CHANGELOG.md` (a few lines for users, drafted from
  `git log v<previous>..HEAD`), commit ("Release 0.2"), `git tag v0.2`, `make release`, `git push origin main v0.2`,
  `make publish`, then check the draft on GitHub and publish it. The tag is pushed only after a successful release; if
  it fails, fix, commit and move the unpushed tag (`git tag -f`).
- `scripts/release.sh` changes nothing in git. It checks the preconditions first (clean tree, tag, dated changelog
  section, identity, notary profile), then archives (signed with Developer ID right away, so there is no export step;
  build number = `git rev-list --count HEAD`), checks the signature, notarizes, staples, zips and checks the zip as a
  download with `syspolicy_check distribution`. A run takes a few minutes, most of it notarization.
- Output: `build/release/Buddr-<version>.zip`, its `.sha256`, `Buddr-<version>-dSYMs.zip` (for symbolicating crash
  reports) and the archive.
- `scripts/publish.sh` (needs `gh`, logged in) uploads the zip, its checksum and the dSYMs as a *draft* release of the
  tag, with the tag's `CHANGELOG.md` section as the notes; publishing stays a step on GitHub. It refuses when the zip
  doesn't match its checksum or wasn't built from the tag (build number), the tag isn't on GitHub as it is locally, or
  the release exists already.
- The cask (`Casks/buddr.rb` in the tap) is updated by `.github/workflows/homebrew.yml` when a release is published
  (never for a draft or a prerelease): it checks the zip of the release against its `.sha256`, sets `version` and
  `sha256` and pushes to the tap with a deploy key with write access (secret `HOMEBREW_TAP_DEPLOY_KEY` of this
  repository). It refuses a version older than the cask's and changes nothing when the cask has it already; run it by
  hand (`gh workflow run homebrew.yml -f tag=v0.2`) to retry. Checking a change of the cask itself: the tap's README.
- Credentials live in the login keychain only, never in the repo: the identity "Developer ID Application: Jiri Syrovy
  (DZ7S6R9RRN)" (expires 2027-12-05; renew it before, already shipped versions keep working thanks to the timestamp)
  and the `notarytool` keychain profile `notary` (an App Store Connect API team key with the Developer role;
  `NOTARY_PROFILE` overrides the name). Both belong to the team, not to Buddr; the owner keeps backups outside the repo.
- Hardened runtime: ad-hoc Release builds (`make install`, CI) have it too, so everyday use runs like a release; the
  Developer ID build was checked with it (subprocesses, sockets, `--machine` over SSH). It stays off in Debug: Xcode
  left it out of the ad-hoc Debug signature even when enabled, and forced on (`--options=runtime`), library
  validation rejects the ad-hoc `Buddr.debug.dylib` and test bundle (the test host crashes). No entitlements are
  needed.
- Pitfall: `syspolicy_check notary-submission` includes a Gatekeeper assessment and rejects every app that is not
  notarized yet, so it can't serve as a check before notarization.
