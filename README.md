<img src="docs/icono-app.png" width="128" alt="Despierto app icon">

# Despierto 🦉

A macOS menu bar app that keeps your screen from going to sleep. *Despierto* is Spanish for "awake".

![Menu bar icons](docs/opciones-buho.png)

- **Outlined owl, eyes closed:** off. The screen can sleep as usual.
- **Filled owl, eyes open:** on. The screen stays awake.

## Usage

- **Left-click** the owl to turn it on or off.
- **Right-click** (or ⌥/⌃-click) to open the menu:
  - **Keep awake for…** 15 min, 30 min, 1 h, 2 h, 5 h or indefinitely;
  - **Click duration**: how long a left-click keeps the screen awake;
  - **Open at login**;
  - **Check for updates…**;
  - **Quit**.

When you pick a duration, a countdown appears next to the owl and the app turns itself off when time runs out.

## Updates

From version 1.2, Despierto checks this repository's latest release shortly after it opens and then once a day. From 1.3 it also checks when the Mac wakes up if a day has passed, and if it was keeping the screen awake when it updated, it turns back on with the time it had left. When there's a newer version it asks before doing anything: **Install and Restart**, **Later** or **Skip This Version**. You can also check any time from the menu.

Each release carries `Despierto.zip` and `Despierto.zip.sig`, an Ed25519 signature of the zip. The app only installs a zip whose signature matches the public key built into it, so a tampered download is refused. The only network requests the app makes are these: the GitHub releases API and the release download.

## Install

1. Download `Despierto.zip` from the [latest release](../../releases/latest) and unzip it.
2. Drag `Despierto.app` to **Applications**.
3. The app isn't signed with an Apple Developer certificate, so macOS blocks it the first time you open it.
   Open it, dismiss the warning, then go to **System Settings → Privacy & Security → Open Anyway**.
   Or run this in Terminal:

   ```bash
   xattr -dr com.apple.quarantine /Applications/Despierto.app
   ```

Requires macOS 13 or later. Runs natively on Apple silicon and Intel Macs.

## Build

You only need the Xcode command line tools:

```bash
./build.sh
```

This creates `Despierto.app` in the project folder, with its app icon drawn by `tools/icono`.

## Release

1. Once: `tools/keygen.sh` creates the update signing key, stores it in your Keychain as `despierto-update-key` and prints the public key to put in `Updater.swift`. Back the private key up somewhere safe: without it, installed copies can't be updated.
2. Bump the version in `build.sh`, commit and push.
3. `./release.sh` builds, zips, signs and verifies the signature, then asks before publishing the GitHub release.

## How it works

While it's on, Despierto holds a macOS power assertion (`kIOPMAssertionTypePreventUserIdleDisplaySleep`). You can see it with `pmset -g assertions`.

## License

[MIT](LICENSE)
