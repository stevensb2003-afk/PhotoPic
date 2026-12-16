"""Guided hardware audit setup wizard, performance settings dialog, and Archive delete popover."""

from __future__ import annotations

from pathlib import Path
from PySide6.QtCore import QPoint, Qt
from PySide6.QtWidgets import (
    QCheckBox,
    QDialog,
    QFileDialog,
    QFrame,
    QHBoxLayout,
    QLabel,
    QPushButton,
    QVBoxLayout,
    QWidget,
)

from .design_system import AppColors, AppSpacing
from .hardware_auditor import HardwareAuditReport, PerformancePreferences, PerformanceTier
from .ui_settings_primitives import StudioSettingsToggleRow, make_hairline

_TIER_COMPACT_META: dict[PerformanceTier, tuple[str, str]] = {
    PerformanceTier.FULL_AI: (
        "Estudio Completo",
        "Revelado RAW + personas, rostros, parpadeo y poses corporales.",
    ),
    PerformanceTier.BALANCED_AI: (
        "Equilibrado",
        "Revelado RAW + detección rápida de rostros y ojos, sin poses pesadas.",
    ),
    PerformanceTier.LIGHTWEIGHT_NO_AI: (
        "Modo Ligero",
        "Solo tethering y RAW sin IA en segundo plano para máxima fluidez.",
    ),
}


class _TierOptionCard(QFrame):
    """Clickable darkroom profile tile matching the macOS 3-column horizontal tier selector."""

    def __init__(
        self,
        tier: PerformanceTier,
        recommended: bool,
        on_select,
        parent: QWidget | None = None,
    ) -> None:
        super().__init__(parent)
        self.tier = tier
        self._on_select = on_select
        self._selected = False
        self.setCursor(Qt.CursorShape.PointingHandCursor)

        title, desc = _TIER_COMPACT_META[tier]
        lay = QVBoxLayout(self)
        lay.setContentsMargins(12, 11, 12, 11)
        lay.setSpacing(5)

        top = QHBoxLayout()
        top.setSpacing(7)
        self._radio = QLabel("○")
        self._radio.setStyleSheet(
            f"color: {AppColors.TEXT_TERTIARY}; font-size: 13px; font-weight: 700; background: transparent;"
        )
        name_lbl = QLabel(title)
        name_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_PRIMARY}; font-size: 12.5px; font-weight: 600; background: transparent;"
        )
        top.addWidget(self._radio)
        top.addWidget(name_lbl, stretch=1)
        lay.addLayout(top)

        desc_lbl = QLabel(desc)
        desc_lbl.setWordWrap(True)
        desc_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_SECONDARY}; font-size: 11px; background: transparent;"
        )
        lay.addWidget(desc_lbl)
        lay.addStretch(1)

        if recommended:
            rec_lbl = QLabel("● Recomendado para tu PC")
            rec_lbl.setStyleSheet(
                f"color: {AppColors.APPROVE_GREEN}; font-size: 10.5px; font-weight: 500; background: transparent;"
            )
            lay.addWidget(rec_lbl)

        self.set_selected(False)

    def set_selected(self, selected: bool) -> None:
        self._selected = selected
        bg = AppColors.ELEVATED_SURFACE if selected else AppColors.STAGE_BG
        border = "rgba(34, 197, 94, 0.58)" if selected else AppColors.BORDER_SUBTLE
        self.setStyleSheet(
            f"QFrame {{ background: {bg}; border: 1px solid {border}; border-radius: 8px; }}"
        )
        self._radio.setText("◉" if selected else "○")
        self._radio.setStyleSheet(
            f"color: {AppColors.APPROVE_GREEN if selected else AppColors.TEXT_TERTIARY}; "
            "font-size: 13px; font-weight: 700; background: transparent;"
        )

    def mousePressEvent(self, event) -> None:
        if event.button() == Qt.MouseButton.LeftButton:
            self._on_select(self.tier)
        super().mousePressEvent(event)


