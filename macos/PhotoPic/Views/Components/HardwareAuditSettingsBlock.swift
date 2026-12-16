import SwiftUI

/// Shared hardware audit telemetry, 3-column tier selector, and right-aligned AI switches
/// reused by both Settings -> Rendimiento e IA and the Guided Setup Wizard.
package struct HardwareAuditSettingsBlock: View {
    let report: HardwareAuditReport
    let preferences: PerformancePreferences
    let compact: Bool
    let embeddedInCard: Bool
    let onSelectTier: @MainActor (PerformanceTier) -> Void
    let onToggleAutoTag: @MainActor (Bool) -> Void
    let onTogglePoses: @MainActor (Bool) -> Void
    let onReAudit: (@MainActor () -> Void)?

    package init(
        report: HardwareAuditReport,
        preferences: PerformancePreferences,
        compact: Bool = false,
        embeddedInCard: Bool = false,
        onSelectTier: @escaping @MainActor (PerformanceTier) -> Void,
        onToggleAutoTag: @escaping @MainActor (Bool) -> Void,
        onTogglePoses: @escaping @MainActor (Bool) -> Void,
        onReAudit: (@MainActor () -> Void)? = nil
    ) {
        self.report = report
        self.preferences = preferences
        self.compact = compact
        self.embeddedInCard = embeddedInCard
        self.onSelectTier = onSelectTier
        self.onToggleAutoTag = onToggleAutoTag
        self.onTogglePoses = onTogglePoses
        self.onReAudit = onReAudit
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: compact ? AppSpacing.lg : AppSpacing.xl) {
            hardwareSummarySection
            performanceAndAISection
        }
    }

    // MARK: - Section 1: Unified 4-Column Hardware Strip

    private var hardwareSummarySection: some View {
        StudioSettingsSection("Equipo detectado") {
            if let onReAudit {
                Button(action: onReAudit) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise")
                            .font(Font.system(size: 11, weight: .medium))
                        Text("Re-auditar hardware")
                            .font(AppTypography.captionMedium)
                    }
                    .foregroundStyle(AppColors.textSecondary)
                }
                .buttonStyle(.plain)
            }
        } content: {
            let gpuRepeatsCPU = report.gpuName.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(report.cpuBrand.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame
            let gpuValue = report.hasMetalGPU
                ? (gpuRepeatsCPU ? "Activa" : report.gpuName)
                : "Solo CPU"

            HStack(spacing: 0) {
                hardwareColumn(
                    label: "CHIP",
                    dotColor: nil,
                    value: report.cpuBrand,
                    detail: report.architectureLabel
                )
                verticalDivider
                hardwareColumn(
                    label: "NEURAL ENGINE",
                    dotColor: report.hasAppleNeuralEngine ? AppColors.approveGreen : AppColors.warningAmber,
                    value: report.hasAppleNeuralEngine ? "Activo" : "Sin ANE físico",
                    detail: report.hasAppleNeuralEngine ? "Procesamiento local" : "Ejecuta en CPU / GPU"
                )
                verticalDivider
                hardwareColumn(
                    label: "MEMORIA Y CPU",
                    dotColor: nil,
                    value: "\(report.physicalMemoryGB) GB · \(report.activeCores) núcleos",
                    detail: report.physicalMemoryGB >= 12 ? "Cola RAW + IA" : "Perfil ligero / equil."
                )
                verticalDivider
                hardwareColumn(
                    label: "GPU METAL",
                    dotColor: report.hasMetalGPU ? AppColors.approveGreen : AppColors.warningAmber,
                    value: gpuValue,
                    detail: report.hasMetalGPU ? "Revelado CIRAWFilter" : "Respaldo CPU"
                )
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(embeddedInCard ? AppColors.stageBackground : AppColors.panelSurface)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                    .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
            )
        }
    }

    private func hardwareColumn(
        label: String,
        dotColor: Color?,
        value: String,
        detail: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                if let dotColor {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6, height: 6)
                }
                Text(label)
                    .font(Font.system(size: 10, weight: .semibold))
                    .tracking(0.4)
                    .foregroundStyle(AppColors.textTertiary)
                    .lineLimit(1)
            }
            Text(value)
                .font(Font.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(AppColors.textPrimary)
                .lineLimit(1)
            Text(detail)
                .font(Font.system(size: 11, weight: .regular))
                .foregroundStyle(AppColors.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var verticalDivider: some View {
        Rectangle()
            .fill(AppColors.borderSubtle)
            .frame(width: AppSpacing.hairline)
    }

    // MARK: - Section 2: 3-Column Tier Selector + Integrated Right-Aligned AI Switches

    private var performanceAndAISection: some View {
        StudioSettingsSection("Motor de rendimiento e IA") {
            VStack(alignment: .leading, spacing: 0) {
                tierSelectorRow
                    .padding(14)

                StudioSettingsDivider()

                StudioSettingsToggleRow(
                    title: "Auto-etiquetado IA de caras y personas al capturar",
                    subtitle: "Clasifica automáticamente personas, ojos cerrados y encuadre mientras disparás.",
                    isOn: Binding(
                        get: { preferences.enableVisionAutoTagging },
                        set: { onToggleAutoTag($0) }
                    )
                )

                StudioSettingsDivider()

                StudioSettingsToggleRow(
                    title: "Incluir detección corporal de poses (19 puntos)",
                    subtitle: "Analiza postura y cuerpo completo. Desactivalo si priorizás menor uso de GPU.",
                    isOn: Binding(
                        get: { preferences.detectBodyPoses },
                        set: { onTogglePoses($0) }
                    ),
                    isDisabled: !preferences.enableVisionAutoTagging,
                    subordinate: true
                )

                StudioSettingsDivider()

                HStack(alignment: .center, spacing: AppSpacing.sm) {
                    Circle()
                        .fill(AppColors.approveGreen)
                        .frame(width: 6, height: 6)
                    Text(report.recommendationReason)
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.02))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(embeddedInCard ? AppColors.stageBackground : AppColors.panelSurface)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous)
                    .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
            )
        }
    }

    private var tierSelectorRow: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(PerformanceTier.allCases, id: \.self) { tier in
                tierCard(tier)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tierCard(_ tier: PerformanceTier) -> some View {
        let isSelected = preferences.tier == tier
        let isRecommended = report.recommendedTier == tier

        return Button {
            onSelectTier(tier)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .stroke(
                                isSelected ? AppColors.approveGreen : AppColors.textTertiary,
                                lineWidth: 1.5
                            )
                            .frame(width: 14, height: 14)
                        if isSelected {
                            Circle()
                                .fill(AppColors.approveGreen)
                                .frame(width: 14, height: 14)
                            Circle()
                                .fill(AppColors.stageBackground)
                                .frame(width: 5, height: 5)
                        }
                    }

                    Text(tier.compactTitle)
                        .font(Font.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppColors.textPrimary)
                        .lineLimit(1)
                }

                Text(tier.compactSubtitle)
                    .font(Font.system(size: 11, weight: .regular))
                    .foregroundStyle(AppColors.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                if isRecommended {
                    Spacer(minLength: 4)
                    HStack(spacing: 5) {
                        Circle()
                            .fill(AppColors.approveGreen)
                            .frame(width: 5.5, height: 5.5)
                        Text("Recomendado para tu equipo")
                            .font(Font.system(size: 10.5, weight: .medium))
                            .foregroundStyle(AppColors.approveGreen)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(isSelected ? AppColors.elevatedSurface : AppColors.stageBackground)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                    .stroke(
                        isSelected ? AppColors.approveGreen.opacity(0.58) : AppColors.borderSubtle,
                        lineWidth: AppSpacing.hairline
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
