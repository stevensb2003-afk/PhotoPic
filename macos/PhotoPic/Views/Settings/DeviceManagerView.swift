import SwiftUI

/// Settings Tab 1: Plug & Play USB device manager (live USB list + saved profiles + USB diagnostic validator).
package struct DeviceManagerView: View {
    @Bindable var viewModel: DeviceManagerViewModel

    package init(viewModel: DeviceManagerViewModel) {
        self.viewModel = viewModel
    }

    package var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                liveUsbSection
                savedDevicesSection
                ConnectionValidatorCard(viewModel: viewModel)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }

    private var liveUsbSection: some View {
        let count = viewModel.connectedDevices.count
        return StudioSettingsSection("Conectados por USB") {
            Text("\(count) \(count == 1 ? "activo" : "activos")")
                .font(AppTypography.monoCaption)
                .foregroundStyle(AppColors.textTertiary)
        } content: {
            if viewModel.connectedDevices.isEmpty {
                StudioSettingsCard {
                    HStack(spacing: AppSpacing.md) {
                        Image(systemName: "cable.connector.slash")
                            .font(Font.system(size: 14, weight: .medium))
                            .foregroundStyle(AppColors.textTertiary)
                            .frame(width: 30, height: 30)
                            .background(AppColors.elevatedSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ningún dispositivo conectado ahora mismo")
                                .font(Font.system(size: 12.5, weight: .medium))
                                .foregroundStyle(AppColors.textPrimary)
                            Text("Conectá una cámara DSLR/Mirrorless, iPhone o Android en modo PTP por cable USB.")
                                .font(AppTypography.caption)
                                .foregroundStyle(AppColors.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, AppSpacing.lg)
                    .padding(.vertical, 11)
                }
            } else {
                StudioSettingsCard {
                    ForEach(Array(viewModel.connectedDevices.enumerated()), id: \.element.id) { index, device in
                        if index > 0 {
                            StudioSettingsDivider()
                        }
                        liveUsbRow(device)
                    }
                }
            }
        }
    }

    private func liveUsbRow(_ device: ConnectedDeviceState) -> some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: device.category.sfSymbolName)
                .font(Font.system(size: 15, weight: .medium))
                .foregroundStyle(device.status.isLiveSessionOpen ? AppColors.approveGreen : AppColors.textSecondary)
                .frame(width: 32, height: 32)
                .background(AppColors.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous)
                        .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: AppSpacing.xs) {
                    Text(device.alias)
                        .font(AppTypography.bodyMedium)
                        .foregroundStyle(AppColors.textPrimary)
                    if let battery = device.batteryLevel {
                        Text("· \(battery)%")
                            .font(AppTypography.monoMicro)
                            .foregroundStyle(AppColors.textTertiary)
                    }
                }
                Text("\(device.category.displayTitle) · \(device.status.label)")
                    .font(AppTypography.caption)
                    .foregroundStyle(AppColors.textSecondary)
            }

            Spacer(minLength: AppSpacing.md)

            if device.status == .busyByMacOS {
                Button("Liberar macOS") {
                    viewModel.releaseMacOSLock(for: device.fingerprint)
                }
                .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            } else if device.status == .androidPermissionRequired {
                Button(device.isKnownDevice ? "Reintentar PTP" : "Verificar y Guardar") {
                    if device.isKnownDevice {
                        viewModel.connect(fingerprint: device.fingerprint)
                    } else {
                        viewModel.connectAndSave(fingerprint: device.fingerprint)
                    }
                }
                .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            } else if device.status.isLiveSessionOpen {
                Button("Desconectar") {
                    viewModel.disconnect(fingerprint: device.fingerprint)
                }
                .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
            } else if !device.isKnownDevice {
                Button("Conectar y Guardar") {
                    viewModel.connectAndSave(fingerprint: device.fingerprint)
                }
                .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
            } else {
                Button("Conectar") {
                    viewModel.connect(fingerprint: device.fingerprint)
                }
                .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, 11)
    }

    private var savedDevicesSection: some View {
        let count = viewModel.savedDevices.count
        return StudioSettingsSection("Dispositivos guardados") {
            Text("\(count) \(count == 1 ? "guardado" : "guardados")")
                .font(AppTypography.monoCaption)
                .foregroundStyle(AppColors.textTertiary)
        } content: {
            if viewModel.savedDevices.isEmpty {
                StudioSettingsCard {
                    Text("Cuando conectes y guardes una cámara o teléfono por primera vez, aparecerá aquí con su alias y preferencias automáticas.")
                        .font(AppTypography.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        .padding(.horizontal, AppSpacing.lg)
                        .padding(.vertical, 12)
                }
            } else {
                VStack(spacing: AppSpacing.sm) {
                    ForEach(viewModel.savedDevices) { saved in
                        SavedDeviceRowView(
                            device: saved,
                            liveState: viewModel.liveState(for: saved),
                            aliasDraft: Binding(
                                get: { viewModel.aliasBinding(for: saved) },
                                set: { viewModel.setAliasDraft($0, for: saved.fingerprint) }
                            ),
                            onCommitAlias: { viewModel.commitAlias(for: saved.fingerprint) },
                            onToggleAutoConnect: { viewModel.setAutoConnect(fingerprint: saved.fingerprint, enabled: $0) },
                            onToggleKeepOriginals: { viewModel.setKeepOriginals(fingerprint: saved.fingerprint, enabled: $0) },
                            onToggleAllowJpg: { viewModel.setAllowJpgWhenNoRaw(fingerprint: saved.fingerprint, enabled: $0) },
                            onReleaseMacOSLock: { viewModel.releaseMacOSLock(for: saved.fingerprint) },
                            onRetryConnection: { viewModel.connect(fingerprint: saved.fingerprint) },
                            onForget: { viewModel.forget(fingerprint: saved.fingerprint) }
                        )
                    }
                }
            }
        }
    }
}
