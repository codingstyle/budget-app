import SwiftUI

struct OperationsSearchField: View {
    @Binding var text: String
    var isFocused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: SpacingTokens.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ColorTokens.secondaryText)
                .accessibilityHidden(true)
            TextField("Rechercher des opérations", text: $text)
                .textFieldStyle(.plain)
                .focused(isFocused)
                .focusEffectDisabled()
            if text.isEmpty == false {
                Button("Effacer", systemImage: "xmark.circle.fill", action: clear)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(ColorTokens.secondaryText)
                    .help("Effacer la recherche")
            }
        }
        .padding(.horizontal, SpacingTokens.md)
        .frame(width: 240)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Rechercher des opérations")
    }

    private func clear() {
        text = ""
    }
}
