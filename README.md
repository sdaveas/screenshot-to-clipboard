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
| Script | `~/.local/bin/screenshot-to-clipboard` → **symlink into this repo** |
| LaunchAgent | `~/Library/LaunchAgents/com.stelios.screenshot-clipboard.plist` |
| Thumbnail | `com.apple.screencapture show-thumbnail` = false |

`./install.sh uninstall` reverts all four. Your screenshots stay in `~/Screenshots`.

The repo is the source of truth: the live script is a symlink to `bin/screenshot-to-clipboard`,
so editing the repo edits what launchd runs. Only the LaunchAgent is generated (launchd
cannot expand `$HOME` inside `ProgramArguments`), and it is rewritten on every install.

## Why the folder move

Screenshots are captured to `~/Desktop` by default, and macOS TCC blocks background jobs from reading `~/Desktop`, `~/Documents`, and `~/Downloads`. A launchd job there fails silently — it runs, finds nothing, exits 0. Granting `/bin/sh` Full Disk Access is flaky (TCC against SIP-protected binaries), so the destination is moved to `~/Screenshots`, which needs no permission at all.

If captures still land on the Desktop, the Screenshot app (`⌘⇧5`) is overriding the setting: **Options → Save to → Other Location → `~/Screenshots`**.

## How it works

A resident `launchd` job (`KeepAlive`) runs `screenshot-to-clipboard --watch`, which polls the
folder's mtime every 0.3s. When a new image appears it waits for the file size to settle, then
puts **both** the PNG bytes and the file path on the pasteboard — GUI apps take the image,
terminals paste the path. `sips` converts first for jpg/heic captures.

Two delays, both gone:

- `WatchPaths` made launchd fork the job ~6s late. A resident watcher copies in ~0.3s.
- The floating thumbnail holds the capture in a temp dir ~6s before saving it to disk. With
  `show-thumbnail = false` the file lands instantly, so `⌘V` right after the shot gets it.

The `«class PNGf»`/`public.png` pasteboard flavor is what makes apps see an image instead of a
file reference. A 90s staleness guard means unrelated folder changes don't re-copy an old capture.

Side effect: macOS shows a one-time `"sh" can run in the background` notification. Silence it in
**System Settings → General → Login Items & Extensions → Allow in Background**.

## Native alternatives

If you don't need the file saved too, these need zero setup:

- `⌃⌘⇧3` / `⌃⌘⇧4` — capture straight to the clipboard
- `⌘⇧5` toolbar → **Options → Save to → Clipboard**

## License

MIT
