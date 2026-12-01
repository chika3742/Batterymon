# Working on Batterymon

## The author decides

- Design, UI and implementation choices belong to the author. Present the options with a recommendation instead of picking one. Skip the question only when a single answer is sensible, and mention what you chose.
- Show UI options and UI changes as rendered images; the author reviews by image, not by reading view code.
- The basic and detailed design documents, kept outside this repository, are the source of truth. When the code changes what they describe, update them too. Never rewrite a decision in them to match the code; ask instead.

## Layout

```
Batterymon/            the app
  Collectors/          reading the battery: the Mac through IOKit, iPhones and iPads through MobileDeviceConnector
  Parsing/             IORegistry entries into a reading, shared by both collectors
  Refresh/             when each device is fetched
  Devices/             the device list and what the screens show
  History/             the daily history and its temperature summary
  Models/              SwiftData models and settings keys
  UI/                  MenuBar/, MainWindow/, Settings/ and shared views
MobileDeviceConnector/ a framework holding every libimobiledevice call, with the C libraries linked into it
BatterymonTests/       Swift Testing tests
Charts/                the chart page: TypeScript and Chart.js, bundled by the build
Fastlane/              fastlane, which the release workflow uses to install the signing certificate through match
LaunchAgents/          the login agent's launchd property list, copied into the app by the build
Modules/               the C module map for libimobiledevice
Scripts/               build scripts and the pinned C library versions
```

## Communication

- Talk to the author in Japanese. Code, comments, commit messages and documents are in English; the app's UI text is Japanese.

## Scope

- Batterymon is built for the author's own use, with the source public. Keep the UI minimal: no onboarding, hints or explanations for unfamiliar users.
- Add no dependency, setting or feature that was not asked for.

## Privacy

- Never put real device identifiers (UDIDs, serial numbers, the Mac's hardware UUID), real device or computer names, or personal paths into committed files, logs, test data, screenshots or anything published. Use dummy values.
- Logs name the failing call and its code, never which device it was.

## Devices

- The app must never make a device ask whether to trust this Mac: nothing may start pairing.
- A deleted device is never queried for battery data until the author re-adds it.
- Calls into the C libraries block, so they never run on the main actor or on Swift Concurrency's shared threads.
- Keys outside the public IOKit API move between OS releases. When one does, branch on the OS version rather than guessing at both layouts.

## While Xcode hosts tests or previews

- Xcode runs the whole app to host tests and previews. Anything with side effects (fetching, the real store, the menu bar item, the network) must stay off in that case.

## Verifying and committing

- Run the tests after every change. Put new logic where a test can reach it without the UI, and give it a test.
- Temporary logging, probes and render helpers are removed before committing; nothing marked as temporary is committed.
- Check UI changes in both light and dark appearance.

## Build and dependencies

- Third-party code is pinned and built from source by the build; the LGPL libraries stay unmodified.
- The C libraries are linked into MobileDeviceConnector only, never into the app target: in the app's own code they keep Xcode previews from launching.
- When a bundled dependency is added or removed, update the license copying, the About panel credits and the README's license table with it.
- Build scripts run under User Script Sandboxing: every file a script reads must be a declared input of its phase.
- Charts: Swift computes and formats every value and text; the web page only draws.
