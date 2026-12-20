# Publishing Peek on the App Store

Exact steps, in order. Check each Apple page linked by name before you act: Apple changes these forms often.

## 1. What the Apple Developer Program gives you

Today Peek runs on your iPhone with a free personal team. That install stops opening after 7 days, and the free team can't upload to App Store Connect.

The Apple Developer Program (99 USD a year, or local equivalent) adds:

- App Store and TestFlight distribution.
- App Store Connect (app record, pricing, review, analytics).
- Provisioning profiles that last a year.
- Capabilities like App Groups on a paid team.

Enroll at developer.apple.com/programs with your Apple Account. Individual enrollment needs no company. Your legal name is shown as the seller.

## 2. Before you create the app

1. Pick the final bundle ID prefix (reverse domain, like `com.yourname`). Edit `PEEK_BUNDLE_PREFIX` in `scripts/gen_pbxproj.py`, then run `python3 scripts/gen_pbxproj.py`. This sets:
   - App: `<prefix>.peek`
   - Widget: `<prefix>.peek.widget`
   - App Group: `group.<prefix>.peek`
2. In Xcode, select the `Peek` and `PeekWidgetExtension` targets and set Team to your paid team.
3. Build once with Automatic Signing. Xcode registers the App IDs and the App Group.
4. Make the final icon (see "Icon" below).
5. Write a privacy policy page. App Store Connect needs a URL even when no data is collected. One short page is enough: "Peek collects no data. Programs are read on your iPhone and never leave it." A free GitHub Pages site works.
6. Make a support page or support email.

## 3. Create the app in App Store Connect

1. Open appstoreconnect.apple.com > Apps > + > New App.
2. Platform: iOS. Name: Peek (if taken, try "Peek: Event Schedule"). Primary language: English. Bundle ID: `<prefix>.peek`. SKU: any code, like `peek-001`. User access: Full.
3. App Information: category Productivity (secondary: Utilities). Content rights: no third-party content.
4. Age rating: answer the questionnaire. Peek has no user-generated content, web access or mature themes, so every answer is "None" or "No".
5. Pricing and Availability: Free, then pick countries.
6. Add Arabic as a localization if you want the Arabic store page (description and screenshots in Arabic).

## 4. App Privacy answers

App Privacy > Get Started:

- "Do you or your third-party partners collect data from this app?" **No, we do not collect data from this app.**
- The label then shows **Data Not Collected**.

Why this is true: Peek has no network code, no analytics, no accounts and no third-party SDKs. Programs, sessions and test timings stay on the device. The privacy manifests (`PrivacyInfo.xcprivacy`) declare no tracking and no collected data. Re-check this answer if you ever add a server, crash reporter or analytics.

Export compliance: `ITSAppUsesNonExemptEncryption` is `NO` in `Config/Peek-Info.plist`, because Peek uses no encryption beyond iOS's own. App Store Connect won't ask on each build.

## 5. Screenshots

Required: iPhone screenshots for the **6.9-inch display**, portrait **1320 × 2868 px** (1290 × 2796 is also accepted). App Store Connect scales them down for smaller iPhones. Up to 10, at least 1. Confirm the sizes on Apple's "Screenshot specifications" page.

Make them on the simulator (iPhone 17 Pro Max or the largest current model): File > Save Screen. Suggested set:

1. Home with "Now" and "Next" (sample program loaded).
2. Review screen with a "Check this" session and a conflict.
3. Lock Screen with the Live Activity.
4. Home Screen widget.
5. Ask Peek answering "what's on in Hall B after 2?".
6. Sharing a program as a QR code.

Use the bundled sample program or a synthetic one. Don't show a real event's program unless you have permission.

Optional: an App Preview video (15–30 s) per size.

## 6. Description and keywords (draft)

**Subtitle** (30 characters max): `Your event program, made clear`

**Promotional text** (170 max): `Turn a PDF or poster of an event program into a clear "what's next" view. Read on your iPhone, nothing leaves it.`

**Description:**

