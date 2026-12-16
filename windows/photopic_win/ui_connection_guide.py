"""Interactive USB Connection Validator & 6-Brand Guide dialog for PhotoPic Windows."""

from __future__ import annotations

from PySide6.QtCore import Qt
from PySide6.QtWidgets import (
    QDialog,
    QFrame,
    QHBoxLayout,
    QLabel,
    QPushButton,
    QTextBrowser,
    QVBoxLayout,
)

from .design_system import AppColors, AppSpacing

# Studio-first order matching macOS: dedicated cameras first, all 6 compact tabs fit on 1 row.
_BRAND_GUIDES: list[tuple[str, str, str, str, list[str], str]] = [
    (
        "Canon / Nikon",
        "Canon EOS / Nikon",
        "Apagar Wi-Fi/NFC en la cámara y cerrar EOS Utility / NX Tether",
        "Evitar: Wi-Fi interno activo en Canon (apaga el puerto USB) o drivers Zadig/WinUSB",
        [
            "En Canon EOS desactivá el Wi-Fi / NFC en el menú para reactivar el USB.",
            "Cerrá EOS Utility, Lightroom Tether o Capture One para no bloquear WPD.",
            "Usá siempre el driver estándar Windows MTP/PTP (no Zadig WinUSB).",
        ],
        "Los RAW (.CR2/.CR3/.NEF) y JPG se separan automáticamente al entrar en la sesión.",
    ),
    (
        "Sony / Fuji",
        "Sony Alpha / Fujifilm",
        "Menú → Conexión USB → Elegir 'MTP' (no 'Almacenamiento masivo' ni 'PC Remote')",
        "Evitar: 'Almacenamiento masivo' y 'PC Remote' sin driver",
        [
            "En Sony Alpha configurá Conexión USB en 'MTP' o 'Auto'.",
            "En Fujifilm usá 'USB CARD READER' o 'AUTO' según soporte MTP.",
        ],
        "Para Live View 60 fps sin conflictos en Windows, usá capturadora HDMI→USB en DirectShow.",
    ),
    (
        "iPhone / iPad",
        "iPhone / iPad (iOS)",
        "Desbloquear pantalla → Tocar 'Confiar' → Ingresar código del iPhone",
        "Evitar: dejar el iPhone bloqueado o presionar 'No confiar'",
        [
            "Conectá el iPhone desbloqueado con cable USB-C / Lightning original o certificado.",
            "Cuando aparezca '¿Confiar en esta computadora?', tocá 'Confiar' e ingresá tu PIN.",
            "Verificá que aparezca 'Apple iPhone' bajo Este equipo en Windows.",
        ],
        "En iPhone Pro con Apple ProRAW activado, recibís .DNG y .HEIC originales vía WPD.",
    ),
    (
        "Samsung",
        "Samsung Galaxy",
        "Notificación USB → 'Transferir archivos (MTP)' o 'Transferir imágenes (PTP)' + 'Permitir'",
        "Evitar: 'Solo carga', 'USB Tethering' y 'MIDI'",
        [
            "Desbloqueá tu Samsung y revisá la notificación del sistema Android.",
            "Cambiá de 'Solo carga' a 'Transferir archivos' (WPD/MTP) o 'Transferir imágenes (PTP)'.",
            "Tocá 'Permitir' si aparece '¿Permitir acceso a los datos del teléfono?'.",
        ],
        "Para RAW instantáneo (~1s), usá Cámara nativa → Modo Pro (DNG). Expert RAW puede tardar ~40s en fusionar HDR.",
    ),
    (
        "Pixel / Moto",
        "Pixel / Motorola / Nothing",
        "Tocar 2 veces 'Cargando este dispositivo por USB' → 'Transferencia de archivos' / 'PTP'",
        "Evitar: 'Sin transferencia de datos'",
        [
            "Desbloqueá el celular y abrí las opciones USB desde la cortina superior.",
            "Elegí 'Transferencia de archivos' o 'PTP' para exponer DCIM en Este equipo.",
        ],
        "Activá RAW+JPEG (.DNG) en la cámara para recibir negativos digitales reales.",
    ),
    (
        "Xiaomi / OPPO",
        "Xiaomi / OnePlus / OPPO",
        "Elegir 'Transferir archivos' o 'Transferir fotos (PTP)' al conectar el cable",
        "Evitar: 'Solo cargar' y bloqueo de pantalla largo",
        [
            "Aceptá el aviso USB emergente de HyperOS / MIUI / ColorOS.",
            "Mantené la pantalla activa o ampliá el tiempo de suspensión USB.",
        ],
        "PhotoPic ignora automáticamente .thumbnails y espera a que el archivo termine de escribirse.",
    ),
]