class _AuditConfigPanel(QWidget):
    """Shared hardware telemetry strip + 3-column tier selector + right-aligned AI switches."""

    def __init__(self, audit: HardwareAuditReport, prefs: PerformancePreferences, parent=None) -> None:
        super().__init__(parent)
        self._audit = audit
        self._prefs = prefs
        try:
            self._selected_tier = PerformanceTier(prefs.tier)
        except ValueError:
            self._selected_tier = PerformanceTier.BALANCED_AI

        layout = QVBoxLayout(self)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(AppSpacing.MD)

        # 1. Unified 4-column Hardware Strip
        hw_head = QLabel("Equipo detectado")
        hw_head.setStyleSheet(f"color: {AppColors.TEXT_PRIMARY}; font-size: 13px; font-weight: 600;")
        layout.addWidget(hw_head)

        hw_strip = QFrame()
        hw_strip.setObjectName("PanelSurface")
        hw_row = QHBoxLayout(hw_strip)
        hw_row.setContentsMargins(0, 0, 0, 0)
        hw_row.setSpacing(0)

        ai_engine_ok = audit.has_mediapipe or audit.has_opencv
        hw_cells = [
            ("PROCESADOR", audit.cpu_brand, f"Arquitectura {audit.architecture}", None),
            (
                "MEMORIA Y CPU",
                f"{audit.ram_gb} GB · {audit.cpu_cores} núcleos",
                "Cola RAW + IA" if audit.ram_gb >= 12 else "Perfil ligero / equil.",
                None,
            ),
            (
                "MEDIAPIPE",
                "Activo" if audit.has_mediapipe else "No instalado",
                "Rostros y poses en CPU",
                AppColors.APPROVE_GREEN if audit.has_mediapipe else AppColors.WARNING_AMBER,
            ),
            (
                "OPENCV",
                "Activo" if audit.has_opencv else "Respaldo",
                "Detección rápida local",
                AppColors.APPROVE_GREEN if ai_engine_ok else AppColors.WARNING_AMBER,
            ),
        ]
        for idx, (label, val, detail, dot) in enumerate(hw_cells):
            if idx > 0:
                hw_row.addWidget(make_hairline(vertical=True))
            hw_row.addWidget(self._build_hw_cell(label, val, detail, dot), stretch=1)
        layout.addWidget(hw_strip)

        # 2. Unified Performance Tiers + Right-Aligned Compact Switches Card
        perf_head = QLabel("Motor de rendimiento e IA")
        perf_head.setStyleSheet(f"color: {AppColors.TEXT_PRIMARY}; font-size: 13px; font-weight: 600;")
        layout.addWidget(perf_head)

        card = QFrame()
        card.setObjectName("PanelSurface")
        cl = QVBoxLayout(card)
        cl.setContentsMargins(0, 0, 0, 0)
        cl.setSpacing(0)

        tiers_wrap = QWidget()
        tiers_wrap.setStyleSheet("background: transparent;")
        tiers_row = QHBoxLayout(tiers_wrap)
        tiers_row.setContentsMargins(14, 14, 14, 14)
        tiers_row.setSpacing(10)

        self._tier_cards: dict[PerformanceTier, _TierOptionCard] = {}
        for tier in PerformanceTier:
            t_card = _TierOptionCard(
                tier=tier,
                recommended=(tier == audit.recommended_tier),
                on_select=self._on_tier_selected,
            )
            t_card.set_selected(tier == self._selected_tier)
            self._tier_cards[tier] = t_card
            tiers_row.addWidget(t_card, stretch=1)
        cl.addWidget(tiers_wrap)

        cl.addWidget(make_hairline())
        self._row_ai = StudioSettingsToggleRow(
            title="Auto-etiquetado IA de caras y personas al capturar",
            subtitle="Clasifica personas, rostros y ojos mientras disparás.",
            checked=prefs.enable_vision_autotagging,
        )
        self._row_ai.switch.toggled.connect(self._on_toggles_changed)
        cl.addWidget(self._row_ai)

        cl.addWidget(make_hairline())
        self._row_pose = StudioSettingsToggleRow(
            title="Incluir detección corporal de poses (MediaPipe Pose)",
            subtitle="Analiza postura y cuerpo completo. Desactivalo si priorizás menor uso de CPU.",
            checked=prefs.detect_body_poses,
            subordinate=True,
        )
        self._row_pose.setRowEnabled(prefs.enable_vision_autotagging)
        self._row_pose.switch.toggled.connect(self._on_toggles_changed)
        cl.addWidget(self._row_pose)

        cl.addWidget(make_hairline())
        self._row_auto_timer = StudioSettingsToggleRow(
            title="Auto-iniciar temporizador con la primera foto",
            subtitle="Arranca el reloj automáticamente usando la hora de captura de la primera toma.",
            checked=prefs.auto_start_session_timer,
        )
        cl.addWidget(self._row_auto_timer)

        cl.addWidget(make_hairline())
        foot = QFrame()
        foot.setStyleSheet("background: rgba(255, 255, 255, 0.02); border: none;")
        foot_lay = QHBoxLayout(foot)
        foot_lay.setContentsMargins(AppSpacing.LG, 9, AppSpacing.LG, 9)
        foot_lay.setSpacing(8)
        dot_lbl = QLabel("●")
        dot_lbl.setStyleSheet(f"color: {AppColors.APPROVE_GREEN}; font-size: 9px; background: transparent;")
        reason = QLabel(audit.recommendation_reason)
        reason.setWordWrap(True)
        reason.setStyleSheet(f"color: {AppColors.TEXT_SECONDARY}; font-size: 11.5px; background: transparent;")
        foot_lay.addWidget(dot_lbl, alignment=Qt.AlignmentFlag.AlignTop)
        foot_lay.addWidget(reason, stretch=1)
        cl.addWidget(foot)

        layout.addWidget(card)

    def _build_hw_cell(self, label: str, value: str, detail: str, dot_color: str | None) -> QWidget:
        cell = QWidget()
        cell.setStyleSheet("background: transparent;")
        col = QVBoxLayout(cell)
        col.setContentsMargins(13, 10, 13, 10)
        col.setSpacing(3)

        top = QHBoxLayout()
        top.setSpacing(5)
        if dot_color:
            d = QLabel("●")
            d.setStyleSheet(f"color: {dot_color}; font-size: 8px; background: transparent;")
            top.addWidget(d)
        lbl = QLabel(label)
        lbl.setStyleSheet(
            f"color: {AppColors.TEXT_TERTIARY}; font-size: 10px; font-weight: 600; background: transparent;"
        )
        top.addWidget(lbl, stretch=1)
        col.addLayout(top)

        val_lbl = QLabel(value)
        val_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_PRIMARY}; font-size: 12.5px; font-weight: 600; background: transparent;"
        )
        col.addWidget(val_lbl)

        det_lbl = QLabel(detail)
        det_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_SECONDARY}; font-size: 11px; background: transparent;"
        )
        col.addWidget(det_lbl)
        return cell

    def current_preferences(self, completed_setup: bool) -> PerformancePreferences:
        preset = PerformancePreferences.preset(
            self._selected_tier,
            completed=completed_setup,
            auto_start_timer=self._row_auto_timer.isChecked(),
        )
        preset.enable_vision_autotagging = self._row_ai.isChecked()
        preset.detect_body_poses = self._row_ai.isChecked() and self._row_pose.isChecked()
        return preset

    def _on_tier_selected(self, tier: PerformanceTier) -> None:
        self._selected_tier = tier
        for candidate, card in self._tier_cards.items():
            card.set_selected(candidate == tier)
        preset = PerformancePreferences.preset(tier)
        self._row_ai.switch.blockSignals(True)
        self._row_pose.switch.blockSignals(True)
        self._row_ai.setChecked(preset.enable_vision_autotagging)
        self._row_pose.setChecked(preset.detect_body_poses)
        self._row_pose.setRowEnabled(preset.enable_vision_autotagging)
        self._row_ai.switch.blockSignals(False)
        self._row_pose.switch.blockSignals(False)

    def _on_toggles_changed(self) -> None:
        enabled = self._row_ai.isChecked()
        self._row_pose.setRowEnabled(enabled)
        if not enabled:
            self._row_pose.setChecked(False)


