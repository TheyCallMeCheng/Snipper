import SnipperCore
import SwiftUI

struct KaomojiPickerView: View {
    let language: AppLanguage
    @Binding var searchQuery: String
    let onSelect: (String) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(spacing: 8) {
            PanelSearchField(
                placeholder: L10n.string("kaomoji.search_placeholder", language: language),
                clearHelp: L10n.string("action.clear_search", language: language),
                text: $searchQuery
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ForEach(PickerCatalog.kaomojiCategories) { category in
                            Text(category.title(language: language))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.secondary)

                            kaomojiGrid(category.entries)
                        }
                    } else {
                        let results = PickerCatalog.searchKaomoji(query: searchQuery, language: language)
                        if results.isEmpty {
                            Text(L10n.string("kaomoji.empty", language: language))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        } else {
                            kaomojiGrid(results)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private func kaomojiGrid(_ entries: [KaomojiEntry]) -> some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(entries) { entry in
                Button {
                    onSelect(entry.text)
                } label: {
                    VStack(spacing: 2) {
                        Text(entry.text)
                            .font(.system(size: 13))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Text(entry.label(language: language))
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
