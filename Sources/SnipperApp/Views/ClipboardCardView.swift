import AppKit
import SnipperCore
import SwiftUI

struct ClipboardCardView: View {
    let item: ClipboardItem
    let store: ClipboardStore
    let language: AppLanguage
    let isSelected: Bool
    let quickShortcutNumber: Int?
    let onPaste: (Bool) -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            contentColumn
                .frame(maxWidth: .infinity, alignment: .leading)

            actionColumn
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(borderColor, lineWidth: isSelected ? 1.5 : 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            let shiftHeld = NSEvent.modifierFlags.contains(.shift)
            onPaste(shiftHeld)
        }
    }

    @ViewBuilder
    private var contentColumn: some View {
        switch item.kind {
        case .text, .richText:
            VStack(alignment: .leading, spacing: 5) {
                Text(item.previewText(language: language))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    if let badge = item.badgeLabel {
                        badgeView(badge)
                    }
                    if let quickShortcutNumber {
                        Text("⌘\(quickShortcutNumber)")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(.tertiary)
                    }
                    Text(relativeTimestamp)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }

        case .image:
            VStack(alignment: .leading, spacing: 5) {
                if let data = store.loadImageData(for: item),
                   let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 94, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "photo")
                        Text(L10n.string("clipboard.image_unavailable", language: language))
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 6) {
                    if let badge = item.badgeLabel {
                        badgeView(badge)
                    }
                    if let dims = item.dimensionsLabel {
                        Text(dims)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    if let size = item.formattedByteSize {
                        Text("• \(size)")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

        case .fileURL:
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color.accentColor)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.previewText(language: language))
                        .font(.system(size: 12.5, weight: .medium))
                        .lineLimit(2)

                    if let secondary = item.secondaryText {
                        Text(secondary)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    HStack(spacing: 6) {
                        if let badge = item.badgeLabel {
                            badgeView(badge)
                        }
                        Text(relativeTimestamp)
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                }
            }
        }
    }

    private var actionColumn: some View {
        VStack(spacing: 4) {
            Button(action: onTogglePin) {
                Image(systemName: item.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 12))
                    .foregroundStyle(item.isPinned ? Color.accentColor : Color.secondary)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(item.isPinned ? Color.accentColor.opacity(0.14) : Color.primary.opacity(isHovered ? 0.06 : 0))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .opacity(item.isPinned || isHovered || isSelected ? 1 : 0.4)
            .help(L10n.string(item.isPinned ? "action.unpin" : "action.pin", language: language))

            Menu {
                Button(L10n.string("action.paste", language: language)) {
                    onPaste(false)
                }
                if item.kind != .image {
                    Button(L10n.string("action.paste_plain_text", language: language)) {
                        onPaste(true)
                    }
                }
                Divider()
                Button(L10n.string(item.isPinned ? "action.unpin" : "action.pin", language: language)) {
                    onTogglePin()
                }
                Button(L10n.string("action.delete", language: language), role: .destructive) {
                    onDelete()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.primary.opacity(isHovered ? 0.06 : 0))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 26, height: 26)
            .opacity(isHovered || isSelected ? 1 : 0.45)
        }
    }

    private func badgeView(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.primary.opacity(0.08))
            )
    }

    private var cardBackground: Color {
        if isHovered {
            return Color.primary.opacity(0.085)
        }
        return Color.primary.opacity(0.045)
    }

    private var borderColor: Color {
        if isSelected {
            return Color.accentColor.opacity(0.85)
        }
        if item.isPinned {
            return Color.accentColor.opacity(0.28)
        }
        return Color.primary.opacity(0.08)
    }

    private var relativeTimestamp: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = L10n.locale(for: language)
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: item.createdAt, relativeTo: Date())
    }
}
