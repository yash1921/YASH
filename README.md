# YASH

A calm, colourful iOS app for the things you want to do every day: **habits, tasks, roadmaps and saved links**, with a morning ritual to start the day.

Built with SwiftUI and SwiftData. iOS 17+.

| Habits | Tasks | Roadmaps | Roadmap detail |
|---|---|---|---|
| ![Habits](docs/screenshots/1-habits.png) | ![Tasks](docs/screenshots/2-tasks.png) | ![Roadmaps](docs/screenshots/4-roadmaps.png) | ![Roadmap](docs/screenshots/5-roadmap.png) |

| Week board | Morning ritual | Menu | Fireflies |
|---|---|---|---|
| ![Week](docs/screenshots/3-week.png) | ![Ritual](docs/screenshots/7-ritual.png) | ![Menu](docs/screenshots/6-menu.png) | ![Fireflies](docs/screenshots/8-fireflies.png) |

| Care | Scalp massage | Reward | Water |
|---|---|---|---|
| ![Care](docs/screenshots/10-care.png) | ![Scalp](docs/screenshots/11-scalp.png) | ![Reward](docs/screenshots/12-reward.png) | ![Water](docs/screenshots/13-water.png) |

Screenshots use sample data.

## Features

- **Good and bad habits** with streaks, a weekly heatmap, per-day plans and reminders.
- **Tasks** with Today, Tomorrow and a Week board; speak a task with the mic.
- **Roadmaps**: paste a whole roadmap (even straight from ChatGPT) and each numbered step keeps the links written under it. A pinned header and the active step centred on open.
- **Saved** links to watch or read later. Share a link from Instagram, YouTube or Safari straight into YASH.
- **Eye exercises** (about 5 minutes) with moving illustrations to follow, shown after the landing page in the morning and at night.
- **Habit summary and order**: "2 of 9 done today" on the Good and Bad tabs, and drag habits into your own sequence.
- **Evening check** at 9:30 pm: an alert naming any habit you forgot to tick (can be turned off).
- **Care**: a water tracker (tap to add glasses, with a daily goal), gua sha, scalp massage, and the eye exercises, each with a streak and a reward screen when you finish.
- **Home-screen widget**: streak, what to do right now, and a nudge when you haven't opened the app.
- **Morning ritual** after the splash: five editable steps, with a quick sun button anywhere.
- **Ambience**: snow, rain, heat or fireflies behind the app, or off.
- **Palettes**: tap the logo to cycle colour, long-press for the menu.
- **Reset everything with Undo** (a backup is written first).
- Private by design: data stays on the device. Weather uses location rounded to about 10 km.

## Project layout

```
YASH/            app sources
  App/           entry point
  Core/          models and logic (habits, roadmaps, weather, reset)
  Features/      screens and views
  Resources/     assets
YASHTests/       unit tests
Config/          Info.plist
docs/            screenshots and development log
site/            static showcase page (deployed on Vercel)
```

## Build and run

1. Open `YASH.xcodeproj` in Xcode 16 or newer.
2. Choose an iPhone simulator and press Run. To run on a device, set your own signing team and bundle id.
3. Tests: `xcodebuild -project YASH.xcodeproj -scheme YASH -destination "platform=iOS Simulator,name=<your simulator>" test`

## Notes

No API keys are stored in this repo. Any future AI feature would read its key from a backend environment variable only.

See [docs/DEVELOPMENT_LOG.md](docs/DEVELOPMENT_LOG.md) for how the app took shape.
