import SwiftUI
import AppKit

struct MainView: View {
    @ObservedObject var model: SettingsViewModel
    let onAbout: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                if model.mock {
                    Label("Mock mode — no real preferences are changed", systemImage: "shield.checkered")
                        .font(.caption.weight(.medium)).foregroundStyle(.orange)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Menu Bar Preview").font(.headline)
                    MenuBarPreview(spacing: model.sliderValue(.spacing), padding: model.sliderValue(.padding))
                    Text("Simulated preview. Actual spacing may vary by macOS version.")
                        .font(.caption).foregroundStyle(.secondary)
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
                DisclosureGroup("Advanced Details", isExpanded: $model.advanced) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Generated Commands").font(.caption.weight(.semibold))
                        Text(model.commands).font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(9).background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))
                        Button(model.copied ? "Copied" : "Copy Commands") {
                            NSPasteboard.general.clearContents()
                            model.copied = NSPasteboard.general.setString(model.commands, forType: .string)
                        }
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
                Text("Changes may require logging out and back in. NotchFit does not restart your session.")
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
            Text(choice == .defaults ? "Remove both custom values so macOS can choose its own defaults." : "Restore the saved values from before first use of NotchFit.")
        }
        .onChange(of: model.commands) { _, _ in model.copied = false }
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
            HStack {
                Text("Compact"); Spacer(); Text("Wide")
            }.font(.caption).foregroundStyle(.secondary)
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
            Button("Read Current") { model.load() }.buttonStyle(.link).font(.caption).disabled(model.busy)
        }.padding(9).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 7))
    }
}
