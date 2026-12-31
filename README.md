<p align="center">
  <img src="NotchFit/Resources/NotchBlue.png" alt="NotchFit app icon" width="112">
</p>

<h1 align="center">NotchFit</h1>

<p align="center">
  A lightweight, open-source macOS utility to customize menu bar spacing and padding. Designed for MacBooks with a notch. Configure once, quit, and enjoy. No background processes.
</p>

<p align="center">
  <a href="https://github.com/neunglab/NotchFit/releases">Releases</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#building-from-source">Build</a> ·
  <a href="LICENSE">MIT License</a>
</p>

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-007AFF)
![Apple Silicon and Intel](https://img.shields.io/badge/Architecture-ARM64%20%7C%20x86__64-555555)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138)
![License](https://img.shields.io/badge/License-MIT-green)
![Distribution](https://img.shields.io/badge/Distribution-Preview-orange)

> [!IMPORTANT]
> **Preview release — not Apple-notarized.** NotchFit is free and open source under the MIT License. The downloadable DMG is intended for testing and uses ad-hoc code signing, not an Apple Developer ID signature. macOS Gatekeeper may warn about or block the app. If you prefer not to install a non-notarized binary, build it from the published source using Xcode. Keep macOS security protections enabled.

## Why NotchFit?

MacBooks with a display notch can run out of space for menu bar items. NotchFit lets you fine-tune the spacing and selection padding of status items without typing Terminal commands.

NotchFit is an **on-demand configuration utility**, not a persistent menu bar manager. Open it, choose your settings, apply, and quit. The saved preferences remain in macOS after the application closes, subject to macOS behavior.

## Features

- Adjust menu bar icon spacing and selection padding independently, from 0 to 24.
- Read the two currently saved preferences at launch or with **Read Current**.
- Compare current settings with a live, screen-aware proposed preview.
- Choose Compact, Balanced, or Comfortable presets.
- Keep Current or Use System Default independently for each preference.
- Open native Menu Bar and Accessibility Display settings for OS-managed options.
- Apply and verify settings, then choose **Log Out Now** or **Later** when a value actually changes. **Apply & Quit** closes after choosing Later.
- Restore the preferences saved before first use, or remove custom values to restore system defaults.
- Attempt rollback and verify the result if a preference operation fails.
- Inspect and copy generated Terminal commands in Advanced Details.
- Native SwiftUI interface with Light and Dark Mode support.
- No menu bar status item, login item, background service, third-party dependency, or administrator access.

## Getting started

### Requirements

- macOS 14 (Sonoma) or later is the deployment target.
- Universal release for Apple Silicon (arm64) and Intel (x86_64).
- No external runtime or internet connection required.

The current release was built and tested with mocks on an Apple Silicon Mac. Intel and macOS 14 runtime compatibility have not been independently verified.

### Download and install (preview DMG)

The source code is available in this repository. Preview binaries are distributed through [GitHub Releases](https://github.com/neunglab/NotchFit/releases) when a DMG has been published. They are provided for testing and feedback, not as fully validated production builds.

1. Open the project's [GitHub Releases](https://github.com/neunglab/NotchFit/releases) page.
2. If a DMG is attached to a release, download `NotchFit-v1.1.2.dmg` (or the corresponding version).
3. Open the disk image and drag **NotchFit** to the **Applications** folder.
4. Launch NotchFit from Applications.

If there is no published DMG asset yet, follow the [build instructions](#building-from-source) to create one locally.

### Code signing and Gatekeeper

| Distribution check | Preview DMG |
| --- | --- |
| Ad-hoc code signature | Verified locally |
| Hardened Runtime | Enabled |
| Apple Developer ID signature | Not included |
| Apple Notarization | Not performed |

Gatekeeper may refuse to open the downloaded app because it cannot verify the developer or notarization status. This is a normal macOS security check. Do not disable Gatekeeper or remove quarantine metadata to install NotchFit. If the preview is blocked, use the [source build instructions](#building-from-source) instead, or wait for a Developer ID-signed and notarized release.

See Apple's [Notarizing macOS software before distribution](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/) for more information on the distinction between code signing and notarization.

A verified local signature and DMG checksum do not establish Apple approval, runtime compatibility, or the absence of bugs. The preview is offered as-is under the MIT License. Please report reproducible issues on [GitHub Issues](https://github.com/neunglab/NotchFit/issues).

### Use

| Control | Purpose |
| --- | --- |
| Icon Spacing | Adjust the spacing between menu bar status items. |
| Selection Padding | Adjust the space around an item's selection area. |
| Read Current | Reload saved values; discard unapplied edits. |
| Keep Current | Cancel a staged change to one preference; leave its latest system value untouched. |
| Use System Default | Stage removal of only the selected preference. |
| Apply Settings | Write and verify selected changes; choose logout now or later. Later keeps NotchFit open. |
| Apply & Quit | Write and verify selected changes; Later closes NotchFit. If nothing changed, quit after verification without a logout prompt. |
| Restore Original Settings | Restore the first saved snapshot, including missing values. |
| Restore System Defaults | Remove the two custom values so macOS can determine its defaults. |

| Preset | Spacing | Padding |
| --- | ---: | ---: |
| Compact | 6 | 4 |
| Balanced | 12 | 8 |
| Comfortable | 18 | 12 |

These are proposed NotchFit presets, not Apple-defined system defaults.

Changes may require logging out and back in before the real menu bar updates. After a verified change (including a restore), NotchFit displays a native **Settings Saved Successfully** confirmation:

- **Later** (default): keep the saved settings and continue working. With Apply & Quit, NotchFit closes; with Apply Settings or a restore, it stays open.
- **Log Out Now**: explicitly request normal macOS logout. Save your documents first. macOS manages the session transition and application termination. If logout is cancelled or blocked, the settings remain saved; the app stays open if still running. If the request fails, NotchFit displays an error and instructions to log out manually from the Apple menu. macOS may ask for Automation permission.

Unchanged or failed preference operations do not show a logout prompt. Debug and `--mock` never send a real logout request. NotchFit does not restart your Mac, forcibly terminate other apps, or log you out automatically.

## More Menu Bar Settings (v1.1)

Open the **More Menu Bar Settings** section to go directly to the native macOS settings for system and app menu bar items (where supported), Auto Hide, background appearance, or menu bar text size (Default/Large). These controls belong to macOS, not NotchFit. On earlier macOS versions the app links to the Control Center and Desktop & Dock panes where relevant.

NotchFit does not change, back up, restore, or simulate those OS-managed settings. The original backup and system-default reset cover only spacing and selection padding. The user makes any additional changes in System Settings itself. The shortcut has been verified for Menu Bar on macOS 27.2.1; other pane routing and OS versions may differ.

## How it works

NotchFit reads and writes two host-specific global preferences using the native `/usr/bin/defaults` command:

```sh
defaults -currentHost read -globalDomain NSStatusItemSpacing
defaults -currentHost read -globalDomain NSStatusItemSelectionPadding
```

For example, the Compact preset generates:

```sh
defaults -currentHost write -globalDomain NSStatusItemSpacing -int 6
defaults -currentHost write -globalDomain NSStatusItemSelectionPadding -int 4
```

These write commands change macOS preferences. They are shown here for transparency; you do not need to run them manually when using NotchFit.

On first load, NotchFit stores the original values in:

```text
~/Library/Application Support/NotchFit/original-settings.json
```

Each update takes a fresh snapshot, writes only explicitly changed values, and reads both preferences back. Untouched values are never written, including when another tool changes them after NotchFit opens. If a write or verification fails, NotchFit attempts to restore only the preferences it attempted to write and displays the result. Rollback cannot be guaranteed after a forced termination or concurrent external changes. Avoid editing these preferences elsewhere while NotchFit is applying settings.

The preview uses public AppKit screen metrics, a cropped right-hand menu bar segment, and fixed-size sample SF Symbols. It illustrates relative spacing changes rather than capturing the actual screen. Missing preference keys use preview-only estimates; the real values remain unchanged until Apply.

### Limitations

- **NotchFit does not resize, rearrange, or hide individual menu bar icons.** It adjusts spacing and selection padding only.
- These preference keys are undocumented implementation settings and may behave differently or cease to work in future macOS versions.
- A successful read-back confirms persisted preferences, not an immediate visual update.
- Preview geometry and the relationship between the keys and actual icon placement are approximate. Third-party app icons are not captured.
- NotchFit does not require Screen Recording, Accessibility, or root permission.

## Building from source

The application is written in Swift and SwiftUI with AppKit for lifecycle management and native screen metrics. There are no package-manager dependencies.

Clone the repository:

```sh
git clone https://github.com/neunglab/NotchFit.git
cd NotchFit
open NotchFit.xcodeproj
```

Build and run the **NotchFit** scheme in Xcode. The Debug configuration always uses an in-memory mock preference service, so it does not change your real macOS preferences. The Release configuration uses real preferences unless explicitly launched with `--mock`.

Run the mock tests:

```sh
./scripts/test-mock.sh
```

Create a universal Release DMG (Xcode command-line tools required):

```sh
./scripts/build-release.sh
```

The verified, compressed DMG will be saved in:

```text
release/NotchFit-v1.1.2.dmg
```

The script verifies both architecture slices, the local code signature, the app icon, the bundled license, and the DMG checksum before replacing the release file. It removes the temporary app and staging files only after successful packaging.

The `release/` DMG is ignored by Git; upload the generated DMG to a GitHub Release when you are ready to publish it.

### Testing and performance

The most recent mock suite passed 23 tests, including the logout confirmation, Later, no-change, mock request and error paths. The universal Release app and DMG were built and their signature/checksum verified. Real preference writes and logout, Intel runtime behavior, and release idle memory/CPU/startup measurements remain unverified. See [PERFORMANCE.md](PERFORMANCE.md) for measured results and the safe mock measurement workflow.

## Privacy

NotchFit runs locally, does not collect telemetry, and does not retain a helper or status item when closed. Its original-preference backup is stored locally. The GitHub link in the About window opens the NotchFit Releases page in your browser only when clicked.

## About

**Sittichai Taykum** — Network Engineer, CCIE #67220

GitHub: [neunglab](https://github.com/neunglab) · [NotchFit Releases](https://github.com/neunglab/NotchFit/releases)

Choose **NotchFit > About NotchFit** or click the version number in the main window to view author credits and the release/build version.

## Contributing

Bug reports, suggestions, and pull requests are welcome. Please include your macOS version, Mac model or architecture, whether the display has a notch, and reproducible steps when reporting a spacing issue. Do not include private system details or other sensitive information in public issues.

## License

NotchFit is released under the [MIT License](LICENSE), Copyright (c) 2026 neunglab. You may use, copy, modify, and distribute the software, including in commercial projects, subject to the license terms. Retain the copyright and permission notices in copies or substantial portions of the software. The software is provided without warranty.

NotchFit is an independent project and is not affiliated with or endorsed by Apple Inc.
