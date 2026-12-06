import SwiftUI

struct UnclassifiedSidebarRow: View {
    let count: Int
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            Label {
                HStack {
                    Text("À classer")
                        .foregroundStyle(.black)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if count > 0 {
                        Text(count, format: .number)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, SpacingTokens.xs)
                            .background(ColorTokens.accent, in: Capsule())
                    }
                }
            } icon: {
                DSTagGlyph(symbolName: "tray", colorHex: "#E8913A")
            }
            .padding(.horizontal, SpacingTokens.sm)
            .padding(.vertical, SpacingTokens.xs)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? ColorTokens.accent.opacity(0.16) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, SpacingTokens.sm)
        .accessibilityLabel("À classer")
        .accessibilityValue(count == 0 ? "Aucune opération" : "\(count) opérations")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
