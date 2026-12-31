# NotchFit v1.0.0 — verification record

Date: 2026-12-31. Apple Silicon, macOS 27.2.1; Xcode 27.3; Swift 6.4.4. Deployment target macOS 14.0.

All runtime preference tests used mocks; no real macOS preference changes were performed.

| Metric | Target | Observed |
|---|---|---|
| Release app allocated size | <10 MB | 3,088 KiB (~3.02 MiB) — pass (including bundled MIT license) |
| DMG size | informational | 2,232,067 bytes (~2.13 MiB) |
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

## About NotchFit update
Native About panel includes Sittichai Taykum, Network Engineer, CCIE # 67220, linked GitHub profile neunglab, and bundle-derived release/build version. Accessible from the application menu and header version link. Verified visually in the Debug mock app: Notch Blue icon, Version 1.0.0 (1), all requested credit lines, and clickable GitHub link were present. Mock app quit and desktop inventory confirmed it was no longer running. All 11 mock unit tests passed again. Universal release and DMG checksum verified; no real preferences changed.

## Screen-aware comparison preview
The mock app detected a 33 pt top menu bar and a notch from AppKit display geometry. The current saved values and proposed values are rendered separately using a cropped right-side segment and constant 15 pt sample SF Symbols. In the observed GUI, Compact changed the lower preview from 12/8 to 6/4 while the top stayed 12/8; mock Apply verified both and updated the upper row to 6/4. Raising only spacing to 24 widened the lower row without changing icon size or the saved values. Mock app exited after testing. All 13 unit tests passed. No actual preference writes, screen recording, Accessibility permission, private menu-item APIs, polling, or persistent status items. The key-to-geometry mapping is explicitly an estimate (spacing + padding), missing keys use preview-only 12/8, extreme values are capped for drawing only. Actual third-party icon positions, dimensions, menu bar tint and effective runtime layout have not been measured. Final universal build and DMG checksum verified.

## GitHub documentation and MIT distribution notice
The existing MIT License (Copyright 2026 neunglab) is preserved. The universal app now carries a byte-identical LICENSE resource, and the DMG staging root includes LICENSE.txt. Both copies, the local code signature, both architectures, and final DMG checksum were verified before cleaning temporary build artifacts. No change to preference behavior.

## NotchFit v1.1.0 (build 2) — selective updates and native settings

Date: 2026-12-31. Same Apple Silicon development environment as above.

| Metric | Target | Observed |
|---|---|---|
| Release app allocated size | <10 MB | 3,244 KiB (~3.17 MiB) — pass |
| DMG size | informational | 2,279,334 bytes (~2.17 MiB) |
| Architectures | ARM64 + x86_64 | Both confirmed by lipo |
| Mock unit tests | All pass | 18/18, zero failures |
| Third-party dependencies | 0 | 0 |
| Idle memory, idle CPU, startup time | <50 MB, ~0%, <1 s | Interactive Release measurements pending |

- Selective Apply reads both preferences and writes only intentionally staged keys whose values differ. Tests cover unchanged and missing keys, externally updated untouched keys, partial failures and rollback, and exact staged commands.
- Debug mock UI opened with both keys marked Keep Current. Changing spacing from 12 to 6 generated only the spacing write command while padding stayed 8. Native Menu Bar Settings opened successfully on macOS 27.2.1, showing real system/app icon and menu bar controls. No system setting was changed. Older macOS routes and the Accessibility Display shortcut were not GUI-tested.
- Mock app was quit and desktop inventory reported it was no longer running. Full production child-process census, preference persistence, resulting physical menu bar layout, and Release CPU/memory/startup measurements remain unverified.
- Universal Release compiled, version 1.1.0 (2) confirmed, strict ad hoc code-signature verification passed, icon and bundled MIT license byte-matched source files, and final DMG checksum verified. Not notarized; mounting/installing the final DMG has not been verified. No real preference writes were performed.
- Previous v1.0.0 DMG retained. Temporary app/build artifacts removed after verification.

## NotchFit v1.1.1 (build 3) — logout confirmation

Date: 2026-12-31. Apple Silicon development environment as above.

- 23/23 hostless XCTest cases passed, zero failures. Added coverage for Later with Apply Settings and Apply & Quit, explicit mock logout request (only once after verified changes), logout request failure (settings retained, app open), unchanged values (no prompt), and restore prompting only on an actual change. Existing failure/rollback tests still pass.
- Native AppKit alert uses Later as the safe default. Real logout uses Apple's normal `kAELogOut` Apple event sent to loginwindow, never forced termination. Debug and Release `--mock` skip the actual system event. A successfully dispatched request is not proof of a completed logout. macOS policy or permissions may block the request; the app provides a manual logout fallback.
- Final Release size: 3,264 KiB (~3.19 MiB); DMG 2,284,869 bytes (~2.18 MiB). Both architecture slices, version 1.1.1 (3), strict ad-hoc signature, Apple Events automation entitlement (without get-task-allow), usage description, icon/license resources, and DMG checksum verified.
- No real preferences modified or actual logout requested during development/testing. Native alert rendering, real logout delivery/permission behavior, and final DMG mounting/installing have not been exercised; interactive Release resource and lifecycle measurements remain pending. No new background service or third-party dependency.
- Previous DMGs retained. Temporary app/build artifacts removed after verification.

## NotchFit v1.1.2 (build 4) — About release link

Date: 2026-12-31. About NotchFit now links directly to the project's GitHub Releases page. The author name, role, CCIE number and bundle-derived version are retained.

- 23/23 mock XCTest cases passed. No real preferences modified or logout requested.
- Universal Release app built and strict ad-hoc signature, version 1.1.2 (4), both architecture slices, release URL in the compiled binary, bundled MIT license and DMG checksum verified.
- App allocated size: 3,264 KiB (~3.19 MiB); DMG: 2,284,815 bytes (~2.18 MiB).
- About panel rendering and link activation have not been GUI-tested for this update. No Apple notarization or new production resource measurements.
- Older DMGs retained; temporary app and build artifacts removed after verification.
