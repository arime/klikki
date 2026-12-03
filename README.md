<p align="center">
  <img src="site/icon.png" width="128" height="128" alt="Klikki icon">
</p>

<h1 align="center">Klikki</h1>

<p align="center">A precise metronome app for iPhone, with song library, setlists and backing tracks.</p>

Set a tempo and a time signature, choose which beats are accented, and press Start. Every beat is a click, a flash on screen and a tap you can feel, all on the same instant. Everything can be changed while it plays.

Save songs, put them in setlists and play a setlist on stage as large tiles. Give a song a backing track and it plays locked to the click.

## Features

- Tempo from 30 to 270 BPM, set with the knob, the − / + buttons, tap tempo or by typing it
- Eight time signatures: 2/4, 3/4, 4/4, 5/4, 6/8, 7/8, 9/8 and 12/8, and any combination of accented beats
- The time and the bars played, with a Reset
- A Sound button that silences the click while the light and the haptics carry on
- Seven click sounds, all synthesised in code
- Haptics on every beat, with a switch to turn them off
- Songs saved with their tempo, time signature and accents, in a library you can search and sort
- Setlists to step through songs in order, with Previous and Next beside Start
- Stage mode: a setlist as large tiles, one tap to start a song and another to stop it
- Backing tracks: an audio file per song, played locked to the click. Sync mode lines the click up with the track and sets the mix. One switch turns backing tracks off.
- Optional iCloud sync of songs and setlists between your devices
- Plays even when the phone is on silent
- The screen stays on while playing and in stage mode, or whenever the app is open if you like
- No account, no ads, no tracking

## Support and privacy

- Website, with screenshots: [arime.github.io/klikki](https://arime.github.io/klikki/)
- Help and contact: [arime.github.io/klikki/support.html](https://arime.github.io/klikki/support.html)
- Privacy policy: [arime.github.io/klikki/privacy.html](https://arime.github.io/klikki/privacy.html). The app collects no data.
- Bug reports: email [klikki-metronome@proton.me](mailto:klikki-metronome@proton.me) or [open an issue](https://github.com/arime/klikki/issues)

## For developers

The app is written in SwiftUI with Swift 6 and has no third-party dependencies. It needs Xcode 26 and runs on iOS 18 or later, on iPhone only.

```sh
scripts/build.sh         # build for the iPhone simulator
scripts/test.sh          # run the unit tests on the iPhone 17 simulator
scripts/screenshots.sh   # take the App Store screenshots
```

The scripts print a short summary. The full logs go to `build/build.log`, `build/test.log` and `build/screenshots.log`.

### Screenshots

`scripts/screenshots.sh` makes the App Store screenshots in `screenshots/`, at the 6.9" size that App Store Connect requires. It also puts half-size copies in `site/shots/` for the website's home page. Run it before a release when the screens have changed, and commit the result.

It launches a Debug build once per scene with sample songs, no sound and a clean status bar, on a simulator of its own called "Metronome screenshots". The scenes, and the sample songs, are in [ScreenshotScene.swift](Metronome/Screenshots/ScreenshotScene.swift); that code is left out of Release builds. The script takes only the scenes in its list, numbered in that order; the other scenes are for checking screens in the simulator, launched with `-screenshotScene <name>`. To add a screenshot, add a case there, open its screen when the app launches with that scene, and add the case's name to the list in the script.

### Where things are

| Folder                  | Contents                                                                        |
| ----------------------- | ------------------------------------------------------------------------------- |
| `Metronome/Engine`      | Audio scheduling, click synthesis, track playback, haptics and the iCloud store |
| `Metronome/Model`       | Tempo, time signatures, the beat clock, songs, setlists, tracks and sync        |
| `Metronome/Views`       | The SwiftUI screens and sheets                                                  |
| `Metronome/Screenshots` | The screenshot scenes, in Debug builds only                                     |
| `MetronomeTests`        | Unit tests                                                                      |
| `docs`                  | The specification                                                               |
| `scripts`               | The build, test and screenshot scripts                                          |
| `screenshots`           | The App Store screenshots                                                       |
| `site`                  | The home, support and privacy pages, published to GitHub Pages                  |

### How it works

[docs/specification.md](docs/specification.md) describes how the app behaves and is kept up to date. It is the place to start. A few points worth knowing:

- **Timing.** Clicks are scheduled ahead of time on the audio clock, never by a UI timer. The screen effects and haptics follow the same schedule, so sound, light and touch stay together.
- **Sounds.** The seven click sounds are synthesised when playback starts, at the output's own sample rate, and are tested to be loud enough to compete with music, with a fast attack and a short length.
- **Backing tracks.** The click's beats are fixed to the file: beat 1 falls at the track's offset and every later beat follows at the song's tempo, so after a rewind or a jump the click lands on the right beat of the right bar. The picked file is copied into the app's own storage on the device and is never synced.
- **Sync.** Songs and setlists sync through iCloud key-value storage. Each part of a song or setlist carries its own change time, so edits made on different devices are combined rather than overwritten. The same result comes out on every device, whatever order the changes arrive in.

## Contributing

Bug reports and ideas are welcome as [issues](https://github.com/arime/klikki/issues). Pull requests are accepted only from collaborators.

## License

Copyright © 2026 Ari Metsähalme. Licensed under the [GNU Affero General Public License v3.0](LICENSE).

The name Klikki and the app icon are not covered by the licence.
