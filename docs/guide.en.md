# Clipt for Mac · Quick start

[README](../README.md) · [简体中文](guide.zh-CN.md)

Clipt runs in the menu bar on macOS 14 or later. The macOS app is named **拾贴**. Its interface is currently in Simplified Chinese. The labels below match the buttons you’ll see.

## Get the app

- **Build locally:** install Xcode or Command Line Tools with Swift 6 and the macOS 15 SDK or newer. From the repository root run `./test.sh` and `./build.sh`. The app is in `dist/拾贴.app`. The build script targets the architecture of the build machine.
- **Download a CI build:** sign in to GitHub, open [macOS builds](https://github.com/henwanla/clipt/actions/workflows/macos.yml), and choose a successful `main` run. Download the `Clipt-macOS-…` artifact for your architecture. Extract the artifact and then the app ZIP inside it. The artifact includes a SHA-256 checksum. Run `shasum -a 256 -c SHA256SUMS` next to the ZIP to check it. Builds are retained for 14 days.

The app is ad hoc signed, not notarized by Apple. Only run builds you trust. If you prefer to verify the code yourself, build it locally. Move **拾贴.app** to Applications before granting permissions. Moving or rebuilding an ad hoc signed app can require renewed permission.

## First run

1. Open **拾贴.app**. Leave **退出后保留历史** checked for encrypted persistence, or uncheck it for memory-only history. Choose **开始记录** (Start recording). The previous clipboard is not imported.
2. Copy a line of text, then a link. In a text editor, press `Ctrl + V`, type a word from the first line and press Return. With automatic paste off or unavailable, use `⌘ V` to paste your selection.
3. For direct paste, click the gear → **自动粘贴** (Auto-paste) → **去授权** (Grant access). Enable 拾贴 under System Settings → Privacy & Security → Accessibility. Reopen the panel or click **刷新** (Refresh). History and search work without Accessibility. No screen recording or global keyboard monitor is needed.

Click the menu bar icon to open history. Right-click it for **暂停记录** (Pause), **继续记录** (Resume), **设置** (Settings) or **退出拾贴** (Quit). There’s no Dock icon. Login launch is opt-in.

## Shortcuts

`Ctrl + V` is the only default global shortcut. To change it, click the gear, then the current combination next to **打开历史** and press a new combination such as `Ctrl + Shift + V`. Choose **恢复默认** to reset or **关闭热键** to disable. Detectable global conflicts are rejected; a failed change keeps the previous shortcut. A shortcut specific to another app, such as a terminal, can still conflict. Use a different combination or the menu bar in that case.

| In the panel | Action |
| --- | --- |
| Type | Search content, filenames or source app; separate terms with spaces |
| `↑` `↓` · `Tab` / `Shift Tab` | Move between items · cycle through categories |
| `Return` or click · `⌘ 1` – `⌘ 9` | Choose the selected item · choose one of the first nine results |
| `⌥ Return` | Copy only, even when automatic paste is enabled |
| `⌘ P` · `⌘ Y` | Toggle favorite · open or close preview |
| `⌘ Delete` | Remove a record, not the original file |
| `⌘ ,` · `Esc` | Settings · cancel, back, clear search or close |

## What’s stored

- Plain text, HTTP(S) links, PNG/TIFF images and references to files. Rich text styling is stripped. File contents aren’t archived. Moving a file may invalidate a reference. The source label is estimated from the foreground app when the item is collected.
- Clipt checks for clipboard changes every 0.4 seconds. Very rapid copies can be missed. Selecting a record replaces the system clipboard. A pending automatic paste is cancelled if you switch apps, reopen the panel or change the clipboard.
- Up to 200 entries, 64 MiB total payload, 16 MiB per entry. Duplicates move to the top. The oldest non-favorites are removed first. If favorites take all available space, new items are skipped. Clearing history preserves favorites by default and does not clear the system clipboard.
- Optional AES-GCM encrypted files reside in `~/Library/Application Support/ClipNest/History/`. The key stays in the Mac’s Keychain. If the archive cannot be unlocked, Clipt keeps new items in memory without overwriting existing files. The app has no cloud sync or telemetry.
- Clipt skips common confidential and temporary markers and some password managers. It **cannot recognize every secret**. Pause before copying passwords, tokens or other private data. Resuming skips anything copied while paused.
