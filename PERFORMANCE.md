# NotchFit v1.0.0 — verification record

Date: 2026-12-31. Apple Silicon, macOS 27.2.1; Xcode 27.3; Swift 6.4.4. Deployment target macOS 14.0.

All runtime preference tests used mocks; no real macOS preference changes were performed.

| Metric | Target | Observed |
|---|---|---|
| Release app allocated size | <10 MB | 2,932 KiB (~2.86 MiB) — pass (Notch Blue icon included) |
| DMG size | informational | 2,194,750 bytes (~2.09 MiB) |
| Architectures | ARM64 + x86_64 | Both slices confirmed by lipo |
| Third-party dependencies | 0 | 0 — source/build inspection |
| Idle memory | <50 MB | Pending interactive Release measurement |
| Idle CPU | ~0% | Pending interactive Release measurement |
| Startup time | <1 second | Pending interactive Release measurement |
| App running after Apply & Quit | No | Debug mock GUI: NotchFit isRunning=false after successful verification and quit |
| Child process count after quit | 0 | Mock mode creates no subprocess; production process census pending |

## Tests
- 11/11 hostless XCTest cases passed (zero failures). Covers reading/saving original values, missing/zero distinction, apply and read-back, restore, backup persistence, partial writes, failed rollback, verification mismatch, initial read failure, safe error/timeout handling, exact defaults arguments, and success-only quit callback.
- Debug GUI inspected in light mode; Compact preset updated both sliders and simulated preview; Apply Settings updated both mock current values to 6/4, displayed “Both preferences verified”; Apply & Quit closed the app; desktop inventory reported isRunning=false.
- The GUI test preceded final minor cosmetic changes. Final source was recompiled and hostless tests rerun successfully.
- Debug/final-release builds succeeded. Universal release signature verified with codesign --verify --deep --strict (ad hoc). DMG compressed UDZO checksum verified via hdiutil verify. Mounting/installing the DMG was not verified in this restricted shell.
- xcodebuild test could not access testmanagerd (sandbox), so build-for-testing plus direct xcrun xctest was used instead.
- Direct GUI launch in the shell aborts at AppKit application registration; GUI was successfully exercised through the desktop interface instead. Shell cannot query sysmond process inventory. Thus release GUI lifecycle probes and resource measurements must be executed from an interactive Terminal, not inferred from failed launches.
- No login-item registration or helper/daemon/status item implementation; inspected release bundle contains only binary, Info.plist, PkgInfo and code signature.
- Final-window close termination and busy-close rejection are implemented; live independent final-window-close and forced-failure GUI probes are pending. View-model success/failure behavior is tested.
- Production preferences persistence and resulting actual menu bar appearance remain untested without separate approval. Mock original backup file persists between instances.
- Intel and minimum macOS 14 runtime were not physically tested. Dark mode and exact match to the earlier UI reference remain unverified.

Run `./scripts/measure-mock.zsh /Volumes/NotchFit/NotchFit.app` in normal Terminal to collect release startup, idle RSS/CPU, and mock lifecycle results without writing any real preferences. RSS is not the same as Activity Monitor physical footprint; capture both if needed.

## Notch Blue artwork update
The selected original was saved as NotchFit/Resources/NotchBlue.png. The bundled NotchFit.icns contains standard multiresolution PNG icon records (16–1024 px); ImageIO successfully decoded it, including the 128 px preview. The final universal release built successfully, the Info.plist CFBundleIconFile points to NotchFit.icns, the icon bytes in the signed app match the source, and the updated DMG checksum passed. The window header now uses the macOS application icon. Finder/Dock and the updated header were not re-opened for GUI inspection; the earlier mock unit/lifecycle results are from before this visual-only update. No real preferences were modified.
