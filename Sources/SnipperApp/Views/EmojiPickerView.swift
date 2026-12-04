import SnipperCore
import SwiftUI

struct EmojiPickerView: View {
    @ObservedObject var recents: RecentPickerStore
    let language: AppLanguage
    @Binding var searchQuery: String
    let onSelect: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 8)

    var body: some View {
        VStack(spacing: 8) {
            PanelSearchField(
                placeholder: L10n.string("emoji.search_placeholder", language: language),
                clearHelp: L10n.string("action.clear_search", language: language),
                text: $searchQuery
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        if !recents.recents.isEmpty {
                            sectionHeader(L10n.string("emoji.recents", language: language))
                            emojiGrid(recents.recents.map { EmojiEntry($0, keywords: "") })
                        }

                        ForEach(PickerCatalog.emojiCategories) { category in
                            sectionHeader("\(category.icon) \(category.title(language: language))")
                            emojiGrid(category.entries)
                        }
                    } else {
                        let results = PickerCatalog.searchEmojis(query: searchQuery)
                        if results.isEmpty {
                            Text(L10n.string("emoji.empty", language: language))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        } else {
                            emojiGrid(results)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(.secondary)
    }

    private func emojiGrid(_ entries: [EmojiEntry]) -> some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(entries) { entry in
                Button {
                    onSelect(entry.symbol)
                } label: {
                    Text(entry.symbol)
                        .font(.system(size: 22))
                        .frame(width: 36, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.04))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
