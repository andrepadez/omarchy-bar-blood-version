# omarchy-bar-blood-version

An [Omarchy](https://omarchy.org) bar widget that shows the latest release of the
[Blood](https://github.com/anomalyco/blood) language, tells you when a new one
ships, and blinks when the Blood installed on your machine is not that release.

```
 v0.0.28
```

## What it does

- Shows a blood-drop icon and the newest release tag, in blood red.
- Every 30 minutes (and when the bar loads) it reads Blood's public release feed,
  `https://github.com/anomalyco/blood/releases.atom`, and takes only the newest entry.
- When the tag changes it sends a desktop notification. The first run only records
  the current tag, so installing the widget never notifies.
- On every check it also runs `blood version` locally. When the installed version
  differs from the latest release, the widget **blinks**: it fades out and back in
  every 0.8 seconds.
- While it is blinking, it re-reads just the installed version every 30 seconds, so
  the blinking stops soon after you update. That is a local command, with no network.

## Mouse

| Action | When versions match | When they differ |
|---|---|---|
| Left click | nothing | runs `blood update` in a floating terminal |
| Middle click | opens the release page | opens the release page |
| Right click | checks now | checks now |

On a MacBook trackpad, a middle click is a three-finger click.

`blood update` is Blood's own compiler upgrade command. It installs the new
toolchain under `~/.blood/toolchains/` and makes it the default. It is not
`blood rewrite --to`, which migrates a project's source code and needs a project
folder; this widget never runs that. Blood's release server can roll a version out
gradually, so the widget may blink for a while before `blood update` finds
something to install.

## Install

```sh
omarchy plugin add https://github.com/andrepadez/omarchy-bar-blood-version.git --enable
```

Or put the folder in `~/.config/omarchy/plugins/` yourself, then:

```sh
omarchy bar put pastilhas.blood-release --section left
```

Requires `curl`, `flock` and `timeout` (all standard on Omarchy). Blood itself is
optional: without it the widget still shows the latest release, it just never blinks.

## Files

| File | Purpose |
|---|---|
| `manifest.json` | plugin id and bar-widget registration |
| `BarWidget.qml` | the widget: label, blink, click actions, tooltip |
| `check-release.sh` | reads the feed and `blood version`; `--local` prints only the installed version |
| `i18n/en.json` | tooltip and notification strings |

## Notes

- Everything read from the feed is validated before use: the tag must be plain
  characters, and the link must point under `github.com/anomalyco/blood/releases/`.
  Nothing from the feed is run as a command.
- The last seen tag is kept in `~/.local/state/omarchy/blood-release.last`. A lock
  makes sure that with several bars, only one sends the notification.
- `blood` usually lives in `~/.blood/bin`, which the shell's `PATH` does not
  include, so the script looks there itself. Set `BLOOD_BIN` to override.
- To change the colour or the intervals, edit `bloodRed`, `checkIntervalMs` and the
  blink timer's `interval` at the top of `BarWidget.qml`. The bar re-measures
  widgets only on a shell restart, so run `omarchy restart shell` afterwards.

## License

MIT. See `LICENSE`.
