# screenshot-to-clipboard

Every screenshot on macOS lands on the clipboard automatically, and still gets saved to `~/Screenshots`.

Take `⌘⇧3` or `⌘⇧4`, hit `⌘V` in Slack/Figma/Terminal. No `⌃` key gymnastics, no "copy to clipboard" option to remember.

## Install

```sh
gh repo clone sdaveas/screenshot-to-clipboard
cd screenshot-to-clipboard
./install.sh check
```

`check` installs everything and proves the round-trip: it drops a test capture in the folder, waits for launchd, and asserts the clipboard holds a PNG. Expect `PASS: clipboard holds a PNG`.

Then take a real screenshot and paste.

Requires macOS 13+. Nothing to install — `osascript`, `sips`, `find`, `stat` are stock.

## What it changes

| Thing | Value |
|---|---|
| Screenshot destination | `~/Screenshots` (was `~/Desktop`) |
| Script | `~/.local/bin/screenshot-to-clipboard` |
| LaunchAgent | `~/Library/LaunchAgents/com.stelios.screenshot-clipboard.plist` |

`./install.sh uninstall` reverts all three. Your screenshots stay in `~/Screenshots`.

## Why the folder move

Screenshots are captured to `~/Desktop` by default, and macOS TCC blocks background jobs from reading `~/Desktop`, `~/Documents`, and `~/Downloads`. A launchd job there fails silently — it runs, finds nothing, exits 0. Granting `/bin/sh` Full Disk Access is flaky (TCC against SIP-protected binaries), so the destination is moved to `~/Screenshots`, which needs no permission at all.

If captures still land on the Desktop, the Screenshot app (`⌘⇧5`) is overriding the setting: **Options → Save to → Other Location → `~/Screenshots`**.

## How it works

`launchd` `WatchPaths` on `~/Screenshots` (FSEvents — no daemon, no polling loop) forks the script when the folder changes. The script picks the newest image, ignores files older than 60s so unrelated folder changes don't re-copy, and does:

```sh
osascript -e "set the clipboard to (read (POSIX file \"$newest\") as «class PNGf»)"
```

`«class PNGf»` is the pasteboard flavor, which is what makes apps see an image instead of a file reference. `sips` converts first for jpg/heic captures.

Side effect: macOS shows a one-time `"sh" can run in the background` notification. Silence it in **System Settings → General → Login Items & Extensions → Allow in Background**.

## Native alternatives

If you don't need the file saved too, these need zero setup:

- `⌃⌘⇧3` / `⌃⌘⇧4` — capture straight to the clipboard
- `⌘⇧5` toolbar → **Options → Save to → Clipboard**

## License

MIT
