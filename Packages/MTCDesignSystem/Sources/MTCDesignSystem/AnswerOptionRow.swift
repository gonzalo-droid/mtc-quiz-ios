import SwiftUI

public struct AnswerOptionRow: View {
    private let option: AnswerOption
    private let onTap: () -> Void

    public init(option: AnswerOption, onTap: @escaping () -> Void) {
        self.option = option
        self.onTap = onTap
    }

    public var body: some View {
        // Not `.disabled`: a disabled button greys its label, which left the revealed answer's
        // text faint on top of its green fill. A locked row just ignores taps.
        Button {
            if !isLocked { onTap() }
        } label: {
            HStack(spacing: 12) {
                Text(option.letter)
                    .font(MTCTypography.caption)
                    .foregroundStyle(option.state == .selected ? MTCColor.onPrimary : Color.primary)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(option.state == .selected ? MTCColor.primary : Color.primary.opacity(0.08)))

                Text(option.text)
                    .font(MTCTypography.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let icon {
                    Image(systemName: icon)
                        .foregroundStyle(iconColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(12)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(borderColor, lineWidth: option.state == .unselected ? 1 : 2)
            )
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!isLocked)
        .accessibilityAddTraits(option.state == .selected ? .isSelected : [])
    }

    private var isLocked: Bool {
        option.state != .unselected && option.state != .selected
    }

    private var icon: String? {
        switch option.state {
        case .revealedCorrect, .correctAnswerHint: return "checkmark.circle.fill"
        case .revealedIncorrect: return "xmark.circle.fill"
        case .unselected, .selected: return nil
        }
    }

    private var iconColor: Color {
        switch option.state {
        case .revealedCorrect, .correctAnswerHint: return MTCColor.correct
        case .revealedIncorrect: return MTCColor.incorrect
        case .unselected, .selected: return .clear
        }
    }

    /// Selected/correct/incorrect used to differ from `.unselected` only by a faint tint
    /// (0.15 opacity), which all but disappeared in dark mode because `MTCColor.primary`'s dark
    /// value and the dark `tertiarySystemBackground` it sits on are both light, low-contrast
    /// colors. A colored border (below) now carries the distinction in both themes; the fill just
    /// reinforces it, so it can afford to be a bit stronger without hurting text legibility.
    private var backgroundColor: Color {
        switch option.state {
        case .unselected: return Color(.tertiarySystemBackground)
        case .selected: return MTCColor.primary.opacity(0.22)
        case .revealedCorrect, .correctAnswerHint: return MTCColor.correct.opacity(0.16)
        case .revealedIncorrect: return MTCColor.incorrect.opacity(0.16)
        }
    }

    private var borderColor: Color {
        switch option.state {
        // A hairline so an untouched option still reads as something to tap.
        case .unselected: return Color(.separator)
        case .selected: return MTCColor.primary
        case .revealedCorrect, .correctAnswerHint: return MTCColor.correct
        case .revealedIncorrect: return MTCColor.incorrect
        }
    }
}

#Preview("Todos los estados") {
    VStack(spacing: 8) {
        AnswerOptionRow(option: AnswerOption(letter: "A", text: "Sin seleccionar", state: .unselected), onTap: {})
        AnswerOptionRow(option: AnswerOption(letter: "B", text: "Seleccionada", state: .selected), onTap: {})
        AnswerOptionRow(option: AnswerOption(letter: "C", text: "Correcta elegida", state: .revealedCorrect), onTap: {})
        AnswerOptionRow(option: AnswerOption(letter: "D", text: "Incorrecta elegida", state: .revealedIncorrect), onTap: {})
        AnswerOptionRow(option: AnswerOption(letter: "A", text: "Pista: era esta", state: .correctAnswerHint), onTap: {})
    }
    .padding()
}
