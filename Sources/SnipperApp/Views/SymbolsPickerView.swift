import SnipperCore
import SwiftUI

struct SymbolsPickerView: View {
    let language: AppLanguage
    @Binding var searchQuery: String
    let onSelect: (String) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 7)

    var body: some View {
        VStack(spacing: 8) {
            PanelSearchField(
                placeholder: L10n.string("symbols.search_placeholder", language: language),
                clearHelp: L10n.string("action.clear_search", language: language),
                text: $searchQuery
            )
            .padding(.horizontal, 12)
            .padding(.top, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        ForEach(PickerCatalog.symbolCategories) { category in
                            Text(category.title(language: language))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.secondary)

                            symbolGrid(category.entries)
                        }
                    } else {
                        let results = PickerCatalog.searchSymbols(query: searchQuery, language: language)
                        if results.isEmpty {
                            Text(L10n.string("symbols.empty", language: language))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 40)
                        } else {
                            symbolGrid(results)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }
        }
    }

    private func symbolGrid(_ entries: [SymbolEntry]) -> some View {
        LazyVGrid(columns: columns, spacing: 5) {
            ForEach(entries) { entry in
                Button {
                    onSelect(entry.symbol)
                } label: {
                    Text(entry.symbol)
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 40, height: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.primary.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help(entry.name(language: language))
            }
        }
    }
}
