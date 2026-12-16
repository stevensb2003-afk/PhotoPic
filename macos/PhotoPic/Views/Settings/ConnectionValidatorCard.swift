import AppKit
import SwiftUI

/// Interactive 3-stage USB connection validator, conflict checker, and collapsible
/// 6-brand setup guide inside Settings -> Dispositivos.
package struct ConnectionValidatorCard: View {
    @Bindable var viewModel: DeviceManagerViewModel
    @State private var selectedGuide: DeviceBrandGuide = .canonNikon
    @State private var hasInitializedGuide = false
    @State private var isBrandGuideExpanded = true
    @State private var userToggledGuide = false
    @State private var didCopyDiagnostics = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    package init(viewModel: DeviceManagerViewModel) {
        self.viewModel = viewModel
    }

    private var report: ConnectionValidationReport {
        viewModel.validationReport
    }

    private var hasHealthyLiveDevice: Bool {
        viewModel.connectedDevices.contains { $0.status.isLiveSessionOpen }
            && !report.hasUnmountedHardware
            && !report.ptpLockedByMacOS
            && report.conflictingApps.isEmpty
    }

    package var body: some View {
        StudioSettingsCard {
            VStack(alignment: .leading, spacing: 12) {
                headerSection
                stagesRow
                alertsSection
                brandGuideDisclosure
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, 14)
        }
        .onAppear {
            if !hasInitializedGuide {
                selectedGuide = report.recommendedGuide
                isBrandGuideExpanded = !hasHealthyLiveDevice
                hasInitializedGuide = true
            }
        }
        .onChange(of: report.recommendedGuide) { _, newGuide in
            selectedGuide = newGuide
        }
        .onChange(of: hasHealthyLiveDevice) { _, healthy in
            guard !userToggledGuide else { return }
            withAnimation(AppMotion.resolve(AppMotion.quickEaseOut, reduceMotion: reduceMotion)) {
                isBrandGuideExpanded = !healthy
            }
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: AppSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Diagnóstico USB")
                    .font(Font.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
                Text(report.subheadline)
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: AppSpacing.sm)

            if report.ptpLockedByMacOS, let targetFP = viewModel.connectedDevices.first?.fingerprint {
                Button("Liberar macOS") {
                    viewModel.releaseMacOSLock(for: targetFP)
                }
                .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            }

            Button(didCopyDiagnostics ? "Copiado ✓" : "Copiar") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(report.diagnosticSummaryText, forType: .string)
                didCopyDiagnostics = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    didCopyDiagnostics = false
                }
            }
            .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))

            Button("Probar USB") {
                Task { await viewModel.runDiagnosticProbe() }
            }
            .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
        }
    }

    private var stagesRow: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(report.stages.enumerated()), id: \.element.title) { index, stage in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        stageBadge(index: index + 1, stage: stage)
                        Text(cleanStageTitle(stage.title))
                            .font(Font.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(AppColors.textPrimary)
                            .lineLimit(1)
                    }
                    Text(stage.detail)
                        .font(Font.system(size: 11, weight: .regular))
                        .foregroundStyle(AppColors.textTertiary)
                        .lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(AppColors.stageBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                        .stroke(borderColor(for: stage), lineWidth: AppSpacing.hairline)
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func stageBadge(index: Int, stage: ValidationStageResult) -> some View {
        if stage.passed {
            Image(systemName: "checkmark.circle.fill")
                .font(Font.system(size: 14))
                .foregroundStyle(AppColors.approveGreen)
        } else if stage.warning {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(Font.system(size: 13))
                .foregroundStyle(AppColors.warningAmber)
        } else {
            Text("\(index)")
                .font(Font.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(AppColors.textSecondary)
                .frame(width: 16, height: 16)
                .overlay(
                    Circle()
                        .stroke(AppColors.borderStrong, lineWidth: AppSpacing.hairline)
                )
        }
    }

    private func cleanStageTitle(_ raw: String) -> String {
        // Strip leading "1. ", "2. ", "3. " because the numbered circle badge already conveys order.
        if let dotRange = raw.range(of: ". "), raw.distance(from: raw.startIndex, to: dotRange.lowerBound) <= 2 {
            return String(raw[dotRange.upperBound...])
        }
        return raw
    }

    @ViewBuilder
    private var alertsSection: some View {
        if report.hasUnmountedHardware {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.warningAmber)
                Text("Tu Mac detectó hardware fotográfico conectado al cable USB, pero el dispositivo está en 'Solo carga' / Mass Storage o sin permiso PTP. Seguí la guía de abajo y tocá Probar USB.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(AppSpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.warningAmberTint)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
        }

        if !report.conflictingApps.isEmpty {
            HStack(alignment: .top, spacing: AppSpacing.sm) {
                Image(systemName: "app.badge.checkmark")
                    .foregroundStyle(AppColors.warningAmber)
                Text("Apps abiertas compitiendo por el puerto USB: \(report.conflictingApps.joined(separator: ", ")). Ciérralas si tu cámara no responde.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(AppSpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColors.warningAmberTint)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
        }
    }

    private var brandGuideDisclosure: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                userToggledGuide = true
                withAnimation(AppMotion.resolve(AppMotion.quickEaseOut, reduceMotion: reduceMotion)) {
                    isBrandGuideExpanded.toggle()
                }
            } label: {
                HStack(spacing: 6) {
                    Text("Guía rápida por marca")
                        .font(Font.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(AppColors.textSecondary)
                    Text("· \(selectedGuide.compactTitle)")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textTertiary)
                    Spacer()
                    Image(systemName: isBrandGuideExpanded ? "chevron.up" : "chevron.down")
                        .font(Font.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(AppColors.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isBrandGuideExpanded {
                StudioSegmentedControl(
                    items: DeviceBrandGuide.displayOrder.map {
                        StudioSegmentedControl.Item(option: $0, title: $0.compactTitle)
                    },
                    selection: $selectedGuide,
                    compact: true,
                    equalWidth: true
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(selectedGuide.title) · \(selectedGuide.menuPathSummary)")
                        .font(Font.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Circle()
                            .fill(AppColors.warningAmber)
                            .frame(width: 6, height: 6)
                        Text(selectedGuide.modesToAvoid)
                            .font(Font.system(size: 11, weight: .medium))
                            .foregroundStyle(AppColors.warningAmber)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(selectedGuide.checklistSteps, id: \.self) { step in
                            Text(step)
                                .font(AppTypography.caption)
                                .foregroundStyle(AppColors.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text("RAW: \(selectedGuide.rawTip)")
                            .font(AppTypography.caption)
                            .foregroundStyle(AppColors.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColors.stageBackground)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                        .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
                )
            }
        }
    }

    private func borderColor(for stage: ValidationStageResult) -> Color {
        if stage.passed { return AppColors.approveGreen.opacity(0.35) }
        return stage.warning ? AppColors.warningAmber.opacity(0.45) : AppColors.borderSubtle
    }
}
