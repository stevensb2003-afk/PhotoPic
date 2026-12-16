import SwiftUI

/// Compact, darkroom-native toggle switch (`32 × 18 pt`) replacing oversized system-blue
/// macOS switches so every settings row shares a crisp, right-aligned visual column.
package struct StudioCompactSwitchStyle: ToggleStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    package init() {}

    package func makeBody(configuration: Configuration) -> some View {
        StudioCompactSwitchTrack(
            isOn: configuration.$isOn,
            isEnabled: isEnabled,
            reduceMotion: reduceMotion
        )
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(configuration.isOn ? "Activado" : "Desactivado")
        .accessibilityAction {
            guard isEnabled else { return }
            configuration.isOn.toggle()
        }
    }
}

private struct StudioCompactSwitchTrack: View {
    @Binding var isOn: Bool
    let isEnabled: Bool
    let reduceMotion: Bool
    @State private var isHovered = false

    private let trackWidth: CGFloat = 32
    private let trackHeight: CGFloat = 18
    private let knobSize: CGFloat = 14

    var body: some View {
        Button {
            guard isEnabled else { return }
            withAnimation(AppMotion.resolve(.spring(response: 0.22, dampingFraction: 0.85), reduceMotion: reduceMotion)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(trackFill)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(trackBorder, lineWidth: AppSpacing.hairline)
                    )

                Circle()
                    .fill(isOn ? Color.white : Color(red: 0.77, green: 0.77, blue: 0.80))
                    .frame(width: knobSize, height: knobSize)
                    .shadow(color: Color.black.opacity(0.42), radius: 1.5, x: 0, y: 1)
                    .padding(2)
            }
            .frame(width: trackWidth, height: trackHeight)
            .contentShape(Rectangle().inset(by: -4))
            .opacity(isEnabled ? 1.0 : 0.42)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }

    private var trackFill: Color {
        if isOn {
            return isHovered && isEnabled
                ? AppColors.approveGreen.opacity(0.92)
                : AppColors.approveGreen
        }
        return isHovered && isEnabled
            ? Color(red: 0.21, green: 0.21, blue: 0.23)
            : Color(red: 0.173, green: 0.173, blue: 0.188) // #2C2C30
    }

    private var trackBorder: Color {
        if isOn {
            return AppColors.approveGreen.opacity(0.85)
        }
        return isHovered && isEnabled ? AppColors.borderStrong : Color.white.opacity(0.12)
    }
}

/// Restrained darkroom segmented selector replacing bright Apple System Blue segmented pickers.
package struct StudioSegmentedControl<Option: Hashable>: View {
    package struct Item: Identifiable {
        package let option: Option
        package let title: String
        package var id: Option { option }

        package init(option: Option, title: String) {
            self.option = option
            self.title = title
        }
    }

    let items: [Item]
    @Binding var selection: Option
    let compact: Bool
    let equalWidth: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hoveredOption: Option?

    package init(
        items: [Item],
        selection: Binding<Option>,
        compact: Bool = false,
        equalWidth: Bool = false
    ) {
        self.items = items
        self._selection = selection
        self.compact = compact
        self.equalWidth = equalWidth
    }

    package var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isSelected = selection == item.option
                let isHovered = hoveredOption == item.option
                Button {
                    withAnimation(AppMotion.resolve(AppMotion.quickEaseOut, reduceMotion: reduceMotion)) {
                        selection = item.option
                    }
                } label: {
                    Text(item.title)
                        .font(compact ? AppTypography.captionMedium : Font.system(size: 12.5, weight: .medium))
                        .foregroundStyle(isSelected ? AppColors.textPrimary : (isHovered ? AppColors.textPrimary.opacity(0.88) : AppColors.textSecondary))
                        .lineLimit(1)
                        .padding(.horizontal, compact ? 10 : 12)
                        .padding(.vertical, compact ? 4.5 : 5.5)
                        .frame(maxWidth: equalWidth ? .infinity : nil)
                        .background(
                            RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
                                .fill(isSelected ? AppColors.elevatedSurface : (isHovered ? Color.white.opacity(0.03) : .clear))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: compact ? 5 : 6, style: .continuous)
                                .stroke(isSelected ? Color.white.opacity(0.14) : .clear, lineWidth: AppSpacing.hairline)
                        )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredOption = hovering ? item.option : (hoveredOption == item.option ? nil : hoveredOption)
                }
            }
        }
        .padding(compact ? 2 : 2.5)
        .background(AppColors.stageBackground)
        .clipShape(RoundedRectangle(cornerRadius: compact ? 7 : AppRadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: compact ? 7 : AppRadius.md, style: .continuous)
                .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
        )
    }
}

