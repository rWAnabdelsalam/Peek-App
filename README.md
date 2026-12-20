<p align="center"><img src="Peek_icon_1024.png" width="128" alt="Peek app icon: the yellow peek wordmark on blue"></p>

# Peek

Peek turns a confusing event program (a PDF, a poster photo or a screenshot) into a clear view of what you can still catch, when, and where. It reads the program on your iPhone with Apple's on-device model, checks every session against the printed text, and puts your next session on the Lock Screen.

**Demo:** https://rwanabdelsalam.github.io/Peek-App/ (the 20-second launch video, with sound: [docs/media/Peek-launch-video-sound.mp4](docs/media/Peek-launch-video-sound.mp4))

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
- English and Arabic, with a right-to-left layout. Apple's on-device model does not support Arabic yet, so Arabic programs are read and time-parsed, and sessions are added by hand.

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

Results (to be filled in from real runs):

| Sample | Sessions in program | Found | Matched (title, day, start, room) | Check this | Conflicts | Valid on first try | Seconds |
|---|---|---|---|---|---|---|---|
| | | | | | | | |

| Participant | With the PDF (s) | With Peek (s) |
|---|---|---|
| | | |

Device: · iOS version: · Date:

## 8. Honest limitations

- Reading programs needs an iPhone that supports Apple Intelligence, with it turned on. Other iPhones can import `.peek` files and add sessions by hand.
- OCR on blurry, angled or low-contrast photos misses text. Peek shows what it read so you can compare, but it can't read what isn't legible.
- The model reads English and other supported languages, not Arabic.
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