class GuidedSetupWizardWidget(QWidget):
    """First-run guided installation wizard checking PC specs before picking root folder."""

    def __init__(self, audit: HardwareAuditReport, prefs: PerformancePreferences, on_complete, parent=None) -> None:
        super().__init__(parent)
        self.on_complete = on_complete
        self.chosen_root = Path.home() / "Pictures" / "Sesiones_PhotoPic"

        outer = QVBoxLayout(self)
        outer.setAlignment(Qt.AlignmentFlag.AlignCenter)

        container = QFrame()
        container.setObjectName("PanelSurface")
        container.setFixedWidth(720)
        lay = QVBoxLayout(container)
        lay.setContentsMargins(AppSpacing.XL, AppSpacing.XL, AppSpacing.XL, AppSpacing.XL)
        lay.setSpacing(AppSpacing.MD)

        title = QLabel("PhotoPic · Asistente de Instalación Inicial")
        title.setStyleSheet("font-size: 20px; font-weight: 600; background: transparent;")
        sub = QLabel("Paso 1: Auditoría de PC e IA  ·  Paso 2: Carpeta Raíz Global")
        sub.setStyleSheet(f"color: {AppColors.TEXT_SECONDARY}; font-size: 12px; background: transparent;")
        lay.addWidget(title)
        lay.addWidget(sub)

        self._panel = _AuditConfigPanel(audit, prefs)
        lay.addWidget(self._panel)

        folder_row = QHBoxLayout()
        self._root_lbl = QLabel(str(self.chosen_root))
        self._root_lbl.setStyleSheet(
            f"background: {AppColors.STAGE_BG}; border: 1px solid {AppColors.BORDER_SUBTLE}; "
            f"border-radius: 6px; padding: 6px 10px; color: {AppColors.TEXT_PRIMARY}; "
            "font-family: Consolas, monospace; font-size: 11.5px;"
        )
        pick_btn = QPushButton("Cambiar…")
        pick_btn.clicked.connect(self._pick_folder)
        folder_row.addWidget(self._root_lbl, stretch=1)
        folder_row.addWidget(pick_btn)
        lay.addLayout(folder_row)

        finish_btn = QPushButton("Guardar Perfil e Iniciar Estudio")
        finish_btn.setObjectName("PrimaryButton")
        finish_btn.clicked.connect(self._finish)
        lay.addWidget(finish_btn)
        outer.addWidget(container)

    def _pick_folder(self) -> None:
        chosen = QFileDialog.getExistingDirectory(self, "Elegir Carpeta Raíz Global")
        if chosen:
            self.chosen_root = Path(chosen)
            self._root_lbl.setText(chosen)

    def _finish(self) -> None:
        self.chosen_root.mkdir(parents=True, exist_ok=True)
        self.on_complete(self.chosen_root, self._panel.current_preferences(completed_setup=True))


