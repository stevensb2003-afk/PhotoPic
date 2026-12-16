import SwiftUI

/// Screen 4: Clean three-section Settings & Device Manager modal sheet.
package struct SettingsContainerSheet: View {
    @Bindable var appState: AppState

    package init(appState: AppState) {
        self.appState = appState
    }

    package var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                Text("Configuración")
                    .font(Font.system(size: 18, weight: .semibold))
                    .foregroundStyle(AppColors.textPrimary)

                StudioSegmentedControl(
                    items: SettingsTab.allCases.map {
                        StudioSegmentedControl.Item(option: $0, title: $0.title)
                    },
                    selection: $appState.settingsTab
                )

                Spacer()

                Button("Listo") {
                    appState.isPresentingSettings = false
                }
                .buttonStyle(StudioButtonStyle(.primaryLight, compact: true))
                .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 22)
            .frame(height: 58)
            .background(AppColors.panelSurface)
            .overlay(
                Rectangle()
                    .frame(height: AppSpacing.hairline)
                    .foregroundStyle(AppColors.borderSubtle),
                alignment: .bottom
            )

            Group {
                switch appState.settingsTab {
                case .devices:
                    DeviceManagerView(viewModel: appState.deviceManagerViewModel)
                case .performance:
                    PerformanceSettingsView(appState: appState)
                case .general:
                    GeneralSettingsView(
                        appState: appState,
                        onChangeRootFolder: { appState.pickAndSetRootFolder() }
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(AppColors.windowCanvas)
        }
        .frame(width: AppSpacing.settingsWidth, height: AppSpacing.settingsHeight)
    }
}
