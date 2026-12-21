<p align="center"><img src="Peek_icon_1024.png" width="128" alt="Peek app icon: the yellow peek wordmark on blue"></p>

# Peek

Peek turns a confusing event program (a PDF, a poster photo or a screenshot) into a clear view of what you can still catch, when, and where. It reads the program on your iPhone with Apple's on-device model, checks every session against the printed text, and puts your next session on the Lock Screen.

> **Language support:** Peek reads programs in English only for now. Reading Arabic programs is not working yet; we are working on it. The app's own interface is available in English and Arabic.

**Demo:** [Peek landing page](https://rwanabdelsalam.github.io/Peek-App/) · [Watch the launch video](docs/media/Peek-launch-video-sound.mp4)

| Import | Check | Go |
|---|---|---|
| <img src="docs/media/launch-shots/1-import.png" width="240" alt="Import screen: photos, scan, PDF or sample"> | <img src="docs/media/launch-shots/2-review.png" width="240" alt="Review screen with a room conflict to pick"> | <img src="docs/media/launch-shots/4-home.png" width="240" alt="Home with the next session as a ticket and a countdown"> |

**Try it:** Peek isn't on the App Store yet. To run it on your own iPhone, follow [Build and run](#9-build-and-run). A free Apple ID is enough; the install lasts 7 days.

## 1. The problem

Workshops, university events, art weeks and small conferences often share their schedule only as a PDF or an image. Between sessions, on a phone, that means pinch-zooming a grid of columns, working out which day you're on, and guessing which room a session moved to. Peek answers one question quickly: what's next for me, and where is it?

## 2. How the AI stays honest

**The model reads, Swift decides.** Apple's Foundation Models framework does one job: it copies sessions out of the program text into a `@Generable` structure, "as printed", citing the numbered lines it read. Everything after that is plain, unit-tested Swift in `Peek/Logic/`.

- **Source-line validation.** Every session must cite lines that exist, and its title and start time must appear in those lines. Rooms or speakers that aren't in the text are dropped and flagged. A session that fails is rejected, never repaired by guessing (`ExtractionValidator`).
- **Corrective retry.** If a chunk has rejections, Peek retries it once and tells the model exactly what failed ("the start time "10:30" isn't in the lines it cites"). It keeps the better attempt.
- **Conflicts shown, never guessed.** Two rooms or two times printed for one session become a conflict the user resolves. Times without AM/PM between 1 and 7, low OCR confidence, unknown days, dates outside the event and very long sessions are marked "Check this", each with a plain reason and the original line.
- **Times are parsed by Swift.** `TimeParser` handles 12- and 24-hour clocks, Arabic-Indic digits, Arabic AM/PM words and "Day 2" headings. Dates are computed in the event's time zone with `Calendar`, so they stay right when you travel.
- **Program text is content, not instructions.** The model's instructions say so, and an `InjectionGuard` rejects sessions cited from lines that read like instructions to an AI. A model test checks that a program with injected instructions extracts the same as the clean one.
- **Tool-grounded Ask Peek.** Questions like "what's on in Hall B after 2?" go to the model with three tools: `findSessions`, `checkOverlap` and `timeUntil`. The session cards you see come from what the tools returned, not from the model's text. If the model calls no tool, or the tools find nothing, Peek shows a fixed message instead of the model's words.
- **Honest availability.** If Apple Intelligence is off, not ready or not supported, Peek says which, and the rest of the app (shared `.peek` files, manual sessions, widget, reminders) still works.

## 3. Friction design

- **Organiser share.** An organiser reviews the program once and shares a `.peek` file or a QR code. Attendees import it with no AI step. Files are strictly validated (schema, version, sizes, dates).
- **Live Activity.** "Show Now", or "Start 30 min Before" (a scheduled start). The countdown runs by itself. It moves on to the next session when Peek is opened, or from a Shortcuts automation.
- **Widget.** Small and medium Home Screen widgets show the session on now or next, with timeline entries at every start and end.
- **Notifications.** A reminder before each starred session (lead time in Settings).
- **App Intents.** "What's next in Peek?" in Siri, Spotlight, Shortcuts and the Action button.
- **Offline.** No network code at all. Everything works in airplane mode.

## 4. Privacy and security

- Nothing leaves the iPhone. No accounts, analytics, tracking or network requests. The App Store privacy label is "Data Not Collected".
- Programs are read with Vision, PDFKit and the on-device model only.
- The schedule store and widget snapshot use iOS data protection. Settings has "Delete All Data".
- Imports have size, page and photo limits. `.peek` files are untrusted input with a strict decoder.
- Privacy manifests (`PrivacyInfo.xcprivacy`) for the app and the widget.

## 5. Accessibility and localisation

- VoiceOver labels on every card ("title, room, time, starts in 8 min, starred"). Star buttons are separate elements.
- Dynamic Type everywhere: titles and times wrap instead of truncating.
- Status is always an icon plus a word, never color alone. Increase Contrast uses high-contrast brand colors.
- Reduce Motion removes the zoom transitions and onboarding animation.
- Interface in English and Arabic, with a right-to-left layout. Reading programs works in English only for now. Arabic text is recognized correctly, but Apple's on-device model does not support Arabic yet, so Peek cannot find the sessions in an Arabic program. Reading Arabic programs is in progress.

## 6. Architecture

```mermaid
flowchart LR
    subgraph Import
        A[Photos / Camera / Files / PDF] --> B[Vision OCR + PDFKit]
        B --> C[LineGrouper: rows from boxes]
        P[.peek file / QR] --> V[PeekFileCodec: strict decode]
    end
    subgraph "AI pipeline"
        C --> D[Chunker]
        D --> E[Foundation Models: @Generable sessions]
        E --> F[ExtractionValidator + InjectionGuard]
        F -- rejections --> G[Corrective retry once]
        G --> F
        F --> H[SessionMerger]
    end
    H --> R[Review: Check this / conflicts]
    V --> S
    R --> S[(SwiftData store)]
    S --> Q[Ask Peek tools] --> E2[Foundation Models with tools]
    S --> N[Snapshot in App Group]
    N --> W[Widget extension]
    N --> L[Live Activity]
    N --> I[App Intents]
    S --> U[Notifications]
```

Targets: `Peek` (app), `PeekWidgetExtension` (widget and Live Activity), `PeekTests` (Swift Testing), `PeekUITests`. Code shared by the app and the widget is in `Shared/`.

## 7. Evaluation

Debug builds have two tools in Settings > Developer:

- **Evaluation** runs every program in `Peek/Resources/EvalSamples/` through the real pipeline on the device and reports sessions found, matches to the ground truth (title, day, start and room), "Check this", conflicts, first-try validity and time. It exports a CSV. The format is in `docs/EVALUATION.md`.
- **User Test Timer** times one task, "Find your next session", with the printed PDF or with Peek, per participant code. Results stay on the device and export as CSV.

All runs are on a real iPhone 17, iOS 27.2.1 (24B156), on 21 December 2026. "Matched" means title, day, start time and room all agree with the hand-written ground truth. "Wrong, not flagged" counts found sessions that match nothing and were shown as ready, with no "Check this" or conflict flag. The programs are synthetic and made for this test (`scripts/eval/make_samples.swift`). Each set of samples was committed before the runs that used it.

**How the runs were done.**
1. 11 programs (01–10 and the plain-text sample) were measured at commit 4f189f3.
2. The worst layouts were grids, cards and two-column pages. To test a fix for them fairly, 4 more column-layout programs (11–14) were made and committed before the fix and never used to tune it. They were measured once with the old code (b588426).
3. The line-grouping fix (849981e) changes how text is put back into lines. It reads side-by-side columns one after the other, turns a grid with rooms as column headers into one line per session with its room, and joins a room printed under a title to that session. The model and the Swift checks did not change.
4. After the fix, all 15 programs were run twice. Both runs are reported. The model's output varies between runs even with the same code: the poster photo scored 5 of 5 at 4f189f3 and 0 of 5 at b588426.

Sessions matched per program:

| Sample | Type | In program | Before (4f189f3) | Before (b588426) | After, run 1 | After, run 2 |
|---|---|---|---|---|---|---|
| `eval-01-pdf-grid.pdf` | PDF grid, rooms as columns | 8 | 1 | 1 | 7 | 7 |
| `eval-02-poster-photo.jpg` | Poster photo, 12-hour | 5 | 5 | 0 | 4 | 4 |
| `eval-03-screenshot.png` | Phone screenshot, cards | 6 | 1 | 1 | 0 | 0 |
| `eval-04-multiday.pdf` | PDF, 3 days | 9 | 9 | 9 | 9 | 9 |
| `eval-05-12h-times.pdf` | PDF, 12-hour incl. noon | 7 | 7 | 7 | 7 | 7 |
| `eval-06-dated-headings.png` | Image, date headings | 6 | 6 | 6 | 6 | 6 |
| `eval-07-two-rooms.pdf` | PDF, two rooms printed | 6 | 6 | 6 | 6 | 6 |
| `eval-08-tilted-photo.jpg` | Tilted photo | 5 | 5 | 5 | 5 | 5 |
| `eval-09-speakers.png` | Image, speaker lines | 6 | 5 | 5 | 6 | 5 |
| `eval-10-two-columns.pdf` | PDF, two page columns | 12 | 1 | 1 | 12 | 12 |
| `eval-11-grid-three-rooms.pdf` | PDF grid, three rooms (held out) | 8 | – | 0 | 0 | 0 |
| `eval-12-dark-cards.png` | Dark screenshot, cards (held out) | 5 | – | 1 | 1 | 1 |
| `eval-13-days-side-by-side.png` | Two days side by side (held out) | 6 | – | 0 | 5 | 5 |
| `eval-14-agenda-table.pdf` | Four-column table (held out) | 6 | – | 6 | 6 | 6 |
| `eval-synthetic-design-week.txt` | Plain text, 2 days | 5 | 5 | 5 | 5 | 5 |

Totals:

| Run | Programs | In program | Found | Matched | Check this | Conflicts | Wrong, not flagged | Valid first try | Median s |
|---|---|---|---|---|---|---|---|---|---|
| Before, 4f189f3 | 01–10 + text | 75 | 66 | 51 | 13 | 10 | 1 | 9 of 11 | 3.94 |
| Before, b588426 | 01–10 + text | 75 | 66 | 46 | 18 | 10 | 1 | 9 of 11 | 4.00 |
| Before, b588426 | 11–14 held out | 25 | 11 | 7 | 1 | 3 | 0 | 2 of 4 | 4.98 |
| After, run 1 | 01–10 + text | 75 | 67 | 67 | 0 | 5 | 0 | 9 of 11 | 4.82 |
| After, run 2 | 01–10 + text | 75 | 66 | 66 | 0 | 5 | 0 | 9 of 11 | 4.81 |
| After, run 1 | 11–14 held out | 25 | 13 | 12 | 1 | 0 | 0 | 1 of 4 | 6.14 |
| After, run 2 | 11–14 held out | 25 | 16 | 12 | 4 | 0 | 0 | 1 of 4 | 9.18 |
| After, run 1 | all 15 | 100 | 80 | 79 | 1 | 5 | 0 | 10 of 15 | 5.88 |
| After, run 2 | all 15 | 100 | 82 | 78 | 4 | 5 | 0 | 10 of 15 | 5.35 |

Raw data: [`docs/eval/`](docs/eval/), one CSV per run.

**What this shows.**
- After the fix, 78 to 79 of 100 sessions matched across the two runs, and no found session was wrong without a flag.
- On the 4 held-out programs, matches went from 7 to 12 of 25 in both runs. The two-days-side-by-side program went from 0 to 5 of 6.
- The fix did not solve every column layout. The three-room grid (11) still matched 0 of 8, and the dark card screenshot (12) 1 of 5.
- The light card screenshot (03) dropped from 1 of 6 to 0 of 6. Its lines are now read correctly, but the model cites line numbers that are not in the program (for example [12, 13, 14, 15] when the lines are numbered 0 to 9), so the Swift checks reject every session, on the first try and on the retry. This is not fixed yet.
- The held-out programs were looked at only after these runs, so later changes must be tested on new held-out programs.

Run it again on a device:

```bash
TEST_RUNNER_PEEK_EVAL=1 xcodebuild test -project Peek.xcodeproj -scheme Peek -destination 'id=<device id>' -only-testing:PeekTests/EvaluationDeviceTests -allowProvisioningUpdates
```

User test (not run yet):

| Participant | With the PDF (s) | With Peek (s) |
|---|---|---|
| | | |


## 8. Honest limitations

- Reading programs needs an iPhone that supports Apple Intelligence, with it turned on. Other iPhones can import `.peek` files and add sessions by hand.
- OCR on blurry, angled or low-contrast photos misses text. Peek shows what it read so you can compare, but it can't read what isn't legible.
- Programs are read in English only for now. Arabic programs are not read yet, because Apple's on-device model does not support Arabic. This feature is in progress.
- The Live Activity doesn't advance to the next session on its own: there is no push server, so it moves on when Peek is opened or a Shortcuts automation runs.
- No live updates from organisers. A changed program means a new `.peek` file or a new import.
- Sharing straight from the Photos app needs a Share Extension, which isn't built yet. Use the in-app Photos picker.

## 9. Build and run

Requirements: a Mac with Xcode 26 or later, an iPhone on iOS 26 or later, and a free Apple ID. Apple Intelligence on the iPhone is needed for reading programs; everything else works without it.

On your iPhone, turn on Developer Mode (Settings > Privacy & Security). After the first install, trust your Apple ID in Settings > General > VPN & Device Management. With a free Apple ID the app stops opening after 7 days; run it again from Xcode to renew it.

1. Open `Peek.xcodeproj`.
2. Set your team (your Apple ID) for the `Peek` and `PeekWidgetExtension` targets. Bundle IDs must be unique to you, so on a free team change the prefix first. To change bundle IDs, edit `PEEK_BUNDLE_PREFIX` in `scripts/gen_pbxproj.py` and run `python3 scripts/gen_pbxproj.py`.
3. Run the `Peek` scheme.

Tests:

```bash
scripts/test.sh
```

The real-model prompt-injection test runs on a device with Apple Intelligence:

```bash
TEST_RUNNER_PEEK_MODEL_TESTS=1 xcodebuild test -project Peek.xcodeproj -scheme Peek -destination 'id=<device id>' -only-testing:PeekTests/ModelInjectionTests -allowProvisioningUpdates
```

After adding UI strings, build once, then run `python3 scripts/sync_strings.py <DerivedData path>` to update the string catalogs. It lists any key that still needs Arabic.

### Launch video

The video is rendered in code: SwiftUI draws each frame and AVFoundation encodes it, and the soundtrack is synthesized in Swift (no samples). From the repo root:

```bash
swiftc -O -swift-version 5 scripts/launch_video/LaunchVideo.swift -o /tmp/peek-video && /tmp/peek-video docs/media/launch-shots /tmp/Peek-launch-video.mp4
```

```bash
swiftc -O -swift-version 5 scripts/launch_video/Soundtrack.swift -o /tmp/peek-sound && /tmp/peek-sound /tmp/Peek-launch-video.mp4 docs/media/Peek-launch-video-sound.mp4
```