> Peek turns a confusing event program into a clear view of what you can still catch, when, and where.
>
> Import a PDF, a poster photo or a screenshot. Peek reads it on your iPhone with Apple Intelligence, then checks every session against the printed text. If a time or room is unclear, or the program lists two rooms for one session, Peek shows you the original line and asks instead of guessing.
>
> • Now and Next: see what's on and what's coming, in the event's time zone.
> • My Plan: star sessions and spot overlaps.
> • Reminders before your starred sessions.
> • A Home Screen widget and a Live Activity on the Lock Screen.
> • Ask Peek: "What's on in Hall B after 2?" Answers come from your schedule.
> • Organisers can share a checked program as a file or QR code, so attendees skip the reading step.
> • Works offline. No account. Peek collects no data.
>
> Reading programs needs an iPhone that supports Apple Intelligence, with it turned on. Shared Peek files and sessions you add yourself work on any iPhone with iOS 26.

Every claim above is something the app does today. Don't add claims about accuracy or speed until your evaluation numbers back them.

**Keywords** (100 characters, comma-separated, no spaces needed):
`schedule,conference,workshop,agenda,program,timetable,event,festival,sessions,planner,lock screen`

## 7. Upload a build and TestFlight

1. In Xcode, select "Any iOS Device (arm64)" as the destination.
2. Set Version (like 1.0) and Build (1, then 2, 3… for each upload) on the `Peek` target. The widget must use the same version and build number.
3. Product > Archive. When the Organizer opens: Distribute App > App Store Connect > Upload.
4. Wait for processing (an email arrives, usually under an hour).
5. TestFlight tab:
   - **Internal testing:** add yourself and up to 100 App Store Connect users. No review needed.
   - **External testing** (friends, user-test participants): create a group, add testers by email or a public link. The first build needs a short Beta App Review. Fill in "What to Test" and a contact email.
6. Install TestFlight on the iPhone and accept the invite.

## 8. Checklist before you submit for review

- [ ] Final bundle IDs and paid team set; App Group works (widget shows the next session).
- [ ] Final icon in place, checked in light, dark and tinted Home Screens.
- [ ] Version and build numbers set; the widget matches the app.
- [ ] Release build tested on a real iPhone: import, review, star, reminder, widget, Live Activity, Ask Peek, `.peek` share and import, Delete All Data.
- [ ] Tested with Apple Intelligence turned off: Peek explains why, and `.peek` import still works.
- [ ] Tested in Arabic (Settings > Apps > Peek > Language) and with the largest text size and VoiceOver.
- [ ] No debug-only screens in the Release build (the Developer section is `#if DEBUG`).
- [ ] Privacy policy URL and support URL live.
- [ ] Privacy label: Data Not Collected.
- [ ] Screenshots at 6.9-inch size, description, keywords, subtitle, category, age rating.
- [ ] **App Review Information:** add a note for the reviewer: "Use the built-in sample program (Import > Try the Sample Program) to test without your own files. Reading programs needs Apple Intelligence; on a device without it, import the attached .peek file." Attach a `.peek` file exported from the sample. Reviewers may use devices without Apple Intelligence.
- [ ] Submit for Review. Typical review takes a day or two. If it's rejected, reply in Resolution Center.

## Icon

The asset catalog has the base 1024 × 1024 icon now, plus empty Dark and Tinted slots.

Apple's current tool is **Icon Composer** (Xcode > Open Developer Tool > Icon Composer). It builds one layered `.icon` file that the system renders as a Liquid Glass icon in every appearance: Default (light), Dark, Clear and Tinted. When you add the `.icon` file to the project, it replaces the `AppIcon` asset catalog, and Xcode generates icons for older iOS versions from it.

What to make in Figma:

- **Canvas** 1024 × 1024 px, using Apple's app icon template for the grid. No rounded-corner mask: the system applies it.
- **Separate layers, back to front, named with numbers**, for example:
  1. `1-background`: leave out, or keep as a flat shape only. Set the blue background as the fill in Icon Composer instead of baking it into a layer.
  2. `2-light`: the yellow light spill on the floor.
  3. `3-door`: the white open door.
- **Export each layer as SVG** (PNG only if a layer uses effects SVG can't hold). Outline any text.
- Leave out blurs, shadows, gradients and transparency. Add depth, specular and translucency in Icon Composer, where you can preview them.
- In Icon Composer, check each appearance. For **Dark**, try a deep navy background with the door slightly off-white. For **Tinted**, the system turns the icon monochrome: make sure the door and the light still read as separate shapes.

If you'd rather keep the asset catalog: export three 1024 × 1024 PNGs (Default, Dark with a transparent or dark background, Tinted as a grayscale image) and drop them in the `AppIcon` slots.

Tell me when the `.icon` file or PNGs are ready and I'll wire them in.
