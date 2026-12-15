"""Main entrypoint for PhotoPic Windows 10/11 desktop app."""

from __future__ import annotations

import json
import os
from pathlib import Path
import sys

from PySide6.QtCore import QEvent, QObject, QTimer, Signal
from PySide6.QtGui import QIcon
from PySide6.QtWidgets import (
    QApplication,
    QFrame,
    QHBoxLayout,
    QLabel,
    QMainWindow,
    QMessageBox,
    QPushButton,
    QStackedWidget,
    QVBoxLayout,
    QWidget,
)

from .cloud_updater import CloudAutoUpdaterWin
from .design_system import build_darkroom_stylesheet, resolve_asset_path
from .hardware_auditor import HardwareCapabilityAuditor, PerformancePreferences, WindowsConfigStore
from .models import PhotoSession
from .ui_cloud_update import CloudUpdateBannerWidget
from .ui_home import HomeDashboardWidget
from .ui_setup_wizard import GuidedSetupWizardWidget, HardwareSettingsDialog
from .ui_workspace import SessionWorkspaceWidget
from .wpd_tether_service import LowBatteryAlertTrackerWin, WindowsTetherService


class _BridgeSignals(QObject):
    file_staged = Signal(object, str, object)
    devices_updated = Signal(object)
    cloud_update_event = Signal(object)


