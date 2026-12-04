import SnipperCore
import SwiftUI

struct ClipboardTabView: View {
    @ObservedObject var store: ClipboardStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var viewModel: PanelViewModel

    let onPasteItem: (ClipboardItem, Bool) -> Void

    private var lang: AppLanguage { settings.language }

    private var filteredItems: [ClipboardItem] {
        store.filteredItems(query: viewModel.searchQuery)
    }

    var body: some View {
        VStack(spacing: 8) {
            headerRow
            PanelSearchField(
                placeholder: L10n.string("clipboard.search_placeholder", language: lang),
                clearHelp: L10n.string("action.clear_search", language: lang),
                text: $viewModel.searchQuery
            )
            .padding(.horizontal, 12)

            if filteredItems.isEmpty {
                emptyState
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                                ClipboardCardView(
                                    item: item,
                                    store: store,
                                    language: lang,
                                    isSelected: index == viewModel.selectedIndex,
                                    quickShortcutNumber: index < 9 ? index + 1 : nil,
                                    onPaste: { plainTextOnly in
                                        onPasteItem(item, plainTextOnly)
                                    },
                                    onTogglePin: {
                                        store.togglePin(id: item.id)
                                    },
                                    onDelete: {
                                        store.delete(id: item.id)
                                    }
                                )
                                .id(item.id)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 12)
                    }
                    .onChange(of: viewModel.selectedIndex) { _, newIndex in
                        let items = filteredItems
                        guard newIndex >= 0, newIndex < items.count else { return }
                        withAnimation(.easeOut(duration: 0.12)) {
                            proxy.scrollTo(items[newIndex].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .padding(.top, 10)
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            Text(L10n.string("clipboard.title", language: lang))
                .font(.system(size: 14.5, weight: .semibold))

            if settings.isRecordingPaused {
                Text(L10n.string("clipboard.paused_badge", language: lang))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.orange.opacity(0.14)))
            }

            Spacer()

            Button(L10n.string("action.clear_all", language: lang)) {
                store.clearUnpinned()
                viewModel.selectedIndex = 0
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(!store.hasUnpinnedItems)
            .help(L10n.string("action.clear_all.help", language: lang))
        }
        .padding(.horizontal, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: viewModel.searchQuery.isEmpty ? "clipboard" : "magnifyingglass")
                .font(.system(size: 28))
                .foregroundStyle(.tertiary)

            Text(
                viewModel.searchQuery.isEmpty
                ? L10n.string("clipboard.empty.title", language: lang)
                : L10n.string("clipboard.search_empty.title", language: lang)
            )
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.secondary)

            Text(
                viewModel.searchQuery.isEmpty
                ? L10n.string("clipboard.empty.subtitle", language: lang)
                : L10n.string("clipboard.search_empty.subtitle", language: lang)
            )
            .font(.system(size: 12))
            .foregroundStyle(.tertiary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
