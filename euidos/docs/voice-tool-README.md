# The voice-area tool

One tool on top of Excalidraw: **voice area**. Arm it, then draw and talk. A stroke **selects a region** — it is
not a drawing: while the transcript is on its way the region is faint dashed scaffolding (a bounding box, or the
line itself) with an animated placeholder inside it, and when the words land the scaffolding is deleted, leaving
the transcript alone on the canvas at the largest font size that fits the region you drew. Strokes never wait for
transcripts: several can be in flight at once and results land by element id in whatever order they arrive.

**Where it lives.** Built in 0.1.0 as a standalone wrapper app (`whiteboard/`) around the published
`@excalidraw/excalidraw` 0.18.1; ported in 0.2.0 phase 2 into the fork's own app, and the wrapper was deleted. The
modules are now `excalidraw-app/voice/`, the unit tests `excalidraw-app/voice/__tests__/`, the Playwright gates
`euidos/e2e/voice/`, the kiosk probes `euidos/scripts/kiosk/`, the casebook
`euidos/casebook/iteration/0.1.0-voice-areas/`. The spec — the model, the invariants, the never-list — is
`euidos/docs/voice-tool-CLAUDE.md`; read it before changing anything here.

**Repo:** the **euidos/excalidraw** fork (github.com/euidos/excalidraw, branch `master`); the fork is the project
repo so upstream Excalidraw merges in (`git fetch upstream && git merge upstream/master`) and our code never lives
in a second repository. The working clone is on **dev-woo** at `/root/dev_workspaces/excalidraw` (`ssh dev-woo`,
key-based root over the tailnet). Private, no licence — treat it as the founder's code.

