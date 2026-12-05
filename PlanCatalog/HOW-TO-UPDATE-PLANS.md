# How to update reading plans (no App Store update needed)

The app's reading plans come from one file, `catalog.json`. Every time someone opens the app, it quietly checks the online copy of that file. When the file has changed, the app downloads it and checks every plan in it. From the next time the app is opened, people see the new plans.

If anything goes wrong, nothing breaks. If the person is offline, the website is down, or the file has a mistake, the app keeps the last good copy. If it has never downloaded one, it uses the plans built into the app.

## The files in this folder

| File | What it is |
| --- | --- |
| `catalog.json` | The master copy, the plans as they are today. Edit this and upload it. |
| `demo/catalog.json` | A practice copy. It adds an Advent plan and renames one plan, for trying things out in the simulator. |
| `../Tools/check-plans.sh` | Checks a file for mistakes before you upload it. |

## Where the file lives online

The live file is in its own GitHub repository, **github.com/araspberry/aperio-plans**, and the app downloads it from **https://plans.aperiobible.com/catalog.json**.

To change plans, edit `catalog.json` in that repository on github.com and commit. GitHub checks every edit first and publishes only a file that passes. A mistake shows as a red ❌ under Actions and is never published. The repository's README walks through it.

The copy in this folder is the starting point that ships with the app. Keep it roughly in step with the live file, but the live file is what phones use.

To use a different address, change `RemotePlanCatalog.defaultURL` in `Aperio/AperioApp.swift`. That one change needs an app update, but every plan change after it doesn't.

## Making a change

1. **Edit** `PlanCatalog/catalog.json`. Any text editor works. Change the `"version"` at the top every time, for example from `"2026.12.04"` to `"2026.12.20"`.
2. **Check it** in Terminal, from the project folder:
   ```
   Tools/check-plans.sh PlanCatalog/catalog.json --photos
   ```
   It answers either **Ready to upload.** or a plain list of what to fix, for example:
   `Plan “advent”: day 1: “Isiah” isn’t a book name the app knows. Did you mean “Isaiah”?`
3. **Publish**: commit it to the aperio-plans repository. GitHub checks it again and puts it live.

## What a plan looks like

```json
{
  "id": "advent",
  "title": "Waiting for the light",
  "subtitle": "Ten days of Advent: the promise, the waiting, the birth.",
  "about": "A longer description shown on the plan's page.",
  "needs": ["Hope", "Prayer"],
  "minutes": 7,
  "cover": "https://images.unsplash.com/photo-…&w=1200",
  "photoCredit": "Max Beck",
  "featured": true,
  "season": { "from": "2026-11-29", "to": "2026-12-24" },
  "days": [
    {
      "title": "Comfort, My people",
      "readings": ["Isaiah 40:1-11"],
      "intro": "A few words to set the scene.",
      "prompt": "One question to carry through the day."
    }
  ]
}
```

- **id**: a short name made of lowercase letters, numbers and dashes. **Never change the id of a plan people have started.** Their progress is saved under it.
- **readings**: written the way you'd say them: `"Psalm 23"`, `"John 3:16"`, `"Philippians 4:4-9"`. Book names are spelled as they are in the app, for example "Psalm" not "Psalms", and "Song of Solomon".
- **needs**: the filters on the plans page. The ones the app knows are Anxiety, Rest, Grief, Hope, New to faith, Prayer, Wisdom, Courage, Gospels and Whole Bible. Any other word still works, but no filter shows that plan.
- **cover**: either a photo built into the app (`"images/plans/peace.jpg"`) or an `https://` link. Linked photos are downloaded once and kept on the phone. For Unsplash photos, add `&w=1200` to the link so the download stays small, and fill in `photoCredit` with the photographer's name.
- **featured** *(optional)*: `true` puts the plan in the suggestions on the Today page.
- **season** *(optional)*: the plan is only listed between these two dates. Good for Advent or Lent.
- **retired** *(optional)*: `true` hides the plan from the list. People who already started it can still finish it.

## Common jobs

- **Add a plan**: copy an existing one, give it a new `id`, and change the text and readings.
- **Change the order**: plans show in the order they appear in the file.
- **Fix a typo**: just edit the text. Progress isn't affected.
- **Take a plan down**: add `"retired": true` rather than deleting it.

## Trying a file before it goes live (on this Mac)

The UI test `testRemotePlanCatalog` loads `demo/catalog.json` into the simulator. You can also start the app with the address of any file:

```
SIMCTL_CHILD_APERIO_PLANS_URL=file:///full/path/to/catalog.json xcrun simctl launch booted com.aperio.bible
```

Open the app once so it picks up the file, then close and reopen it to see the result.

To put the simulator back on the normal plans, launch it once with `APERIO_PLANS_URL=off`. Deleting and reinstalling the app also works.

## Rebuilding the master copy from the app's built-in plans

```
EXPORT_PLAN_CATALOG=$PWD/PlanCatalog/catalog.json swift test --filter testExportBuiltInPlans
python3 Tools/tidy-plans.py PlanCatalog/catalog.json
```
