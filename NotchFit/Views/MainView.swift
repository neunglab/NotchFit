import SwiftUI
import AppKit

struct MainView: View {
    @ObservedObject var model: SettingsViewModel
    let onAbout: () -> Void
    @ObservedObject var previewDisplay: PreviewDisplay

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                if model.mock {
                    Label("Mock mode — no real preferences are changed", systemImage: "shield.checkered")
                        .font(.caption.weight(.medium)).foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Menu Bar Preview").font(.headline)
                        Spacer()
                        Text("Estimated · 15 pt sample icons")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                    if let current = model.current {
                        previewRow("Current saved values", settings: current)
                    } else {
                        Text(model.busy ? "Reading current preferences…" : "Current preferences unavailable")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    previewRow("Preview after applying", settings: model.draft)
                    Text(previewNote).font(.caption2).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                control("Icon Spacing", key: .spacing)
                control("Selection Padding", key: .padding)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Presets").font(.subheadline.weight(.semibold))
                    HStack(spacing: 8) {
                        preset("Compact", 6, 4)
                        preset("Balanced", 12, 8)
                        preset("Comfortable", 18, 12)
                    }
                }
                Divider()
                systemSettingsSection
                DisclosureGroup("Advanced Details", isExpanded: $model.advanced) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Generated Commands").font(.caption.weight(.semibold))
                        Text(model.commands).font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(9).background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))
                        Button(model.copied ? "Copied" : "Copy Commands") {
                            NSPasteboard.general.clearContents()
                            model.copied = NSPasteboard.general.setString(model.commands, forType: .string)
                        }.disabled(model.editedKeys.isEmpty || model.busy)
                        if !model.details.isEmpty {
                            Text("Execution Details").font(.caption.weight(.semibold))
                            ScrollView {
                                Text(model.details.joined(separator: "\n")).font(.system(.caption, design: .monospaced))
                                    .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            }.frame(maxHeight: 130)
                        }
                    }.padding(.top, 8)
                }.font(.subheadline.weight(.medium))
                status
                HStack(spacing: 10) {
                    Button { model.apply() } label: {
                        Text("Apply Settings").frame(maxWidth: .infinity)
                    }.buttonStyle(.bordered).controlSize(.large)
                    Button { model.apply(quitAfter: true) } label: {
                        Text("Apply & Quit").frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).tint(.blue).controlSize(.large)
                }.disabled(!model.canApply)
                HStack {
                    Button("Restore Original Settings") { model.confirm = .original }
                    Spacer()
                    Button("Restore System Defaults") { model.confirm = .defaults }
                }.buttonStyle(.link).font(.caption).disabled(!model.canApply)
                Text("Only selected values are changed. After saving, choose whether to log out now or later.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }.padding(22)
        }
        .frame(minWidth: 460, idealWidth: 480, minHeight: 510, idealHeight: 595)
        .confirmationDialog(model.confirm?.rawValue ?? "", isPresented: Binding(get: { model.confirm != nil }, set: { if !$0 { model.confirm = nil } }), titleVisibility: .visible, presenting: model.confirm) { choice in
            Button(choice.rawValue) {
                if choice == .defaults { model.apply(target: .systemDefaults) }
                else if let original = model.original { model.apply(target: original) }
                model.confirm = nil
            }
            Button("Cancel", role: .cancel) { model.confirm = nil }
        } message: { choice in
            Text(choice == .defaults ? "Remove both custom spacing and selection padding values. Other macOS settings will not be changed." : "Restore the two saved spacing and padding values from before first use of NotchFit. Other macOS settings will not be changed.")
        }
        .onChange(of: model.commands) { _, _ in model.copied = false }
    }

    private func previewRow(_ title: String, settings: Preferences) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.caption.weight(.medium))
                Spacer()
                Text("Spacing \(settings.spacing.display) · Padding \(settings.padding.display)")
                    .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
            }
            MenuBarPreview(settings: settings, metrics: previewDisplay.metrics)
        }
    }

    private var previewNote: String {
        let metrics = previewDisplay.metrics
        let currentUsesDefault = model.current.map { MenuBarPreviewValues($0).usesEstimatedDefault } ?? false
        let draftValues = MenuBarPreviewValues(model.draft)
        let capped = draftValues.cappedForPreview || (model.current.map { MenuBarPreviewValues($0).cappedForPreview } ?? false)
        var note = "Right-hand segment • Bar \(Int(metrics.barHeight.rounded())) pt"
        if metrics.notchWidth > 0 { note += " • Notch detected" }
        note += ". Sample icons, approximate spacing; real macOS layout may differ."
        if currentUsesDefault || draftValues.usesEstimatedDefault { note += " Unset values use preview estimates (12/8)." }
        if capped { note += " Extreme values are capped in the preview only." }
        return note
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("NotchFit").font(.system(size: 23, weight: .semibold))
                Text("Menu Bar Spacing Manager").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button("v" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"), action: onAbout)
                .buttonStyle(.link)
                .font(.caption)
                .accessibilityLabel("About NotchFit")
                .help("About NotchFit")
        }
    }

    private func control(_ title: String, key: PreferenceKey) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(model.draft[key].display).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                if let current = model.current {
                    Text("Current: \(current[key].display)").font(.caption2).foregroundStyle(.secondary)
                }
            }
            Slider(value: Binding(get: { model.sliderValue(key) }, set: { model.change(key, $0) }), in: 0...24, step: 1)
                .accessibilityLabel(title).disabled(!model.canApply)
            HStack(spacing: 8) {
                Text(model.editedKeys.contains(key) ? "Change on Apply" : "Keep Current")
                    .font(.caption2)
                    .foregroundStyle(model.editedKeys.contains(key) ? Color.accentColor : Color.secondary)
                Spacer()
                Button("Use System Default") { model.stageSystemDefault(key) }
                    .disabled(!model.canApply || model.draft[key] == .missing)
                Button("Keep Current") { model.keepCurrent(key) }
                    .disabled(!model.canApply || !model.editedKeys.contains(key))
            }.font(.caption2).buttonStyle(.link)
        }
    }

    private var systemSettingsSection: some View {
        DisclosureGroup("More Menu Bar Settings", isExpanded: $model.systemSettingsExpanded) {
            VStack(alignment: .leading, spacing: 10) {
                Text("These settings are managed by macOS. Open System Settings to change them directly. NotchFit does not write, back up, or restore them.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 26 {
                    settingsLink("Menu Bar Settings", detail: "System/app icons, Auto Hide, and background (when available).", symbol: "menubar.rectangle", destination: "com.apple.ControlCenter-Settings.extension")
                } else {
                    settingsLink("Control Center", detail: "Show or hide system menu bar icons.", symbol: "switch.2", destination: "com.apple.ControlCenter-Settings.extension")
                    settingsLink("Desktop & Dock", detail: "Find the menu bar Auto Hide option.", symbol: "dock.rectangle", destination: "com.apple.Desktop-Settings.extension")
                }
                settingsLink("Accessibility · Display", detail: "Menu bar text size: Default or Large.", symbol: "textformat.size", destination: "com.apple.Accessibility-Settings.extension?Display")
                Button("Open System Settings") { openSettings(destination: nil) }
                    .buttonStyle(.link).font(.caption)
                if let message = model.systemSettingsMessage {
                    Text(message).font(.caption2).foregroundStyle(.secondary)
                }
            }.padding(.top, 8)
        }.font(.subheadline.weight(.medium)).disabled(model.busy)
    }

    private func settingsLink(_ title: String, detail: String, symbol: String, destination: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: symbol).frame(width: 20).foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.caption.weight(.semibold))
                Text(detail).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                openSettings(destination: destination)
            } label: {
                Label("Open", systemImage: "arrow.up.right.square")
                    .font(.caption)
            }.buttonStyle(.bordered).accessibilityLabel("Open \(title)")
        }
    }

    private func openSettings(destination: String?) {
        guard !model.busy else { return }
        model.systemSettingsMessage = nil
        let root = "x-apple.systempreferences:"
        if let url = URL(string: root + (destination ?? "")), NSWorkspace.shared.open(url) { return }
        if destination != nil, let fallback = URL(string: root), NSWorkspace.shared.open(fallback) {
            model.systemSettingsMessage = "Opened System Settings. Choose the requested pane manually."
        } else {
            model.systemSettingsMessage = "Could not open System Settings. Open it manually from the Apple menu."
        }
    }

    private func preset(_ title: String, _ spacing: Int, _ padding: Int) -> some View {
        Button {
            model.usePreset(spacing, padding)
        } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(model.draft == .custom(spacing, padding) ? .accentColor : .secondary)
        .disabled(!model.canApply)
        .accessibilityAddTraits(model.draft == .custom(spacing, padding) ? .isSelected : [])
    }

    private var status: some View {
        HStack(alignment: .top, spacing: 8) {
            if model.busy { ProgressView().controlSize(.small) }
            else { Image(systemName: model.failed ? "exclamationmark.triangle.fill" : "checkmark.circle").foregroundStyle(model.failed ? Color.orange : Color.green) }
            Text(model.message).font(.caption).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Read Current") {
                previewDisplay.update(screen: NSApp.keyWindow?.screen ?? NSScreen.main)
                model.load()
            }.buttonStyle(.link).font(.caption).disabled(model.busy || model.pendingLogoutQuit != nil)
        }.padding(9).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
    }
}