**Where it runs.** The **hosted board** (euidos-internal: `https://euidos-internal.pony-bellatrix.ts.net` on the
tailnet, `https://board.euid.win` behind the board's oauth2-proxy with the login at auth.euid.win) is the one this
code ships to; boards there are shared and persisted through `/api` (`excalidraw-app/data/euidosStorage.ts`), so the
voice tool's scaffolding is broadcast to peers and swept on every load. The **wall kiosk**, a wall-mounted touch
display in the founder's office driven by a small Ubuntu 24.04 PC (tailnet device `whiteboard`), runs that same
hosted board: Chromium in app mode on the wall's room at `https://board.euid.win`, signed in as
`whiteboard@euidos.ai` ("The wall kiosk" below).

## Setup

Node 22 and yarn 1.22.22 (`corepack enable`), from the fork root:

```sh
yarn install --frozen-lockfile        # only if node_modules is missing/stale
euidos/scripts/build-app.sh           # → excalidraw-app/build/
yarn start                            # dev server on :3000 with /api proxied
```

## Using it on the whiteboard

1. **Arm it.** Hold **F9**, or tap the mic button to latch it on; tap again to turn it off — a tap of any
   length latches. If the microphone is dead the tool refuses to arm and says why in a toast.

   *Reading the icon:* idle is a plain outline. While armed, **the mic capsule fills from the bottom in
   proportion to how loud the room is** and a ring around it grows with the same number, so "is it listening"
   is answerable from across the room. The fill turns **green** while the app has decided the sound is speech
   and is keeping it (the VAD's own verdict) — that green is "your voice is being recognised"; a grey fill that
   never turns green means the room is loud but nothing crossed the speech threshold, which is a **VAD
   threshold** to adjust in settings. A small red dot pulses whenever the stream is open, even in silence.

   *Finding the button:* it sits **inside the library's own toolbar island at the top of the screen**, appended
   **after the last native tool** (the one at the right end of the row: lock, hand, selection, rectangle,
   diamond, ellipse, arrow, line, draw, text, image, eraser, frame, …) and before the divider and the "more
   tools" chevron. It is a line-art **microphone glyph** (capsule head, U-shaped cradle, short stand) with the
   keybinding **F9** in its corner (the capsule doubles as the level meter above), same size and frame as every
   native tool button; `aria-label` is
   **"Voice area"** and `data-testid` is `toolbar-voice`. The circular-arrow **retry** button appears
   immediately to its right — but only once at least one transcription has failed; with nothing failed it is
   hidden, so an unarmed, healthy board shows the mic alone.
2. **Draw while you speak.** A rough oval or box selects a rectangular region and the text is fitted inside it; a
   roughly horizontal stroke selects a line and the text sits along it (underline-style); a near-vertical stroke
   selects a region too. A tap does nothing. **The words start appearing while you are still talking** — a faint
   preview of the sentence so far, refreshed roughly every second and a bit (Interim results, in settings) — and the
   finished transcript lands the moment you lift the pen, because it was already being recognised while you were
   drawing, not after.
3. **Keep going.** Draw the next shape and keep talking — nothing waits. A badge on the mic button counts what is
   still pending.
4. **Speak without drawing** and the words land as plain text where you last touched the board.
5. **Exact regions:** pick a native tool first (rectangle, ellipse, diamond, line), then arm. The shape you draw
   with that tool becomes the region marker as-is, so you get exact geometry instead of a recognised freehand one —
   and, like any marker, it disappears when the words land. Otherwise the tool switches to freedraw for the hold and
   switches back afterwards.
6. **Region states:** a faint dashed marker + "·/··/···" means the transcript is on its way; when it arrives the
   marker is deleted and only the words remain. **⚠ STT** in red means the server did not answer — that one KEEPS
   its dashed marker so the retry button (the circular arrow that appears next to the mic only when something has
   failed) has a visible target; it re-sends everything that failed (the audio is kept in memory until the page
   reloads), and a failure never overwrites words that already landed. If you said nothing, the marker and the
   placeholder both go when you disarm and a toast says **"No speech heard for that shape"** (or "N regions removed
   — nothing was said") — a drop leaves no ⚠ and no retry, so the toast is how you tell it from a region still
   waiting. Regions you draw are never removed mid-take, so you can lay out several boxes before you start talking.
   Delete a shape while it is pending and its transcript is dropped silently. If a reload catches a pending take,
   the next boot sweeps the leftover markers, placeholders and stranded ⚠ warnings away.

### How the words find their region

The microphone runs continuously while armed and the app cuts it at **silence**, not at your strokes: one speech
burst bounded by silence is one *utterance*. An utterance goes to the latest region whose pen-down happened no
later than **1.5 s after the utterance started** (the pre-roll), so saying the label a beat *before* you draw the
box still lands it in that box; if you draw first and then talk, it lands there too. Practical consequences for
the founder: **pause briefly between labels** so the app can tell them apart — run-on speech across two strokes
is one utterance and goes to one region; several sentences spoken over one region all land in it (appended in the
order spoken, the text refitted to the region each time); speech that no region can claim becomes free text where
the pen last was; palm taps, pans and stray contacts never cut audio, because only silence does. Each utterance is sent as its
own clip (speech plus 250 ms of padding), so mixed Korean/English talk is detected per utterance instead of one
language swallowing the other. Bursts shorter than 0.4 s and known near-silence hallucinations ("감사합니다",
"thanks for watching", "Subtitles by amara.org", …) are dropped rather than written. A drop is never silent: the
filtered text is toasted as **Filtered: "…"** for 2.5 s, and the mic button's tooltip carries a running
**dropped N** with the last one, so a filter that ate real speech is visible instead of looking like a quiet room.

### Settings

Open the **top-left menu** (the hamburger, next to Open / Export image / Reset the canvas) and pick
**Voice settings…**; the panel opens under it. The mic button in the toolbar only latches — no gesture on it
opens settings, because on the IR frame a "tap" is routinely 700 ms and long-press used to steal those taps.

| Setting | Default | What it is for |
| --- | --- | --- |
| STT URL | `http://100.81.33.83:8770` on loopback (a local build); `<origin>/stt` anywhere else (the hosted board and the wall, proxied by nginx) | Any OpenAI-compatible transcription endpoint works as a stand-in. |
| Language | auto | Force `ko` or `en` when auto-detection keeps guessing wrong. Those two are the only languages enabled: the STT server's own allow-list (`STT_LANGUAGES`, default `ko,en`) restricts auto-detection to them and answers any other explicit language with 400, which is what stopped Korean coming back as Japanese. A stored `ja`/`zh` from an older build is reset to auto on load. |
| Prompt | empty | Hint words (names, jargon) handed to whisper. |
| Microphone | Default | The whiteboard has several inputs; an exact device that fails falls back to the default. |
| Max font size | 96 | Upper bound for text inside an area. |
| Line max / **line min** font size | 36 / 14 | Text along a line shrinks to fit the line, but never below the line minimum: at that floor it wraps to the line's length and grows upward instead of shrinking past legibility. |
| **Pre-roll (ms)** | 1500 | How long speech may start *before* its stroke and still belong to it. Raise it if you habitually name a box well before drawing it; lower it if labels keep jumping to the next shape. |
| **Interim results every (ms)** | 1200 | While you are still speaking, the sentence so far is transcribed and previewed in the region at 45% opacity, this long after the previous preview came back. **0 turns previews off** (the final transcript is unaffected). Higher = fewer, longer previews; the preview never becomes the transcript, and a reload always sweeps it. |
| **VAD threshold** + **level bar** | 0.012 | The loudness floor that counts as speech, as a slider over a live level meter with the threshold marked on the same scale — both are drawn from the raw RMS the capture emits (`excalidraw-app/voice/level.ts`, full scale 0.06), so what you see is what the VAD compares. Talk normally and watch the bar: the marker belongs below your speech and above the room's idle noise. The effective floor is whichever is higher, this value or 3× the measured room noise. |
| **Warm mic on boot** | on | Acquire the microphone at page load so the first arm records instantly. Turn it off if you do not want the mic light on until you arm (the e2e turns it off to time fixtures). |

### Which stroke selects which region

Recognition is pure geometry on the raw stroke points (`excalidraw-app/voice/stroke.ts`). Gesture thresholds are **screen** pixels:
they are divided by the current zoom at the call site, so the same physical gesture recognises the same at any
zoom.

**The numbers below are a copy, not the source of truth, and they can drift.** The defaults live as JSDoc on
`RecognizeOptions` in `excalidraw-app/voice/contracts.ts` (`minSize`, `lineDeviation`, `rectFill`, `maxLineAngleDeg`,
`verticalLineAreaWidth`) and the chord/path rule is `MIN_CHORD_PATH_RATIO` in `excalidraw-app/voice/stroke.ts`; read those two
files before trusting a number here or recalibrating one — `grep -n "Default" excalidraw-app/voice/contracts.ts` prints the whole
set. They are `RecognizeOptions` overrides passed at the call site, not user settings: changing a default means
editing the contract, which is a design decision, and `test/unit/stroke.test.ts` is what proves the new value.

| Stroke | Test (defaults) | Region |
| --- | --- | --- |
| Tap / tiny flick | bounding-box diagonal < **12 px** | nothing — no shape |
| Straight-ish, within **60°** of horizontal | every point within **12 %** of the chord length off the line start→end, and the chord ≥ **70 %** of the travelled path | **line**, text along it (a 300 px swipe sloping 20° still counts) |
| Straight-ish, steeper than **60°** | same straightness test | **box**, widened to at least **80 px** so words fit |
| Curved or closed, filling ≥ **87 %** of its bounding box | polygon area ÷ bbox area | **box** (a boxy scribble) |
| Curved or closed, filling < **87 %** | same ratio — a circle fills ~79 % | **box** (the oval's bounding box; the outline itself is never kept) |

The 70 % chord/path rule keeps a back-and-forth scribble from reading as a line.

## Verifying

```sh
yarn vitest run excalidraw-app/voice                 # unit: stroke geometry, VAD, assignment, capture, controller,
                                                     # persist (incl. the collab-load sweep), stt — no browser
yarn test:typecheck                                  # tsc over the monorepo
euidos/scripts/build-app.sh                          # the artifact the e2e runs against
curl -sf http://100.81.33.83:8770/health             # must say warm:true — see below
cd euidos/e2e/voice && npm run e2e                   # Playwright: real browser, fake mic, REAL STT, retries: 0
```

The e2e serves `excalidraw-app/build` with `vite preview` on `127.0.0.1:4173` itself (a stale build is a stale
run — build first), but it needs the STT server reachable. **The
suite never checks `/health` itself, so its exit code cannot tell you the server was up.** Always
`curl -sf http://100.81.33.83:8770/health` first; only then is a result meaningful:

- **Green with STT up** — the real proof.
- **STT down** — the geometry and failure-path cases (G3, G5a–c, G6, the native-tool case) still pass, but every
  gate that asserts a transcript (G1, G2, G4a–d) fails, so the run exits **non-zero**. That red is honest but
  ambiguous: it looks exactly like a regression in this app. Re-run against a warm server before believing it.
- **A green run is never possible with the server down**, so green does imply STT answered — but a red one tells
  you nothing until you have checked `/health`.

Screenshots land in `euidos/e2e/voice/test-results/evidence/`, the run log in `test-results/last-run.txt`, the
HTML report in `playwright-report/`. A flake is a failure: the suite runs with no retries on purpose.

Loopback is load-bearing here: `contracts.defaultSttUrl` dials `100.81.33.83:8770` directly from `127.0.0.1` and
posts to `<origin>/stt` from anything else, so the suite needs no proxy while the hosted board goes through
nginx's (identity-stripping) `/stt/` location.

Quick check of a running preview without the full suite: `node euidos/scripts/kiosk/smoke.mjs` (toolbar, debug
surface, fonts, mic) writes `/tmp/smoke.png`.

## Deploy

**The hosted board** is the live target: `fleet-infra/scripts/deploy-whiteboard.sh <ref>` builds the fork and
ships the bundle + the storage image to euidos-internal. Nothing in this directory deploys it.

**Kill switch.** Build with `VITE_APP_ENABLE_VOICE=false` and the tool is gone: no toolbar button, no main-menu
entry, no microphone prompt, no `window.__excalidrawVoice`. Fail-open — only that exact string disables it, so
the e2e suite, the hosted build and `yarn start` (none of which set it) are unaffected. It exists for the same
reason `VITE_APP_ENABLE_PWA` and `VITE_APP_ENABLE_TRACKING` do: a fork-only surface that a bad rebase against
upstream's toolbar markup, or an origin where nobody speaks, should be able to switch off without a code change.

**The wall kiosk.** It runs the deployed board, so a deploy of the hosted board reaches it on its next reload;
nothing deploys to the wall itself. The same facts, from the hosting side, are in fleet-infra
`stacks/euidos-internal/README.md` ("The wall kiosk").

- **Device:** the tailnet device `whiteboard` (Ubuntu 24.04, GNOME, user `euidos`, `tag:devbox-woo`), reached by
  Tailscale SSH as root from dev-woo (`ssh root@whiteboard`).
- **Start:** at login, `~/.config/autostart/excalidraw.desktop` runs `/usr/local/bin/excalidraw`, which is
  `euidos/scripts/kiosk/excalidraw-launcher.sh` (install: copy it there, mode 0755). It opens Chromium in app mode on
  the wall's room URL, read from `~/.config/excalidraw/wall-url` (0600, only on the wall: the room's key is after
  `#` and never goes in the repo; `WALL_URL` in the environment overrides it, and without either the board's room
  list opens), with `--use-fake-ui-for-media-stream` (the microphone without a prompt) and
  `--remote-debugging-port=9222` (CDP on localhost, for probes from dev-woo).
- **Sign-in:** `whiteboard@euidos.ai` (account kind person, groups `kiosk` and `staff`) through the board's
  oauth2-proxy at board.euid.win: a 30-day cookie, refreshed hourly.
- **Credentials:** only on the wall, in KeePassXC (`~/Passkeys/wall.kdbx` + `wall.keyx`, autostart
  `keepassxc-wall.desktop`): a passkey for auth.euid.win and the login password (entry "의도스 (auth.euid.win)").
  Chromium reaches KeePassXC through the KeePassXC-Browser extension and a socket bridge
  (`~/.local/bin/kpx-bridge.py`, user unit `kpx-bridge.service`).
- **Re-login** (rarely needed: the cookie expired or the tokens were revoked):
  1. At the wall, type `whiteboard@euidos.ai`.
  2. Paste the password from KeePassXC.
  3. Approve "Authenticate" in KeePassXC's passkey dialog. If the page just waits (about 60 s): KeePassXC unlocked
     itself at start with the key file and its browser service has no current database (KeePassXC behaviour), so
     lock and unlock it once in its window (Ctrl+L, then Unlock) and try again.
  4. Reopen the board (restart the kiosk app) to get back to the room.

The pre-port static path (`euidos/scripts/kiosk/deploy-static.sh`, the `127.0.0.1:8765` file server,
`excalidraw.service`) is history: the script cannot run and must not be made to.

### Probing the live kiosk

Open the CDP tunnel from dev-woo once, then run any probe against it:

```sh
ssh -f -N -L 9223:127.0.0.1:9222 root@whiteboard
node euidos/scripts/kiosk/kiosk-probe.mjs /tmp/kiosk.png [--stroke]
```

**The probes predate the hosted board.** They pick the wall's page by the old local origin `127.0.0.1:8765`, so
against today's wall (`https://board.euid.win`) they find no page until that match is updated;
`kiosk-offset-check.mjs` also fetches the STT host over plain HTTP, which an HTTPS page refuses as mixed content,
and `kiosk-restore.mjs` reads `localStorage`, where hosted boards do not live. The board on the wall is a real
shared board: a probe may only add and remove its own elements (voice-tool-CLAUDE.md, "Never").

| Probe | What it answers |
| --- | --- |
| `kiosk-probe.mjs [png] [--stroke]` | Is the wrapper loaded? URL, `status()`, `settings()`, mic device list, STT `/health` **as seen from the whiteboard**, font check, element count, screenshot. `--stroke` draws one F9-held ellipse with the **real room microphone** and waits for the transcript — the whole pipeline end to end. |
| `kiosk-mic-check.mjs` | Records 3 s from **every** audio input and reports blob bytes, decoded duration, sample rate and peak. Use when a mic is present but produces nothing. |
| `kiosk-blob-check.mjs` | Arms and disarms the app's own controller with no stroke (the orphan path) while intercepting the upload: what was actually POSTed (bytes, decoded seconds) and what the server answered. Use when transcripts come back empty or wrong. |
| `kiosk-offset-check.mjs` | Independent of the app: opens the mic, waits 20 s, records 3 s, sends it straight to the STT server. Separates "our capture is wrong" from "this mic/server is wrong", and shows the round-trip latency. |
| `stt-abort-check.mjs` | Not a kiosk probe: fires two requests at the STT server from a real Chromium page and aborts the second while it is queued behind the GPU, then checks that `/health.skipped` went up. Run it after any change to the server's locking, and serve a build first (the page has to come from a real origin). |

(There is no `kiosk-clear.mjs` any more. It wiped the founder's live board on 2026-09-18 and was deleted; a probe
may only remove elements it created itself, by id.)

## Speech-to-text server

The app talks to an OpenAI-compatible endpoint (`POST /v1/audio/transcriptions`, `GET /health`), by default
`http://100.81.33.83:8770`. That is faster-whisper on **desktop-woo**, the founder's own Windows desktop on the
same LAN as the whiteboard — **the founder is the owner and the only contact; there is no on-call and no
redundancy.** It runs as the logon scheduled task "STT server" (files in `C:\Users\jeeni\stt`; source mirrored at
/root/dev_workspaces/stt-server), warm ~10 s after start. CORS is open so both the whiteboard and dev builds can
reach it. Nothing is sent anywhere else; there is no cloud path.

One take at a time runs on the GPU. Since round 5 that queue is held by an `asyncio` lock in the request handler and
the handler asks `request.is_disconnected()` the moment it acquires it: a request the browser has already abandoned —
which is what an interim slice becomes as soon as a newer one is cut — is answered **499** without costing any GPU
time, counted in `/health.skipped` and logged as `skipped abandoned request after Xs queued`. So the final take of an
utterance never waits behind previews of itself.

## Test clips

`euidos/e2e/voice/fixtures/` holds real 16 kHz mono WAVs used as Chromium's fake microphone: `jfk.wav` (11 s English),
`en-short`/`en-long`, `ko-short`/`ko-long`/`ko-mixed` (Korean TTS), and `three-utterances.wav` — three labels
separated by real silence, with `three-utterances.json` naming the words expected in each shape; that one is what
proves attribution. `jfk-dense.wav` and `silence.wav` are generated on first use by the e2e helpers.

## Troubleshooting

- **The tool will not arm.** That is the mic channel doing its job: the toast and `status().lastError` say
  whether it was denied, missing or errored. On the kiosk that usually means the launcher lost
  `--use-fake-ui-for-media-stream`, or snap Chromium's `audio-record` interface is disconnected; in a normal
  browser, allow the microphone for the origin. Confirm the hardware with `euidos/scripts/kiosk/kiosk-mic-check.mjs`, then
  pick the right input in the settings panel.
- **It arms but hears nothing / every burst is dropped.** Open the settings panel and watch the level bar while
  talking: if the bar barely moves, it is the input device; if it moves but stays under the threshold marker,
  lower the VAD threshold. Bursts under 0.4 s are dropped by design.
- **Words land in the wrong shape.** Pause longer between labels (one silence = one utterance), and tune
  **pre-roll**: too low and a label spoken before its box goes to the previous shape, too high and it jumps to
  the next one.
- **⚠ STT everywhere.** Each step is one of the ways the single STT host fails.
  1. `curl http://100.81.33.83:8770/health` from the whiteboard and from dev-woo. A first request right after a
     start can time out while the model loads — wait ~10 s and retry before concluding anything.
  2. Service stopped: `ssh stt-desktop`, then `schtasks /End /TN "STT server" && schtasks /Run /TN "STT server"`,
     wait ~10 s, hit retry in the app.
  3. Host asleep, rebooted to a login screen, or re-addressed: the task only runs at the founder's logon, so an
     unattended reboot leaves it down until someone logs in. Check `tailscale status | grep desktop-woo` and put
     the current URL into the settings panel.
  4. Down longer: ask the founder — it is their desktop and nobody else can power it on. Meanwhile the app
     degrades honestly (a failed take KEEPS its dashed region marker and shows ⚠ STT, audio held for retry until
     reload) and the e2e transcript assertions are meaningless.
- **Boxes render but the text is Helvetica.** The webfonts did not load, and text metrics are font metrics, so the
  fitted sizes will be wrong too. In this app the fonts are the APP's own pipeline (`woff2BrowserPlugin` in
  `excalidraw-app/vite.config.mts`, emitted to `build/fonts/`, with `window.EXCALIDRAW_ASSET_PATH` set in
  `index.html`) — there is no `copy-fonts` step any more. Check that `build/fonts/` shipped and that
  `document.fonts.check("20px Excalifont")` is true after a `document.fonts.load`.
- **Old drawings missing.** A shared board lives in `/api` on the hosted board; open it from the boards list or its
  link. A drawing that was never shared lives only in the browser: the app reads the vanilla keys `excalidraw`,
  `excalidraw-state`, `excalidraw-library`, `excalidraw-theme` and the `files-db` IndexedDB store, all per-origin,
  so a different port, hostname or profile shows an empty canvas; the old data is not lost, it is on the other
  origin (the pre-port wall build kept its board at `http://127.0.0.1:8765`).
