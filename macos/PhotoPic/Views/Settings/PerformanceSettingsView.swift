import SwiftUI

/// Settings Tab 2: Dedicated Hardware Audit, Performance Tiers, and AI feature switches.
package struct PerformanceSettingsView: View {
    @Bindable var appState: AppState

    package init(appState: AppState) {
        self.appState = appState
    }

    package var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.lg) {
                HardwareAuditSettingsBlock(
                    report: appState.hardwareAudit,
                    preferences: appState.performancePrefs,
                    compact: true,
                    onSelectTier: { tier in appState.selectPerformanceTier(tier) },
                    onToggleAutoTag: { enabled in
                        var updated = appState.performancePrefs
                        updated.enableVisionAutoTagging = enabled
                        if !enabled { updated.detectBodyPoses = false }
                        appState.updatePerformancePreferences(updated)
                    },
                    onTogglePoses: { enabled in
                        var updated = appState.performancePrefs
                        updated.detectBodyPoses = enabled
                        appState.updatePerformancePreferences(updated)
                    },
                    onReAudit: { appState.reAuditAndApplyRecommendedProfile() }
                )
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 18)
        }
    }
}