class PhotoPicMainWindow(QMainWindow):
    def __init__(self) -> None:
        super().__init__()
        self.setWindowTitle("PhotoPic — Tethering USB y Culling RAW con IA")
        self.resize(1360, 860)

        icon_path = resolve_asset_path("assets/AppIcon.ico")
        if icon_path.exists():
            self.setWindowIcon(QIcon(str(icon_path)))

        self._signals = _BridgeSignals()
        self.tether_service = WindowsTetherService(
            on_file_staged=lambda p, n, prof: self._signals.file_staged.emit(p, n, prof),
            on_devices_changed=lambda devs: self._signals.devices_updated.emit(devs),
        )
        self._signals.file_staged.connect(self._on_file_staged)
        self._signals.devices_updated.connect(self._on_devices_updated)
        self._signals.cloud_update_event.connect(self._on_cloud_update_event)

        self._config_store = WindowsConfigStore()
        self._hardware_audit = HardwareCapabilityAuditor.audit_host()
        saved_root, self._perf_prefs = self._config_store.load(self._hardware_audit)
        self._active_hw_dialog: HardwareSettingsDialog | None = None

        self._cloud_updater = CloudAutoUpdaterWin(
            on_event=lambda ev: self._signals.cloud_update_event.emit(ev),
            auto_check=self._perf_prefs.auto_check_updates,
        )

        self._battery_tracker = LowBatteryAlertTrackerWin()
        self._battery_banner = QFrame()
        self._battery_banner.setVisible(False)
        self._battery_banner.setStyleSheet(
            "QFrame { background-color: rgba(239, 68, 68, 0.18); border-bottom: 1px solid rgba(239, 68, 68, 0.55); }"
        )
        bat_lay = QHBoxLayout(self._battery_banner)
        bat_lay.setContentsMargins(16, 8, 16, 8)
        self._battery_label = QLabel("")
        self._battery_label.setStyleSheet("color: #F4F4F5; font-weight: 600;")
        self._battery_dismiss_btn = QPushButton("Entendido")
        self._battery_dismiss_btn.clicked.connect(lambda: self._battery_banner.setVisible(False))
        bat_lay.addWidget(self._battery_label, stretch=1)
        bat_lay.addWidget(self._battery_dismiss_btn)

        self._update_banner = CloudUpdateBannerWidget(on_install_now=self._install_ready_cloud_update)
        self._stack = QStackedWidget()
        self._home = HomeDashboardWidget(
            on_open_session=self.open_session,
            on_change_root=self.set_root_folder,
            on_open_hardware_settings=self._open_hardware_settings,
            on_reconnect_usb=self.tether_service.request_reconnect,
            get_usb_logs=lambda: list(self.tether_service.diagnostic_logs),
        )
        self._last_device_banner: tuple[str, bool] = ("Esperando cámara USB / WPD...", False)
        self._workspace: SessionWorkspaceWidget | None = None
        self._wizard = GuidedSetupWizardWidget(
            self._hardware_audit,
            self._perf_prefs,
            on_complete=self._finish_guided_setup,
        )
        self._stack.addWidget(self._wizard)
        self._stack.addWidget(self._home)

        shell = QWidget()
        shell_lay = QVBoxLayout(shell)
        shell_lay.setContentsMargins(0, 0, 0, 0)
        shell_lay.setSpacing(0)
        shell_lay.addWidget(self._update_banner)
        shell_lay.addWidget(self._battery_banner)
        shell_lay.addWidget(self._stack, stretch=1)
        self.setCentralWidget(shell)

        if saved_root is not None and self._perf_prefs.has_completed_guided_setup:
            self.set_root_folder(saved_root)
            self._stack.setCurrentWidget(self._home)
        else:
            self._stack.setCurrentWidget(self._wizard)
        self.tether_service.start()

        self._ota_timer = QTimer(self)
        self._ota_timer.setInterval(600_000)
        self._ota_timer.timeout.connect(self._periodic_cloud_check)
        if self._perf_prefs.auto_check_updates:
            QTimer.singleShot(3000, self._periodic_cloud_check)
            self._ota_timer.start()

    def changeEvent(self, event) -> None:
        super().changeEvent(event)
        if event.type() == QEvent.Type.ActivationChange and self.isActiveWindow():
            self._cloud_updater.check_if_stale(300.0)

    def set_root_folder(self, folder: Path) -> None:
        folder.mkdir(parents=True, exist_ok=True)
        self._root_dir = folder
        self._config_store.save(folder, self._perf_prefs)
        self._home.set_root_folder(folder)

    def _finish_guided_setup(self, folder: Path, prefs: PerformancePreferences) -> None:
        self._perf_prefs = prefs
        self.set_root_folder(folder)
        self._stack.setCurrentWidget(self._home)

    def _open_hardware_settings(self) -> None:
        dlg = HardwareSettingsDialog(
            self._hardware_audit,
            self._perf_prefs,
            on_apply=self._apply_performance_prefs,
            updater=self._cloud_updater,
            on_install_update=self._install_ready_cloud_update,
            parent=self,
        )
        self._active_hw_dialog = dlg
        dlg.exec()
        self._active_hw_dialog = None

    def _apply_performance_prefs(self, prefs: PerformancePreferences) -> None:
        self._perf_prefs = prefs
        self._config_store.save(getattr(self, "_root_dir", None), prefs)
        self._cloud_updater.auto_check = prefs.auto_check_updates
        if prefs.auto_check_updates and not self._ota_timer.isActive():
            self._ota_timer.start()
        elif not prefs.auto_check_updates:
            self._ota_timer.stop()
        if self._workspace is not None:
            self._workspace.apply_performance_preferences(prefs)

    def _periodic_cloud_check(self) -> None:
        if self._perf_prefs.auto_check_updates:
            self._cloud_updater.check_async(user_initiated=False)

    def _on_cloud_update_event(self, event) -> None:
        self._update_banner.apply_event(event)
        if self._active_hw_dialog is not None:
            self._active_hw_dialog.forward_update_event(event)

    def _install_ready_cloud_update(self) -> None:
        if self._active_hw_dialog is not None:
            try:
                self._active_hw_dialog.close()
            except Exception:
                pass
            self._active_hw_dialog = None
        if self._workspace is not None and self._stack.currentWidget() == self._workspace:
            ans = QMessageBox.question(
                self,
                "Actualizar y Reiniciar PhotoPic",
                "Tenés una sesión abierta. ¿Cerrar el estudio e instalar la nueva versión ahora?",
            )
            if ans != QMessageBox.StandardButton.Yes:
                return
            self.close_session()
        if self._cloud_updater.install_staged_and_restart():
            self.tether_service.stop()
            QApplication.quit()
            QTimer.singleShot(700, lambda: os._exit(0))

    def open_session(self, session: PhotoSession, run_vision_ai: bool = False) -> None:
        if self._workspace is not None:
            self._stack.removeWidget(self._workspace)
            self._workspace.deleteLater()
        self._workspace = SessionWorkspaceWidget(
            session,
            self.tether_service,
            on_back=self.close_session,
            performance_prefs=self._perf_prefs,
            run_vision_ai_on_open=run_vision_ai,
        )
        self._workspace.update_live_device_text(*self._last_device_banner)
        self._stack.addWidget(self._workspace)
        self._stack.setCurrentWidget(self._workspace)
        self._workspace.setFocus()

    def close_session(self) -> None:
        self._stack.setCurrentWidget(self._home)
        self._home.reload_sessions()

    def _on_file_staged(self, path: Path, filename: str, profile) -> None:
        if self._workspace is not None:
            self._workspace.handle_staged_file(path, filename, profile)

    def _on_devices_updated(self, devices: list) -> None:
        active_fps = {d.fingerprint for d in devices}
        self._battery_tracker.sync_connected(active_fps)
        if devices:
            primary = devices[0]
            bat_suffix = f" · {primary.battery_level}%" if primary.battery_level is not None else ""
            status_text = f"{primary.name} · {primary.status_label}{bat_suffix}"
            self._last_device_banner = (status_text, bool(primary.is_live))
            self._home.update_live_device_text(status_text, bool(primary.is_live))
            if self._workspace is not None:
                self._workspace.update_live_device_text(status_text, bool(primary.is_live))
            for dev in devices:
                if self._battery_tracker.evaluate(dev.fingerprint, dev.battery_level):
                    self._battery_label.setText(
                        f"Batería crítica en {dev.name} ({dev.battery_level}%) — Guardá tu sesión o cambiá la batería antes de que la cámara se desconecte."
                    )
                    self._battery_banner.setVisible(True)
                    QApplication.beep()
        else:
            self._last_device_banner = ("Esperando cámara USB / WPD...", False)
            self._home.update_live_device_text("Esperando cámara USB / WPD...", False)
            if self._workspace is not None:
                self._workspace.update_live_device_text("Esperando cámara USB / WPD...", False)
            self._battery_banner.setVisible(False)

    def closeEvent(self, event) -> None:
        self.tether_service.stop()
        super().closeEvent(event)


def main() -> int:
    app = QApplication(sys.argv)
    app.setStyleSheet(build_darkroom_stylesheet())
    win = PhotoPicMainWindow()
    win.show()
    return app.exec()


if __name__ == "__main__":
    raise SystemExit(main())
