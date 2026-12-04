import SnipperCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var eventTapManager: EventTapManager
    @ObservedObject var updateService: UpdateService
    @ObservedObject var launchAtLoginService: LaunchAtLoginService
    @ObservedObject var viewModel: PanelViewModel

    let onBack: () -> Void
    let onShortcutsChanged: () -> Void
    let onRecheckAccessibility: () -> Void

    @State private var confirmClearAll = false

    private var lang: AppLanguage { settings.language }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13.5, weight: .semibold))
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.05))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(L10n.string("action.back", language: lang))

                Text(L10n.string("settings.title", language: lang))
                    .font(.system(size: 14.5, weight: .semibold))

                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    sectionLabel(L10n.string("settings.section.general", language: lang))
                    settingCard {
                        Toggle(
                            L10n.string("settings.history_active", language: lang),
                            isOn: Binding(
                                get: { !settings.isRecordingPaused },
                                set: { settings.isRecordingPaused = !$0 }
                            )
                        )
                        .toggleStyle(.switch)
                        .font(.system(size: 12.5, weight: .medium))

                        Text(L10n.string("settings.history_active.help", language: lang))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        Divider().opacity(0.4)

                        HStack {
                            Text(L10n.string("settings.language", language: lang))
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer()
                            Picker("", selection: $settings.language) {
                                ForEach(AppLanguage.allCases) { option in
                                    Text(option.displayTitle(in: lang)).tag(option)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 120)
                        }

                        Divider().opacity(0.4)

                        HStack {
                            Text(L10n.string("settings.history_limit", language: lang))
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer()
                            Picker("", selection: $settings.maxUnpinnedItems) {
                                ForEach(AppSettings.availableHistoryLimits, id: \.self) { limit in
                                    Text("\(limit)").tag(limit)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 120)
                            .onChange(of: settings.maxUnpinnedItems) { _, _ in
                                store.trimToHistoryLimit()
                            }
                        }

                        Divider().opacity(0.4)

                        Toggle(L10n.string("settings.keep_on_restart", language: lang), isOn: $settings.persistUnpinnedOnRestart)
                            .toggleStyle(.switch)
                            .font(.system(size: 12.5, weight: .medium))

                        Divider().opacity(0.4)

                        Toggle(
                            L10n.string("settings.launch_at_login", language: lang),
                            isOn: Binding(
                                get: { launchAtLoginService.isEnabled },
                                set: { launchAtLoginService.setEnabled($0, language: lang) }
                            )
                        )
                        .toggleStyle(.switch)
                        .font(.system(size: 12.5, weight: .medium))

                        if launchAtLoginService.requiresApproval {
                            Button(L10n.string("settings.launch_at_login.requires_approval", language: lang)) {
                                launchAtLoginService.openLoginItemsSettings()
                            }
                            .buttonStyle(.link)
                            .font(.system(size: 11))
                        } else if let errorMessage = launchAtLoginService.errorMessage {
                            Text(errorMessage)
                                .font(.system(size: 11))
                                .foregroundStyle(.orange)
                        }
                    }

                    sectionLabel(L10n.string("settings.section.screenshots", language: lang))
                    settingCard {
                        Toggle(L10n.string("settings.capture_cmd_shift_4", language: lang), isOn: $settings.interceptCmdShift4)
                            .toggleStyle(.switch)
                            .font(.system(size: 12.5, weight: .medium))
                            .onChange(of: settings.interceptCmdShift4) { _, _ in
                                onShortcutsChanged()
                            }

                        HStack(spacing: 6) {
                            Circle()
                                .fill(cmdShift4StatusColor)
                                .frame(width: 7, height: 7)

                            Text(cmdShift4StatusText)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                    }

                    sectionLabel(L10n.string("settings.section.shortcuts", language: lang))
                    settingCard {
                        HStack {
                            Text(L10n.string("settings.open_shortcut", language: lang))
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer()
                            Picker("", selection: $settings.hotkeyPreset) {
                                ForEach(HotkeyPreset.allCases) { preset in
                                    Text(preset.displayTitle).tag(preset)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 120)
                            .onChange(of: settings.hotkeyPreset) { _, _ in
                                onShortcutsChanged()
                            }
                        }

                        if settings.hotkeyPreset.usesEventTap {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(eventTapManager.isActive ? Color.green : Color.orange)
                                    .frame(width: 7, height: 7)

                                Text(
                                    L10n.string(
                                        eventTapManager.isActive ? "settings.fn_active" : "settings.fn_needs_accessibility",
                                        language: lang
                                    )
                                )
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            }

                            Text(L10n.string("settings.fn_tip", language: lang))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    sectionLabel(L10n.string("settings.section.autopaste", language: lang))
                    settingCard {
                        Toggle(L10n.string("settings.auto_paste", language: lang), isOn: $settings.autoPasteEnabled)
                            .toggleStyle(.switch)
                            .font(.system(size: 12.5, weight: .medium))

                        HStack(spacing: 8) {
                            Image(systemName: viewModel.isAccessibilityTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(viewModel.isAccessibilityTrusted ? .green : .orange)
                                .font(.system(size: 13))

                            Text(
                                L10n.string(
                                    viewModel.isAccessibilityTrusted ? "settings.accessibility.granted" : "settings.accessibility.missing",
                                    language: lang
                                )
                            )
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                            Spacer()
                        }

                        if !viewModel.isAccessibilityTrusted {
                            HStack(spacing: 8) {
                                Button(L10n.string("settings.accessibility.open", language: lang)) {
                                    PasteService.openAccessibilitySettings()
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)

                                Button(L10n.string("settings.accessibility.recheck", language: lang)) {
                                    viewModel.refreshAccessibilityStatus()
                                    onRecheckAccessibility()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            Text(L10n.string("settings.accessibility.readd_hint", language: lang))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    sectionLabel(L10n.string("settings.section.updates", language: lang))
                    settingCard {
                        HStack {
                            Text(L10n.format("settings.current_version_format", language: lang, updateService.currentVersion))
                                .font(.system(size: 12.5, weight: .medium))
                            Spacer()
                            Button(L10n.string("settings.check_now", language: lang)) {
                                Task {
                                    await updateService.checkForUpdates(silent: false)
                                }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(isUpdateBusy)
                        }

                        Toggle(L10n.string("settings.check_updates_on_launch", language: lang), isOn: $settings.checkUpdatesOnLaunch)
                            .toggleStyle(.switch)
                            .font(.system(size: 12.5, weight: .medium))

                        updateStatusView
                    }

                    settingCard {
                        Button(role: .destructive) {
                            confirmClearAll = true
                        } label: {
                            Text(L10n.string("settings.clear_everything", language: lang))
                                .font(.system(size: 12, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.items.isEmpty)
                        .confirmationDialog(
                            L10n.string("settings.clear_everything.confirm_title", language: lang),
                            isPresented: $confirmClearAll,
                            titleVisibility: .visible
                        ) {
                            Button(L10n.string("settings.clear_everything.confirm_action", language: lang), role: .destructive) {
                                store.clearAllIncludingPinned()
                            }
                            Button(L10n.string("action.cancel", language: lang), role: .cancel) {}
                        }
                    }

                    Text(L10n.string("settings.keyboard_hint", language: lang))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
            }
        }
    }

    private var isUpdateBusy: Bool {
        switch updateService.state {
        case .checking, .downloading, .installing:
            return true
        default:
            return false
        }
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch updateService.state {
        case .idle:
            EmptyView()

        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(L10n.string("settings.checking_updates", language: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

        case .upToDate:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.green)
                Text(L10n.string("settings.up_to_date", language: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

        case .updateAvailable(let release):
            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.format("settings.update_available_format", language: lang, release.version))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color.accentColor)

                HStack(spacing: 8) {
                    Button(L10n.string("settings.install_and_relaunch", language: lang)) {
                        Task {
                            await updateService.installUpdate(release)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)

                    Button(L10n.string("settings.view_release", language: lang)) {
                        NSWorkspace.shared.open(release.htmlURL)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

        case .downloading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(L10n.string("settings.downloading_update", language: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

        case .installing:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(L10n.string("settings.installing_update", language: lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

        case .failed(let message):
            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(.orange)
        }
    }

    private var cmdShift4StatusColor: Color {
        if !settings.interceptCmdShift4 {
            return .secondary
        }
        return eventTapManager.isActive ? .green : .orange
    }

    private var cmdShift4StatusText: String {
        if !settings.interceptCmdShift4 {
            return L10n.string("settings.capture_cmd_shift_4.disabled", language: lang)
        }
        if eventTapManager.isActive {
            return L10n.string("settings.capture_cmd_shift_4.active", language: lang)
        }
        return L10n.string("settings.capture_cmd_shift_4.needs_accessibility", language: lang)
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 2)
    }

    private func settingCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}
