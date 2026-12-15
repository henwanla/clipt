# Clipt for Mac · Quick start

[README](../README.md) · [简体中文](guide.zh-CN.md)

Clipt runs in the menu bar on macOS 14 or later. The same Universal 2 ZIP runs natively on Intel and Apple silicon. Choose System default, English, Simplified Chinese, Traditional Chinese or Japanese at the top of Welcome or Settings. Changes take effect immediately and persist. System permission prompts still use macOS language settings.

## Get the app

**[Download the Universal 2 ZIP](https://github.com/henwanla/clipt/releases/latest/download/Clipt-macOS-universal.zip)** · [Release notes and checksums](https://github.com/henwanla/clipt/releases/latest)

To verify the archive, save `SHA256SUMS` next to the ZIP and run `shasum -a 256 -c SHA256SUMS` in that directory. Quit any old copy, unzip and replace **拾贴.app** in Applications. Version 1.0 requires this manual upgrade once.

The app is ad hoc signed, not notarized by Apple. Only run builds you trust. If you prefer to verify the code yourself, build it locally. Move **拾贴.app** to Applications before granting permissions. Moving or rebuilding an ad hoc signed app can require renewed permission.

## First run

1. Open **拾贴.app**. New installations default to memory-only history and copy-only mode. Select **Keep encrypted history after quitting** for persistence. Upgrading from 1.5.0 shows the introduction once more; review your existing storage selection. Choose **Start recording**. The previous clipboard is not imported.
2. Copy a line of text, then a link. In a text editor, press `Ctrl + V`, type a word from the first line and press Return. With automatic paste off or unavailable, use `⌘ V` to paste your selection.
3. For direct paste, click the gear → **Auto-paste** → **Allow…**. Enable 拾贴 under System Settings → Privacy & Security → Accessibility. Reopen the panel or click **Refresh**. History and search work without Accessibility. No screen recording or global keyboard monitor is needed.

Click the menu bar icon to open history. Right-click it for **Pause recording**, **Resume recording**, **Settings**, **Check for Updates…** or **Quit Clipt**. There’s no Dock icon. Login launch is opt-in.

## Permissions

- **Clipboard:** In Ask mode Clipt pauses after one read to avoid repeated alerts. Use the banner to resume. For continuous recording, search for Paste in System Settings, set Clipt to Always Allow and reopen the panel. Existing history is available while paused.
- **Keychain:** Clipt explains the purpose of the key before prompting. A new build may require confirmation. Choose **Memory only this time** to leave saved entries untouched. To change the storage mode later, select **Review storage options at next launch** in Settings.
- **Accessibility and login:** Optional. Clipt explains each switch before enabling it. Searching, copying and screenshot OCR work without Accessibility.

## Shortcuts

`Ctrl + V` is the only default global shortcut. To change it, click the gear, then the current combination next to **Open history** and press a new combination such as `Ctrl + Shift + V`. Choose **Reset** to reset or **Disable** to disable. Detectable global conflicts are rejected; a failed change keeps the previous shortcut. A shortcut specific to another app, such as a terminal, can still conflict. Use a different combination or the menu bar in that case.

| In the panel | Action |
| --- | --- |
| Type | Search content, filenames or source app; separate terms with spaces |
| `↑` `↓` · `Tab` / `Shift Tab` | Move between items · cycle through categories |
| `Return` or click · `⌘ 1` – `⌘ 9` | Choose the selected item · choose one of the first nine results |
| `Shift + Return` | Read text in images, use plain text or convert files to paths |
| `⌥ Return` | Copy only, even when automatic paste is enabled |
| `⌘ P` · `⌘ Y` | Toggle favorite · open or close preview |
| `⌘ Delete` | Remove a record, not the original file |
| `⌘ ,` · `Esc` | Settings · cancel, back, clear search or close |

## Images, text and files

- Select a copied screenshot and press `Shift + Return` to run Apple Vision locally. Review the result before pressing Return to use it. OCR text is not added to history automatically. Change **Text language** to try English, Simplified or Traditional Chinese with English, or Japanese with English. Fast recognition may miss Chinese characters and is labeled.
- For a single image file copied in Finder, click **Extract text** and confirm the displayed path. Clipt reads that file (up to 16 MiB) only after confirmation; history still stores only the reference.
- On text, this shortcut writes a plain string, preserving spaces and newlines without styling. History does not store rich formatting, so normal Return also uses unformatted text.
- On files, it writes one local path per line. Normal Return still uses file references. If auto-paste is unavailable, paste the result with `⌘ V`.

## What’s stored

- Plain text, HTTP(S) links, PNG, JPEG or TIFF images and references to files. Rich text styling is stripped. File contents aren’t archived. Moving a file may invalidate a reference. The source label is estimated from the foreground app when the item is collected.
- Clipt checks for clipboard changes every 0.4 seconds. Very rapid copies can be missed. Selecting a record replaces the system clipboard. A pending automatic paste is cancelled if you switch apps, reopen the panel or change the clipboard.
- Defaults: 200 entries, no age limit. Set 1–2,000 entries and 0–3,650 days (0 means no expiry). Check the deletion count before applying changes. Favorites count toward limits but are never automatically removed. Payload limits: 16, 32 or 64 MiB (default 64), up to 16 MiB per entry. Duplicates move to the top. The oldest non-favorites are removed first. If favorites take all available space, new items are skipped. Clearing history preserves favorites by default and does not clear the system clipboard.
- Optional AES-GCM encrypted files reside in `~/Library/Application Support/ClipNest/History/`. The key stays in the Mac’s Keychain. If the archive cannot be unlocked, Clipt keeps new items in memory without overwriting existing files. The app has no cloud sync or telemetry.
- In **Excluded apps**, select **Add running app**. Matching uses the foreground app and does not erase existing history. **Filter sensitive text** is on by default and looks for common keys, labeled passwords and verification codes. Regardless of this setting, Clipt skips common confidential and temporary markers and some password managers. It **cannot recognize every secret**. Pause before copying passwords, tokens or other private data. Resuming skips anything copied while paused.

## Storage and cache

Settings shows history payload size, loaded encrypted files and cached thumbnails separately, not total process memory. The thumbnail cache is limited to 48 items and 2 MiB and clears when the panel closes. **Free cache** leaves history and favorites intact. Use **Clear history** only to delete entries.

## Updates and local builds

Check for updates manually from Settings or the menu bar. Automatic checks are off by default. When enabled, Sparkle checks GitHub about once a day without sending clipboard data. Clipt verifies the signatures of the feed and download and asks before installing an update.

For a local build, install Xcode or Command Line Tools with Swift 6 and the macOS 15 SDK or newer. Run `./test.sh --vision` for offline fixture tests, then `./build.sh`. The first build fetches and checksum-verifies Sparkle 2.11.0. Its license ships in the app. The build verifies both architectures in `dist/Clipt-macOS-universal.zip` without launching the app.
