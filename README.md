<img src="docs/icono-app.png" width="128" alt="Despierto app icon">

# Despierto 🦉

A macOS menu bar app that keeps your screen from going to sleep. *Despierto* is Spanish for "awake".

![Menu bar icons](docs/opciones-buho.png)

- **Outlined owl, eyes closed:** off. The screen can sleep as usual.
- **Filled owl, eyes open:** on. The screen stays awake.

The app's interface is in Spanish. Menu labels are shown below in parentheses.

## Usage

- **Left-click** the owl to turn it on or off.
- **Right-click** (or ⌥/⌃-click) to open the menu:
  - keep the screen awake for 15 min, 30 min, 1 h, 2 h, 5 h or indefinitely (*Mantener despierto durante…*);
  - **Click duration** (*Tiempo al hacer clic*): how long a left-click keeps the screen awake;
  - **Open at login** (*Abrir al iniciar sesión*);
  - quit (*Salir*).

When you pick a duration, a countdown appears next to the owl and the app turns itself off when time runs out.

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

## How it works

While it's on, Despierto holds a macOS power assertion (`kIOPMAssertionTypePreventUserIdleDisplaySleep`). You can see it with `pmset -g assertions`.

## License

[MIT](LICENSE)
