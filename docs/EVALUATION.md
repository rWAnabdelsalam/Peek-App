# Evaluation samples

Every file in `Peek/Resources/EvalSamples/` is copied into the app bundle (flat), so names must be unique and start with `eval-`.

- A program: `eval-<name>.txt`, `.pdf`, `.png` or `.jpg`.
- Optional ground truth: `eval-<name>.truth.json`:

```json
{
  "firstDay": "2026-03-10", "dayCount": 2, "timeZone": "Europe/London",
  "sessions": [ { "title": "Opening keynote", "day": 1, "start": "09:30", "room": "Main Hall" } ]
}
```

A found session matches when the title matches (normalized; either contains the other), the day and start time are equal,
and the room is equal (or among the printed options) when the truth gives one.

Run the harness on an iPhone with Apple Intelligence: Settings > Developer > Evaluation (debug builds). Export the CSV from there.
`eval-synthetic-design-week` is a synthetic example written for the format; add real public programs alongside it.