class HardwareSettingsDialog(QDialog):
    """Settings modal allowing re-configuration of AI / hardware tiers and Cloud OTA anytime."""

    def __init__(
        self,
        audit: HardwareAuditReport,
        prefs: PerformancePreferences,
        on_apply,
        updater=None,
        on_install_update=None,
        parent=None,
    ) -> None:
        super().__init__(parent)
        self.setWindowTitle("Configuración — PhotoPic")
        self.setFixedWidth(700)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(20, 18, 20, 18)
        lay.setSpacing(14)

        self._panel = _AuditConfigPanel(audit, prefs)
        lay.addWidget(self._panel)

        self._update_card = None
        if updater is not None:
            from .ui_cloud_update import CloudUpdateSettingsSection

            def _trigger_install() -> None:
                self.accept()
                if on_install_update is not None:
                    on_install_update()

            self._update_card = CloudUpdateSettingsSection(
                updater,
                auto_check_enabled=prefs.auto_check_updates,
                on_install_now=_trigger_install,
            )
            lay.addWidget(self._update_card)

        btns = QHBoxLayout()
        btns.addStretch()
        cancel_btn = QPushButton("Cancelar")
        cancel_btn.clicked.connect(self.reject)
        save_btn = QPushButton("Aplicar cambios")
        save_btn.setObjectName("PrimaryButton")
        save_btn.clicked.connect(lambda: (on_apply(self._build_updated_prefs(prefs)), self.accept()))
        btns.addWidget(cancel_btn)
        btns.addWidget(save_btn)
        lay.addLayout(btns)

    def _build_updated_prefs(self, old_prefs: PerformancePreferences) -> PerformancePreferences:
        updated = self._panel.current_preferences(True)
        updated.auto_check_updates = (
            self._update_card.auto_check_checked
            if self._update_card is not None
            else old_prefs.auto_check_updates
        )
        return updated

    def forward_update_event(self, event) -> None:
        if self._update_card is not None:
            self._update_card.apply_event(event)


class ArchiveDeletePopover(QFrame):
    """Frameless confirmation popover anchored near Delete / Empty buttons in Archivadas."""

    def __init__(self, title_text: str, warning_text: str, confirm_label: str, on_confirm, parent=None) -> None:
        super().__init__(parent, Qt.WindowType.Popup)
        self.setObjectName("PanelSurface")
        self.setFixedWidth(340)
        lay = QVBoxLayout(self)
        lay.setContentsMargins(AppSpacing.LG, AppSpacing.LG, AppSpacing.LG, AppSpacing.LG)
        lay.setSpacing(AppSpacing.SM)

        t_lbl = QLabel(title_text)
        t_lbl.setStyleSheet(f"color: {AppColors.ARCHIVE_RED}; font-weight: 600; font-size: 13px;")
        lay.addWidget(t_lbl)

        w_lbl = QLabel(warning_text)
        w_lbl.setWordWrap(True)
        w_lbl.setStyleSheet(f"color: {AppColors.TEXT_SECONDARY}; font-size: 12px;")
        lay.addWidget(w_lbl)

        self._chk_jpg = QCheckBox("Eliminar también copia JPG asociada en JPG/")
        lay.addWidget(self._chk_jpg)

        row = QHBoxLayout()
        cancel_btn = QPushButton("Cancelar")
        cancel_btn.clicked.connect(self.close)
        confirm_btn = QPushButton(confirm_label)
        confirm_btn.setObjectName("ArchiveButton")
        confirm_btn.clicked.connect(lambda: (on_confirm(self._chk_jpg.isChecked()), self.close()))
        row.addWidget(cancel_btn)
        row.addStretch()
        row.addWidget(confirm_btn)
        lay.addLayout(row)

    def show_above(self, anchor_widget: QWidget) -> None:
        self.adjustSize()
        global_pos = anchor_widget.mapToGlobal(QPoint(0, -self.height() - 6))
        self.move(global_pos)
        self.show()
