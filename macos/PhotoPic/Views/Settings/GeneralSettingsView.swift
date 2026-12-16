import AppKit
import SwiftUI

/// Settings Tab 3: Cloud Updates, Sessions & Global Root Folder, and compact 2-column Studio Shortcuts.
package struct GeneralSettingsView: View {
    @Bindable var appState: AppState
    let onChangeRootFolder: () -> Void

    package init(appState: AppState, onChangeRootFolder: @escaping () -> Void) {
        self.appState = appState
        self.onChangeRootFolder = onChangeRootFolder
    }

    private struct ShortcutEntry: Identifiable {
        let id: String
        let title: String
        let keys: [String]
    }

    private static let shortcutPairs: [(left: ShortcutEntry, right: ShortcutEntry)] = [
        (
            ShortcutEntry(id: "nav", title: "Navegar cola pendiente", keys: ["↑", "↓"]),
            ShortcutEntry(id: "approve", title: "Aprobar foto (Para_Edicion/)", keys: ["→"])
        ),
        (
            ShortcutEntry(id: "archive", title: "Archivar foto (Archivadas/)", keys: ["←"]),
            ShortcutEntry(id: "undo", title: "Deshacer última clasificación", keys: ["⌘Z"])
        ),
        (
            ShortcutEntry(id: "zoom", title: "Zoom 1:1 píxel real", keys: ["Espacio"]),
            ShortcutEntry(id: "loupe", title: "Lupa 1:1 instantánea", keys: ["Clic + Arrastrar"])
        ),
        (
            ShortcutEntry(id: "rotate", title: "Rotar foto 90° en vista previa", keys: ["Shift"]),
            ShortcutEntry(id: "import", title: "Importar carpeta a sesión", keys: ["⌘I"])
        ),
    ]

    package var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                CloudUpdateSettingsCard(appState: appState)
                sessionsAndStorageSection
                shortcutsSummarySection
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }

    private var sessionsAndStorageSection: some View {
        StudioSettingsSection("Sesiones y almacenamiento") {
            StudioSettingsCard {
                StudioSettingsToggleRow(
                    title: "Auto-iniciar temporizador con la primera foto",
                    subtitle: "Arranca el reloj usando la hora de la primera captura en vivo.",
                    isOn: Binding(
                        get: { appState.performancePrefs.autoStartSessionTimerOnFirstShot },
                        set: { enabled in
                            var updated = appState.performancePrefs
                            updated.autoStartSessionTimerOnFirstShot = enabled
                            appState.updatePerformancePreferences(updated)
                        }
                    )
                )

                StudioSettingsDivider()

                VStack(alignment: .leading, spacing: 6) {
                    Text("Carpeta raíz global")
                        .font(Font.system(size: 12, weight: .medium))
                        .foregroundStyle(AppColors.textSecondary)

                    HStack(spacing: AppSpacing.sm) {
                        Text(appState.rootFolderURL?.path ?? "Sin carpeta configurada")
                            .font(AppTypography.monoPath)
                            .foregroundStyle(AppColors.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColors.stageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous)
                                    .stroke(AppColors.borderSubtle, lineWidth: AppSpacing.hairline)
                            )

                        if let rootFolderURL = appState.rootFolderURL {
                            Button("Finder") {
                                NSWorkspace.shared.activateFileViewerSelecting([rootFolderURL])
                            }
                            .buttonStyle(StudioButtonStyle(.secondaryDark, compact: true))
                        }

                        Button("Cambiar…", action: onChangeRootFolder)
                            .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
                    }
                }
                .padding(.horizontal, AppSpacing.lg)
                .padding(.vertical, 11)
            }
        }
    }

    private var shortcutsSummarySection: some View {
        StudioSettingsSection("Atajos de teclado y gestos") {
            Text("\(Self.shortcutPairs.count * 2) atajos")
                .font(AppTypography.monoCaption)
                .foregroundStyle(AppColors.textTertiary)
        } content: {
            StudioSettingsCard {
                ForEach(Array(Self.shortcutPairs.enumerated()), id: \.offset) { index, pair in
                    if index > 0 {
                        StudioSettingsDivider()
                    }
                    HStack(spacing: 0) {
                        shortcutCell(pair.left)
                        Rectangle()
                            .fill(AppColors.borderSubtle)
                            .frame(width: AppSpacing.hairline)
                        shortcutCell(pair.right)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func shortcutCell(_ entry: ShortcutEntry) -> some View {
        HStack(spacing: AppSpacing.sm) {
            Text(entry.title)
                .font(Font.system(size: 12, weight: .regular))
                .foregroundStyle(AppColors.textSecondary)
                .lineLimit(1)
            Spacer(minLength: AppSpacing.xs)
            HStack(spacing: AppSpacing.xxs) {
                ForEach(entry.keys, id: \.self) { key in
                    KeycapBadge(key)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity)
    }
}
