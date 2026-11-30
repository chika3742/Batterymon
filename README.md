# Batterymon

<p>
  <img width="275" height="483" alt="screenshot of the popover" src="https://github.com/user-attachments/assets/6acdf5ce-a73c-42d3-bbec-8c9f4dc98e40" />
  <img width="600" alt="image" src="https://github.com/user-attachments/assets/ead4c09b-faa5-4e54-a733-f7061b1b8ca7" />
</p>


Batterymon is a menu bar app for macOS. It shows battery details of the Mac it runs on and of the iPhones and iPads paired with over USB or Wi-Fi, and keeps a daily history that it draws as charts.

## Features

- The Mac's system power in the menu bar.
- A popover with each device's battery level, maximum capacity, cycle count and temperature.
- History chart of cycle count, max capacity and temperature.

## Requirements

- macOS 27.0 or later on Apple silicon.
- Currently only Japanese is supported.
- For an iPhone or iPad:
  - It has trusted this Mac once over USB.
  - For Wi-Fi, "Show this iPhone when on Wi-Fi" is on in Finder, and the device is on the same network as the Mac.

## Building

- Xcode 27.0 or later (because using the new `.xcproj` project format).
- Node.js, found in `PATH` or as nvm's default version. The chart code is TypeScript, type-checked and bundled during the build.

## License

Batterymon is released under the MIT License (see `LICENSE`).

The app includes the software below. Their full license texts are copied into the app at build time, in `Batterymon.app/Contents/Resources/Licenses`, and the app's About panel lists them.

| Software | License |
| --- | --- |
| libimobiledevice, libimobiledevice-glue, libplist, libusbmuxd | LGPL-2.1-or-later |
| OpenSSL | Apache-2.0 |
| Chart.js, @kurkle/color, chartjs-adapter-date-fns, date-fns | MIT |

Their versions are pinned in `Scripts/deps.tsv` and `Charts/package.json`. These LGPL libraries are unmodified and linked statically. The exact source tarballs used for a release are attached to its GitHub Release.