/// Hairline horizontal divider inside grouped settings cards.
package struct StudioSettingsDivider: View {
    package init() {}

    package var body: some View {
        Rectangle()
            .fill(AppColors.borderSubtle)
            .frame(height: AppSpacing.hairline)
    }
}

/// Flat grouped surface card (`panelSurface` + `borderSubtle`) matching darkroom Settings rhythm.
package struct StudioSettingsCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    package init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.panelSurface)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
        )
    }
}

/// Section header + card wrapper with restrained typography and optional trailing metadata/action.
package struct StudioSettingsSection<Trailing: View, Content: View>: View {
    let title: String
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content

    package init(
        _ title: String,
        @ViewBuilder trailing: @escaping () -> Trailing,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.trailing = trailing
        self.content = content
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack(alignment: .center, spacing: AppSpacing.sm) {
                Text(title)
                    .font(Font.system(size: 13, weight: .semibold))
                    .foregroundStyle(AppColors.textPrimary)
                Spacer()
                trailing()
            }
            .padding(.horizontal, 2)

            content()
        }
    }
}

package extension StudioSettingsSection where Trailing == EmptyView {
    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.init(title, trailing: { EmptyView() }, content: content)
    }
}

/// Standard grouped settings row with title/subtitle on the left and a compact switch flush-right.
package struct StudioSettingsToggleRow: View {
    let title: String
    let subtitle: String?
    @Binding var isOn: Bool
    let isDisabled: Bool
    let subordinate: Bool
    let helpText: String?

    package init(
        title: String,
        subtitle: String? = nil,
        isOn: Binding<Bool>,
        isDisabled: Bool = false,
        subordinate: Bool = false,
        helpText: String? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.isDisabled = isDisabled
        self.subordinate = subordinate
        self.helpText = helpText
    }

    package var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.lg) {
            if subordinate {
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.white.opacity(isDisabled ? 0.06 : 0.14))
                    .frame(width: 2)
                    .padding(.vertical, 2)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTypography.bodyMedium)
                    .foregroundStyle(isDisabled ? AppColors.textTertiary : AppColors.textPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(AppTypography.caption)
                        .foregroundStyle(isDisabled ? AppColors.textTertiary : AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: AppSpacing.md)

            Toggle("", isOn: $isOn)
                .toggleStyle(StudioCompactSwitchStyle())
                .labelsHidden()
                .disabled(isDisabled)
                .accessibilityLabel(title)
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, 11)
        .fixedSize(horizontal: false, vertical: true)
        .opacity(isDisabled ? 0.62 : 1.0)
        .modifier(OptionalHelpModifier(text: helpText))
    }
}

/// Standard grouped settings row with title/subtitle on the left and an arbitrary flush-right control.
package struct StudioSettingsControlRow<Control: View>: View {
    let title: String
    let subtitle: String?
    @ViewBuilder let control: () -> Control

    package init(
        title: String,
        subtitle: String? = nil,
        @ViewBuilder control: @escaping () -> Control
    ) {
        self.title = title
        self.subtitle = subtitle
        self.control = control
    }

    package var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.lg) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppTypography.bodyMedium)
                    .foregroundStyle(AppColors.textPrimary)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: AppSpacing.md)

            control()
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, 11)
    }
}

private struct OptionalHelpModifier: ViewModifier {
    let text: String?
    func body(content: Content) -> some View {
        if let text, !text.isEmpty {
            content.help(text)
        } else {
            content
        }
    }
}
