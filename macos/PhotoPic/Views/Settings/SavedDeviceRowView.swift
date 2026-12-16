import SwiftUI

/// Profile configuration card for a remembered camera or smartphone.
package struct SavedDeviceRowView: View {
    let device: KnownDevice
    let liveState: ConnectedDeviceState?
    @Binding var aliasDraft: String
    let onCommitAlias: () -> Void
    let onToggleAutoConnect: @MainActor (Bool) -> Void
    let onToggleKeepOriginals: @MainActor (Bool) -> Void
    let onToggleAllowJpg: @MainActor (Bool) -> Void
    let onReleaseMacOSLock: () -> Void
    let onRetryConnection: () -> Void
    let onForget: () -> Void

    @State private var isEditingAlias = false
    @FocusState private var aliasFieldFocused: Bool

    package init(
        device: KnownDevice,
        liveState: ConnectedDeviceState?,
        aliasDraft: Binding<String>,
        onCommitAlias: @escaping () -> Void,
        onToggleAutoConnect: @escaping @MainActor (Bool) -> Void,
        onToggleKeepOriginals: @escaping @MainActor (Bool) -> Void,
        onToggleAllowJpg: @escaping @MainActor (Bool) -> Void,
        onReleaseMacOSLock: @escaping () -> Void,
        onRetryConnection: @escaping () -> Void = {},
        onForget: @escaping () -> Void
    ) {
        self.device = device
        self.liveState = liveState
        self._aliasDraft = aliasDraft
        self.onCommitAlias = onCommitAlias
        self.onToggleAutoConnect = onToggleAutoConnect
        self.onToggleKeepOriginals = onToggleKeepOriginals
        self.onToggleAllowJpg = onToggleAllowJpg
        self.onReleaseMacOSLock = onReleaseMacOSLock
        self.onRetryConnection = onRetryConnection
        self.onForget = onForget
    }

    package var body: some View {
        StudioSettingsCard {
            headerRow

            StudioSettingsDivider()

            StudioSettingsToggleRow(
                title: "Auto-conectar al detectar por USB",
                isOn: Binding(get: { device.autoConnectOnPlug }, set: { onToggleAutoConnect($0) }),
                helpText: "Abrir conexión automáticamente al conectar el cable USB"
            )

            StudioSettingsDivider()

            StudioSettingsControlRow(
                title: "Destino al disparar",
                subtitle: device.keepOriginalsOnDevice
                    ? "Ingresa a PhotoPic y conserva respaldo en la tarjeta SD."
                    : "Envía cada foto directo a PhotoPic sin guardar copia en cámara."
            ) {
                StudioSegmentedControl(
                    items: [
                        StudioSegmentedControl.Item(option: true, title: "Compu + SD"),
                        StudioSegmentedControl.Item(option: false, title: "Solo Compu"),
                    ],
                    selection: Binding(get: { device.keepOriginalsOnDevice }, set: { onToggleKeepOriginals($0) }),
                    compact: true
                )
            }

            StudioSettingsDivider()

            StudioSettingsToggleRow(
                title: "Permitir filtrar JPG/HEIC si no hay RAW/DNG",
                isOn: Binding(get: { device.allowJpgWhenNoRaw }, set: { onToggleAllowJpg($0) }),
                helpText: "Permite que fotos comprimidas de teléfonos o cámaras en solo JPG aparezcan en la cola de Filtrar"
            )

            liveDiagnosticNotice
        }
    }

    private var headerRow: some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: device.category.sfSymbolName)
                .font(Font.system(size: 16, weight: .medium))
                .foregroundStyle(statusColor)
                .frame(width: 34, height: 34)
                .background(AppColors.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                        .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
                )

            VStack(alignment: .leading, spacing: 3) {
                if isEditingAlias {
                    HStack(spacing: AppSpacing.xs) {
                        TextField("Alias del dispositivo", text: $aliasDraft)
                            .textFieldStyle(.plain)
                            .font(Font.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(AppColors.textPrimary)
                            .focused($aliasFieldFocused)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(AppColors.stageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous)
                                    .stroke(AppColors.borderFocus, lineWidth: AppSpacing.hairline)
                            )
                            .frame(maxWidth: 240)
                            .onSubmit {
                                commitAndCloseEditor()
                            }
                            .onExitCommand {
                                aliasDraft = device.alias
                                isEditingAlias = false
                            }

                        Button("Guardar") {
                            commitAndCloseEditor()
                        }
                        .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))

                        Button("Cancelar") {
                            aliasDraft = device.alias
                            isEditingAlias = false
                        }
                        .buttonStyle(StudioButtonStyle(.ghost, compact: true))
                    }
                } else {
                    HStack(spacing: 6) {
                        Text(device.alias)
                            .font(Font.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(AppColors.textPrimary)
                            .lineLimit(1)

                        Button {
                            aliasDraft = device.alias
                            isEditingAlias = true
                            DispatchQueue.main.async {
                                aliasFieldFocused = true
                            }
                        } label: {
                            Image(systemName: "pencil")
                                .font(Font.system(size: 11, weight: .medium))
                                .foregroundStyle(AppColors.textTertiary)
                                .padding(3)
                        }
                        .buttonStyle(.plain)
                        .help("Renombrar dispositivo")
                        .accessibilityLabel("Renombrar \(device.alias)")
                    }
                }

                HStack(spacing: 6) {
                    PulsingStatusDot(
                        color: statusColor,
                        isActive: liveState?.status.isLiveSessionOpen == true || liveState?.status.isIndexingCatalog == true
                    )
                    Text("\(effectiveStatus.label)  ·  \(device.category.displayTitle)")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textTertiary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: AppSpacing.md)

            if !isEditingAlias {
                Button("Olvidar", role: .destructive, action: onForget)
                    .buttonStyle(StudioButtonStyle(.ghost, compact: true))
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var liveDiagnosticNotice: some View {
        if liveState?.status == .busyByMacOS {
            StudioSettingsDivider()
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.warningAmber)
                Text("macOS (Fotos / PTPCamera) tiene bloqueada la cámara.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                Spacer()
                Button("Liberar macOS", action: onReleaseMacOSLock)
                    .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, 10)
            .background(AppColors.warningAmberTint)
        } else if liveState?.status == .androidPermissionRequired {
            StudioSettingsDivider()
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "iphone.and.arrow.right.inward")
                    .foregroundStyle(AppColors.warningAmber)
                Text("En tu Android cambiá 'Solo carga' a 'Transferir imágenes (PTP)' y tocá 'Permitir'.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                Spacer()
                Button("Reintentar", action: onRetryConnection)
                    .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, 10)
            .background(AppColors.warningAmberTint)
        } else if case .error = liveState?.status {
            StudioSettingsDivider()
            HStack(spacing: AppSpacing.sm) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.archiveRed)
                Text("No se pudo completar el enlace PTP.")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
                Spacer()
                Button("Liberar macOS", action: onReleaseMacOSLock)
                    .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
                Button("Reintentar", action: onRetryConnection)
                    .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
            }
            .padding(.horizontal, AppSpacing.lg)
            .padding(.vertical, 10)
            .background(AppColors.archiveRed.opacity(0.12))
        }
    }

    private func commitAndCloseEditor() {
        onCommitAlias()
        isEditingAlias = false
    }

    private var effectiveStatus: DeviceConnectionStatus {
        liveState?.status ?? .disconnected(lastSeen: device.lastConnectedAt)
    }

    private var statusColor: Color {
        switch effectiveStatus {
        case .connectedReady: return AppColors.approveGreen
        case .indexingCatalog: return AppColors.infoBlue
        case .capturing, .connecting, .androidPermissionRequired: return AppColors.warningAmber
        case .busyByMacOS, .accessRestrictedLocked, .error: return AppColors.archiveRed
        default: return AppColors.textTertiary
        }
    }
}