class ConnectionValidatorDialog(QDialog):
    """Guides users through Windows WPD/Canon-PTP USB permissions, brand modes, and live diagnostics."""

    def __init__(
        self,
        current_device_status: str,
        on_reconnect=None,
        diagnostic_logs: list[str] | None = None,
        parent=None,
    ) -> None:
        super().__init__(parent)
        self._on_reconnect = on_reconnect
        self.setWindowTitle("Diagnóstico USB — PhotoPic")
        self.resize(760, 560)

        root = QVBoxLayout(self)
        root.setContentsMargins(20, 18, 20, 18)
        root.setSpacing(AppSpacing.MD)

        status_row = QHBoxLayout()
        self._status_lbl = QLabel(f"Estado USB / WPD: {current_device_status}")
        self._status_lbl.setStyleSheet(
            f"background: {AppColors.PANEL_SURFACE}; border: 1px solid {AppColors.BORDER_SUBTLE}; "
            f"border-radius: 8px; padding: 9px 12px; color: {AppColors.TEXT_PRIMARY}; font-weight: 600;"
        )
        status_row.addWidget(self._status_lbl, stretch=1)

        if self._on_reconnect is not None:
            reconnect_btn = QPushButton("Probar USB")
            reconnect_btn.setObjectName("PrimaryButton")
            reconnect_btn.clicked.connect(self._handle_reconnect)
            status_row.addWidget(reconnect_btn)
        root.addLayout(status_row)

        note_lbl = QLabel(
            "PhotoPic usa el driver estándar Windows WPD (y Canon PTP directo sobre WPD para Canon EOS) sin instalar Zadig ni WinUSB. "
            "Si tu Canon tiene el Wi-Fi interno activo, apagalo en el menú para habilitar el puerto USB."
        )
        note_lbl.setWordWrap(True)
        note_lbl.setStyleSheet(f"color: {AppColors.TEXT_SECONDARY}; font-size: 12px;")
        root.addWidget(note_lbl)

        # Single-row darkroom 6-brand segmented bar (zero clipping)
        brand_bar = QFrame()
        brand_bar.setStyleSheet(
            f"QFrame {{ background: {AppColors.STAGE_BG}; border: 1px solid {AppColors.BORDER_SUBTLE}; border-radius: 8px; }}"
        )
        brand_lay = QHBoxLayout(brand_bar)
        brand_lay.setContentsMargins(3, 3, 3, 3)
        brand_lay.setSpacing(3)

        self._brand_buttons: list[QPushButton] = []
        for idx, entry in enumerate(_BRAND_GUIDES):
            btn = QPushButton(entry[0])
            btn.setCursor(Qt.CursorShape.PointingHandCursor)
            btn.clicked.connect(lambda _checked=False, i=idx: self._render_guide(i))
            brand_lay.addWidget(btn, stretch=1)
            self._brand_buttons.append(btn)
        root.addWidget(brand_bar)

        self._browser = QTextBrowser()
        self._browser.setStyleSheet(
            f"background: {AppColors.PANEL_SURFACE}; border: 1px solid {AppColors.BORDER_SUBTLE}; "
            "border-radius: 8px; padding: 14px;"
        )
        root.addWidget(self._browser, stretch=1)

        if diagnostic_logs:
            log_lbl = QLabel("Registro reciente del motor USB/WPD:")
            log_lbl.setStyleSheet(f"color: {AppColors.TEXT_TERTIARY}; font-size: 11px;")
            root.addWidget(log_lbl)
            log_box = QTextBrowser()
            log_box.setMaximumHeight(110)
            log_box.setPlainText("\n".join(diagnostic_logs[-12:]))
            log_box.setStyleSheet(
                f"background: {AppColors.STAGE_BG}; border: 1px solid {AppColors.BORDER_SUBTLE}; "
                "border-radius: 6px; padding: 6px; font-family: Consolas, monospace; font-size: 11px;"
            )
            root.addWidget(log_box)

        btn_row = QHBoxLayout()
        btn_row.addStretch()
        close_btn = QPushButton("Listo")
        close_btn.setObjectName("PrimaryButton")
        close_btn.clicked.connect(self.accept)
        btn_row.addWidget(close_btn)
        root.addLayout(btn_row)

        self._render_guide(0)

    def _handle_reconnect(self) -> None:
        if self._on_reconnect is not None:
            self._on_reconnect()
            self._status_lbl.setText("Reescaneando dispositivos USB / WPD / Canon PTP…")

    def _render_guide(self, idx: int) -> None:
        if not (0 <= idx < len(_BRAND_GUIDES)):
            return
        for i, btn in enumerate(self._brand_buttons):
            active = i == idx
            if active:
                btn.setStyleSheet(
                    f"QPushButton {{ background: {AppColors.ELEVATED_SURFACE}; color: {AppColors.TEXT_PRIMARY}; "
                    f"border: 1px solid rgba(255, 255, 255, 0.14); border-radius: 5px; padding: 5px 6px; "
                    "font-size: 11px; font-weight: 600; }"
                )
            else:
                btn.setStyleSheet(
                    f"QPushButton {{ background: transparent; color: {AppColors.TEXT_SECONDARY}; "
                    "border: 1px solid transparent; border-radius: 5px; padding: 5px 6px; "
                    "font-size: 11px; font-weight: 500; }"
                    f"QPushButton:hover {{ color: {AppColors.TEXT_PRIMARY}; background: rgba(255,255,255,0.03); }}"
                )

        _short, name, path_summary, avoid, steps, raw_tip = _BRAND_GUIDES[idx]
        steps_html = "".join(f"<li style='margin-bottom:4px;'>{s}</li>" for s in steps)
        self._browser.setHtml(
            f"<h3 style='margin-top:0; color:{AppColors.TEXT_PRIMARY};'>{name} · {path_summary}</h3>"
            f"<p style='color:{AppColors.WARNING_AMBER}; font-weight:500;'>● {avoid}</p>"
            f"<ol style='color:{AppColors.TEXT_SECONDARY}; padding-left:18px;'>{steps_html}</ol>"
            f"<p style='color:{AppColors.TEXT_TERTIARY};'><b>RAW:</b> {raw_tip}</p>"
        )
