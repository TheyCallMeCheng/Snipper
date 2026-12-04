import SnipperCore
import SwiftUI

struct PanelSearchField: View {
    let placeholder: String
    let clearHelp: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            TextField(placeholder, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(clearHelp)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

struct MainPanelView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var recents: RecentPickerStore
    @ObservedObject var eventTapManager: EventTapManager
    @ObservedObject var updateService: UpdateService
    @ObservedObject var launchAtLoginService: LaunchAtLoginService
    @ObservedObject var viewModel: PanelViewModel

    let onPasteItem: (ClipboardItem, Bool) -> Void
    let onPastePickerText: (String) -> Void
    let onSnipArea: () -> Void
    let onClose: () -> Void
    let onShortcutsChanged: () -> Void
    let onRecheckAccessibility: () -> Void

    @State private var hoveredTopBarID: String?

    private var lang: AppLanguage { settings.language }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topBar
                Divider()
                    .opacity(0.45)

                if viewModel.showSettings {
                    SettingsView(
                        store: store,
                        settings: settings,
                        eventTapManager: eventTapManager,
                        updateService: updateService,
                        launchAtLoginService: launchAtLoginService,
                        viewModel: viewModel,
                        onBack: { viewModel.showSettings = false },
                        onShortcutsChanged: onShortcutsChanged,
                        onRecheckAccessibility: onRecheckAccessibility
                    )
                } else {
                    activeTabContent
                }

                if (settings.autoPasteEnabled || settings.interceptCmdShift4 || settings.hotkeyPreset.usesEventTap) &&
                    !viewModel.isAccessibilityTrusted &&
                    !viewModel.dismissedAccessibilityBanner &&
                    !viewModel.showSettings {
                    accessibilityBanner
                }
            }

            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.78)))
                    .padding(.bottom, 12)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(width: 360, height: 468)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .animation(.easeInOut(duration: 0.16), value: viewModel.toastMessage)
        .task(id: viewModel.isAccessibilityTrusted) {
            guard !viewModel.isAccessibilityTrusted else { return }
            while !Task.isCancelled && !viewModel.isAccessibilityTrusted {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard !Task.isCancelled else { break }
                if PasteService.isAccessibilityTrusted() {
                    viewModel.refreshAccessibilityStatus()
                    onRecheckAccessibility()
                    break
                }
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 5) {
            Capsule()
                .fill(Color.primary.opacity(0.22))
                .frame(width: 36, height: 4)
                .padding(.top, 7)

            HStack(spacing: 4) {
                ForEach(PanelTab.allCases) { tab in
                    tabButton(for: tab)
                }

                Spacer()

                Button(action: onSnipArea) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(hoveredTopBarID == "snip" ? Color.primary.opacity(0.07) : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hoveredTopBarID = $0 ? "snip" : (hoveredTopBarID == "snip" ? nil : hoveredTopBarID) }
                .help(L10n.string("action.snip_area", language: lang))

                Button {
                    viewModel.refreshAccessibilityStatus()
                    onRecheckAccessibility()
                    viewModel.showSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(viewModel.showSettings ? Color.accentColor : Color.secondary)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(
                                    viewModel.showSettings
                                    ? Color.accentColor.opacity(0.14)
                                    : (hoveredTopBarID == "settings" ? Color.primary.opacity(0.07) : Color.clear)
                                )
                        )
                        .overlay(alignment: .topTrailing) {
                            if updateService.availableRelease != nil {
                                Circle()
                                    .fill(Color.accentColor)
                                    .frame(width: 6, height: 6)
                                    .offset(x: -5, y: 5)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hoveredTopBarID = $0 ? "settings" : (hoveredTopBarID == "settings" ? nil : hoveredTopBarID) }
                .help(L10n.string("action.settings", language: lang))

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(hoveredTopBarID == "close" ? Color.primary.opacity(0.07) : Color.clear)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hoveredTopBarID = $0 ? "close" : (hoveredTopBarID == "close" ? nil : hoveredTopBarID) }
                .help(L10n.string("action.close", language: lang))
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
    }

    private func tabButton(for tab: PanelTab) -> some View {
        let isSelected = !viewModel.showSettings && viewModel.activeTab == tab
        let hoverKey = "tab.\(tab.rawValue)"
        let isHovered = hoveredTopBarID == hoverKey

        return Button {
            viewModel.showSettings = false
            viewModel.activeTab = tab
            viewModel.searchQuery = ""
            viewModel.selectedIndex = 0
        } label: {
            Group {
                switch tab {
                case .clipboard:
                    Image(systemName: "list.clipboard")
                        .font(.system(size: 14.5, weight: .medium))
                case .emoji:
                    Image(systemName: "face.smiling")
                        .font(.system(size: 14.5, weight: .medium))
                case .kaomoji:
                    Text(";)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                case .symbols:
                    Text("Ω")
                        .font(.system(size: 15, weight: .semibold))
                }
            }
            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
            .frame(width: 40, height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                        ? Color.accentColor.opacity(0.15)
                        : (isHovered ? Color.primary.opacity(0.07) : Color.clear)
                    )
            )
            .overlay(alignment: .bottom) {
                if isSelected {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 18, height: 2.5)
                        .offset(y: -1.5)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hoveredTopBarID = $0 ? hoverKey : (hoveredTopBarID == hoverKey ? nil : hoveredTopBarID) }
        .help(tab.title(language: lang))
    }

    @ViewBuilder
    private var activeTabContent: some View {
        switch viewModel.activeTab {
        case .clipboard:
            ClipboardTabView(
                store: store,
                settings: settings,
                viewModel: viewModel,
                onPasteItem: onPasteItem
            )
        case .emoji:
            EmojiPickerView(
                recents: recents,
                language: lang,
                searchQuery: $viewModel.searchQuery,
                onSelect: onPastePickerText
            )
        case .kaomoji:
            KaomojiPickerView(
                language: lang,
                searchQuery: $viewModel.searchQuery,
                onSelect: onPastePickerText
            )
        case .symbols:
            SymbolsPickerView(
                language: lang,
                searchQuery: $viewModel.searchQuery,
                onSelect: onPastePickerText
            )
        }
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 12))
                .foregroundStyle(.orange)

            Text(L10n.string("accessibility.banner", language: lang))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            Button(L10n.string("action.enable", language: lang)) {
                PasteService.openAccessibilitySettings()
                viewModel.refreshAccessibilityStatus()
                onRecheckAccessibility()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.mini)

            Button {
                viewModel.dismissedAccessibilityBanner = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.10))
        .overlay(alignment: .top) {
            Divider().opacity(0.45)
        }
    }
}
