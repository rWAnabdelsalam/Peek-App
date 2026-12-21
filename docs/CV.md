# Peek: CV and portfolio text

Copy what fits. Every claim below is true of the code in this repository. There are no made-up numbers: the evaluation tables in the README stay blank until real runs fill them.

Links:
- Code: https://github.com/rWAnabdelsalam/Peek-App
- Demo page (video and features): https://rwanabdelsalam.github.io/Peek-App/

---

## One line (for the CV project list)

**Peek, an iOS app (SwiftUI, Apple Intelligence).** It turns any event program (a PDF, a poster photo or a screenshot) into a live "what's next and where" view. The program is read on the device by Apple's Foundation Models, and Swift code checks every result before it is saved. *Designed and built solo; Swift 6, no third-party code.*

## Three bullets (for a CV entry)

- Designed and built a native iPhone app that reads event programs with Apple's on-device Foundation Models (guided generation into typed `@Generable` structs). Vision reads the text, PDFKit opens the files and VisionKit runs the scanner. Nothing leaves the phone, and there is no account and no network use.
- Kept AI output trustworthy with a "the model reads, Swift decides" pipeline. Code checks the times, catches room and time conflicts, flags unclear fields as "Check this" for the user, guards against prompt injection in imported text, and limits Ask Peek's answers to tool calls over the saved schedule.
- Shipped the full iOS surface: a SwiftData store with file protection, a Home Screen widget, a Live Activity, reminder notifications, App Intents and Siri shortcuts, and Arabic (right-to-left) and English. The app is accessible (Dynamic Type, VoiceOver, Reduce Motion) and has 70 unit tests and 2 UI tests. I also designed the brand and made the launch video.

## Measured results (CV-ready)

From runs on an iPhone 17, iOS 27.2.1, 21 December 2026, on 15 synthetic programs with hand-written ground truth (raw data in `docs/eval/`):

- Evaluated on-device AI schedule extraction on a real iPhone: after a layout fix, 78 to 79 of 100 sessions matched exactly on title, day, time and room across two runs, with 0 wrong sessions shown without a "Check this" or conflict flag.
- Rebuilt how OCR and PDF text is grouped into lines for grids and multi-column pages, and tested it on held-out programs made before the fix: matches rose from 7 to 12 of 25.

## What the app does

1. **Import:** photos, a camera scan, a PDF, or a sample program. Several pages are read together.
2. **Check:** one review screen. Clashing rooms or times are fixed with a tap on a chip. Anything the model was unsure of is marked "Check this", and the user can see the original line from the program.
3. **Go:** Home shows your next session as a ticket with a live countdown, the room and the day. Then it shows what's on now, what's still to come, and your plan.
4. **Remind:** a notification a few minutes before each starred session, with the room. The Live Activity puts it on the Lock Screen, and the widget puts it on the Home Screen.
5. **Ask Peek:** questions like "what's on after lunch?". Answers come only from your saved program through tool calls, never from the model's own guesses.

## What makes it stand out (talking points for interviews)

- **On-device AI with guardrails.** The model never writes straight to the database. Typed output goes through validators, a confidence policy and conflict detection, and the user has the final say. This is the main design idea: AI that is helpful and also accountable.
- **Privacy as a feature.** No sign-up, no analytics and no network requests. The App Store privacy label is "Data Not Collected". The data is stored with iOS file protection.
- **Grounded answers.** Ask Peek uses Foundation Models tool calling over the user's own data. A debug screen logs every tool call, so you can check the answers.
- **Built to be measured.** It has an evaluation harness: a synthetic program with ground truth, field-level matching and CSV export, plus a user-test timer. Results go in the README only once they have been measured.
- **Designed, not themed.** I made the brand myself: the wordmark, the app icon and the soft periwinkle palette. The interface uses Liquid Glass (iOS 26) with a mesh-gradient background, a ticket layout and one consistent spring animation, all of which turn off with Reduce Motion.
- **Real Arabic, not machine-flipped.** Proper right-to-left layout, rewritten Arabic copy and Western digits so times match the printed program. I chose those on purpose and wrote them down.
- **Modern Swift.** Swift 6 strict concurrency, actor isolation, no force unwraps in app code and no dependencies.

## Skills it shows

SwiftUI · Swift 6 concurrency · Foundation Models (guided generation, tool calling) · Vision OCR · PDFKit · VisionKit · SwiftData · WidgetKit · ActivityKit (Live Activities) · App Intents · UserNotifications · Localization and RTL · Accessibility · Swift Testing and XCUITest · Product and brand design · Motion design (the launch video is rendered in code with SwiftUI and AVFoundation, with an original electronic soundtrack synthesized in code)

## Honest limits (good to say if asked)

- Peek reads programs in English only for now. Reading Arabic programs is in progress: Arabic text is recognized correctly, but Apple's on-device model doesn't support Arabic yet. The app's own interface is fully in Arabic.
- There is no Share Extension yet, so a file can't be sent to Peek from another app.
- The Live Activity updates when the app refreshes it, not on its own.
- It isn't on the App Store yet, because publishing needs a paid Apple Developer membership.
