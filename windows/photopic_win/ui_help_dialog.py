"""Built-in searchable Help Center dialog with categories, capabilities, and limitations."""

from __future__ import annotations

from PySide6.QtWidgets import (
    QComboBox,
    QDialog,
    QHBoxLayout,
    QLabel,
    QLineEdit,
    QListWidget,
    QListWidgetItem,
    QPushButton,
    QTextBrowser,
    QVBoxLayout,
)

from .design_system import AppColors, AppSpacing

_HELP_TOPICS: list[dict] = [
    {
        "code": "DOC-01",
        "cat": "Inicio y Hardware",
        "title": "Flujo Completo de Estudio (E2E)",
        "kw": "inicio e2e sesion carpeta raiz flujo lightroom exe setup importar offline version",
        "summary": "PhotoPic lee y ordena directamente tus carpetas del disco sin encerrar tus fotos en un catálogo interno, tanto en vivo como al importar carpetas existentes.",
        "can_do": [
            "Instalación de 1 clic con PhotoPic-Windows-Setup.exe (por usuario, sin pedir permisos de administrador UAC).",
            "Importar cualquier carpeta existente de tu PC ('Importar carpeta', Ctrl+I) segregando pares RAW + JPG y disparando detección de rostros en lote.",
            "Abrir cualquier carpeta de sesión en Lightroom Classic, Capture One o Affinity.",
            "Trabajar 100% offline en estudio y ver tu versión instalada en la píldora junto a 'PhotoPic' en Inicio.",
        ],
        "limits": [
            "No aplica edición de color destructiva: su objetivo es captura, revisión con Zoom continuo/1:1, rotación EXIF sin pérdida, etiquetado .xmp y clasificación física.",
        ],
        "steps": [
            "Completá la auditoría de hardware en el Asistente Inicial y elegí tu Carpeta Raíz Global.",
            "Creá una sesión con 'Nueva sesión' (Ctrl+N) o importá una carpeta existente con 'Importar carpeta' (Ctrl+I).",
            "Conectá tu cámara/celular por USB o vinculá una 'Carpeta puente' Wi-Fi/SD.",
            "Clasificá con → (Seleccionadas) o ← (Archivadas), validá foco con Espacio / Ctrl+rueda y rotá 90° con Shift.",
        ],
    },
    {
        "code": "DOC-02",
        "cat": "Inicio y Hardware",
        "title": "Rendimiento, IA y Configuración",
        "kw": "cpu ram mediapipe opencv lento apagar ia modo ligero equilibrado configuracion switches poses",
        "summary": "En Windows la IA ejecuta localmente en CPU con MediaPipe/OpenCV. Configuración muestra tu hardware en una franja de 4 columnas, 3 tarjetas horizontales de perfil y switches derechos.",
        "can_do": [
            "Elegir entre Estudio Completo, Equilibrado (solo rostros y ojos) o Modo Ligero (Sin IA) con un clic.",
            "Activar o apagar con switches compactos alineados a la derecha el auto-etiquetado facial, las poses (MediaPipe Pose), el temporizador automático y las actualizaciones OTA.",
        ],
        "limits": [
            "Windows no dispone de Apple Neural Engine físico: activar poses completas en PCs de <= 4 núcleos consumirá más CPU.",
            "La IA no identifica nombres propios (solo conteo de personas, encuadre, ojos abiertos/cerrados y postura).",
        ],
        "steps": [
            "Abrí Configuración desde la barra superior de Inicio.",
            "Revisá la franja 'Equipo detectado' y seleccioná tu tarjeta de perfil o ajustá los switches individuales.",
            "Pulsá 'Aplicar cambios' para guardar las preferencias al instante.",
        ],
    },
    {
        "code": "DOC-03",
        "cat": "Conexión y Vivo",
        "title": "Conexión USB (WPD + Canon PTP), Batería y Watchfolder",
        "kw": "usb wpd mtp ptp android iphone wifi watchfolder ftp canon sony zadig validador diagnostico bateria destino sd",
        "summary": "Windows incluye un puente nativo en C++ (photopic_wpd_helper.exe) sobre el driver estándar Windows WPD (sin Zadig ni WinUSB) con soporte directo Canon EOS PTP, destino Compu + SD / Solo Compu y alerta de batería <= 10%.",
        "can_do": [
            "Conectar Canon EOS (70D y compatibles) con PTP directo sobre WPD manteniendo el espejo abajo (0xD1B0 = 0) para visor óptico y flash externo de zapata, sin instalar Zadig ni romper otros programas.",
            "Soportar Android (MTP y PTP), iPhone (tras tocar 'Confiar'), Nikon/Sony/Fuji y Watchfolder Wi-Fi/SD con Escudo Anti-Galería Vieja.",
            "Alternar destino entre 'Compu + SD' (0x06/0x05 en Canon, con respaldo automático a Solo Compu si no hay SD) y 'Solo Compu' (0x04), sin usar nunca modos de solo SD.",
            "Mostrar píldora USB en vivo dentro de la sesión, alertas críticas de batería <= 10% (histéresis > 15%) y los últimos 12 eventos del motor en 'Diagnóstico USB'.",
        ],
        "limits": [
            "Bluetooth no soporta transferencia RAW en vivo; para transmisores inalámbricos usá 'Carpeta puente' (Watchfolder).",
            "En Canon EOS apagá el Wi-Fi / NFC interno para reactivar el USB y cerrá EOS Utility / Lightroom Tether; evitá drivers Zadig WinUSB.",
            "Samsung Expert RAW puede demorar ~40s procesando HDR; para disparo rápido (~1s) usá Cámara nativa → Modo Pro (.DNG).",
        ],
        "steps": [
            "Conectá el cable USB (en Android elegí MTP/PTP y tocá Permitir; en iPhone desbloqueá y tocá 'Confiar'; en Canon apagá el Wi-Fi interno).",
            "PhotoPic registra la cámara automáticamente y muestra su estado y batería en la barra superior de Inicio y de la sesión.",
            "Hacé clic en la píldora USB o en 'Validar USB...' para abrir Diagnóstico USB, pulsar 'Probar USB' y consultar cualquiera de las 6 marcas en 1 sola fila.",
        ],
    },
    {
        "code": "DOC-04",
        "cat": "Culling e IA",
        "title": "Filtrar, Seleccionadas, Zoom Continuo y Shift",
        "kw": "zoom 1:1 continuo rueda pellizco paneo raw jpg para_edicion seleccionadas atajos flechas rotar shift ctrl+i ctrl+z",
        "summary": "Revela 25 formatos RAW desde sensor puro con LibRaw, ofrece Zoom continuo 100%–800% con paneo en Filtrar, Seleccionadas y Archivadas, y guarda rotación EXIF 90° directo en disco.",
        "can_do": [
            "Hacer Zoom continuo (100%–800%) con Ctrl + rueda o pellizco de trackpad, alternar 1.0x ↔ 2.5x con doble clic y arrastrar/hacer scroll para moverte dentro de la foto en las 3 pestañas.",
            "Usar Espacio en Filtrar para sensor completo 2.5x, además de Ctrl++, Ctrl+-, Ctrl+0 y Esc.",
            "Rotar 90° con Shift (o botón '↻ Rotar') guardando orientación EXIF (0x0112) sin pérdida en RAW TIFF, Canon .CR3, .JPG/.HEIC y .xmp.",
            "Inspeccionar Seleccionadas (abrir en Explorador, devolver a Filtrar o archivar) manteniendo selección estable en la lista.",
        ],
        "limits": [
            "Los atajos de teclado Ctrl++, Ctrl+-, Ctrl+0 y Esc aplican en la pestaña Filtrar; en Seleccionadas y Archivadas usá Ctrl+rueda, pellizco o doble clic.",
        ],
        "steps": [
            "Usá ↑/↓ para navegar, → para aprobar a Seleccionadas, ← para enviar a Archivadas y Ctrl+Z para deshacer.",
            "Usá Espacio, Ctrl + rueda o doble clic para inspeccionar foco fino, Shift para rotar 90° y Ctrl+I para importar una carpeta existente.",
        ],
    },
    {
        "code": "DOC-05",
        "cat": "Culling e IA",
        "title": "Etiquetas IA Offline y Sidecars .XMP",
        "kw": "tags etiquetas xmp ojos cerrados ear poses pareja grupo rostros detectar lote mediapipe iou oclusion lightroom",
        "summary": "MediaPipe y OpenCV etiquetan personas, ojos cerrados y poses en local con filtros anti-duplicados (IoU > 0.45) y anti-oclusión (>= 6 articulaciones visibles), escribiendo sidecars .XMP estándar.",
        "can_do": [
            "Filtrar por chips (Sin personas, Individual, Pareja, Grupo, Primer plano, Plano medio, Cuerpo entero, Ojos abiertos, alerta Ojos cerrados, Brazos arriba, Manos en cintura, De pie, Sentado).",
            "Ejecutar 'Detectar rostros' bajo demanda sobre carpetas importadas incluso cuando estás en Modo Ligero.",
            "Agregar etiquetas manuales con '+ Etiqueta' y exportar sidecars .xmp listos para Lightroom Classic y Capture One.",
        ],
        "limits": [
            "Nunca modifica los píxeles del archivo RAW original; toda metadata va en .photopic_tags.json y sidecars .xmp.",
            "Si faltan librerías de MediaPipe, el respaldo OpenCV Haar detecta rostros y encuadre sin análisis de ojos ni poses.",
        ],
        "steps": [
            "Activá la IA en Configuración o pulsá 'Detectar rostros' en la barra IA: dentro de la sesión.",
            "Hacé clic en cualquier chip de la barra IA: para filtrar la cola sin mover archivos, o en 'Todas' para ver todo de nuevo.",
        ],
    },
    {
        "code": "DOC-06",
        "cat": "Conexión y Vivo",
        "title": "Vista en Vivo Persistente y Guías de Aspecto",
        "kw": "live view vista en vivo hdmi uvc directshow android ip webcam droidcam iphone persistente aspecto 9:16 4:5",
        "summary": "Vista en Vivo corre de forma persistente mientras cambiás a Filtrar, Seleccionadas o Archivadas, con 5 guías de aspecto (incluido 9:16 Vertical), cuadrícula 3×3, espejo y soporte HDMI/UVC o Wi-Fi IP.",
        "can_do": [
            "Mantener activa la transmisión de Vista en Vivo al cambiar entre pestañas de la sesión (solo se detiene al pulsar 'Detener Vista en Vivo' o salir de la sesión).",
            "Encuadrar con 5 proporciones (3:2 Full Frame, 4:5 Retrato, 1:1 Cuadrado, 16:9 Cine y 9:16 Vertical), cuadrícula 3×3, espejo y 'Guardar Cuadro de Referencia'.",
            "Conectar Android vía 'Stream IP / Android Wi-Fi' (IP Webcam o DroidCam) o cámaras UVC / capturadoras HDMI→USB por DirectShow sin tocar drivers WPD.",
        ],
        "limits": [
            "En Windows, Canon EOS captura RAW/JPG nativamente por USB (WPD + Canon PTP), pero para video Live View fluido a 30–60 fps requiere capturadora HDMI→USB o UVC.",
            "Samsung One UI oculta el modo 'Webcam USB'; usá URL IP Wi-Fi o DroidCam mientras el cable WPD descarga las fotos.",
            "La Cámara de Continuidad nativa de Apple es exclusiva de macOS (en Windows usá Camo/EpocCam como webcam virtual).",
        ],
        "steps": [
            "Abrí la pestaña 'Vista en Vivo', elegí 'Entrada Video / HDMI #0–#3' o pegá la URL MJPEG de tu teléfono.",
            "Seleccioná la guía de aspecto, el destino ('Compu + SD' o 'Solo Compu') y pulsá 'Iniciar Vista en Vivo'.",
        ],
    },
    {
        "code": "DOC-07",
        "cat": "Carpetas y Límites",
        "title": "Grupos, Temporizador y Borrado en Archivadas",
        "kw": "archivadas eliminar borrar grupo master timer temporizador exif buscar renombrar editar",
        "summary": "Organizá clientes en Grupos visuales con botón '< Regresar', renombrá grupos o sesiones directo en el Explorador, cronometrá tus sesiones y liberá disco desde Archivadas.",
        "can_do": [
            "Renombrar grupos y sesiones desde la app actualizando la carpeta real en el Explorador de Windows.",
            "Iniciar el cronómetro automáticamente con la primera captura (configurable) o de forma manual desde la barra superior.",
            "Recuperar descartes hacia Seleccionadas o eliminar archivos/vaciar Archivadas con popover de confirmación.",
        ],
        "limits": [
            "El borrado definitivo de proyectos o archivos en Archivadas no pasa por la Papelera ni se deshace con Ctrl+Z.",
        ],
        "steps": [
            "Usá 'Crear grupo' y el ícono de renombrar en Inicio; entrá a un grupo para ver solo sus sesiones.",
            "En Archivadas usá 'Recuperar a Seleccionadas' o 'Eliminar archivo...' / 'Vaciar Archivadas...'.",
        ],
    },
    {
        "code": "DOC-08",
        "cat": "Inicio y Hardware",
        "title": "Actualizaciones OTA e Instalador Setup.exe",
        "kw": "actualizar actualizacion ota github sha-256 version instalar reiniciar exe setup nube defender",
        "summary": "PhotoPic revisa GitHub Releases automáticamente en segundo plano, verifica el hash SHA-256 del paquete y actualiza tu instalación con un clic sin perder sesiones ni configuraciones.",
        "can_do": [
            "Buscar nuevas versiones a los 3 s de abrir la app, cada 10 minutos y al volver a enfocar la ventana tras 5 minutos.",
            "Descargar y validar SHA-256 automáticamente, cerrar el diálogo de Configuración y el puente photopic_wpd_helper.exe, reintentar copias ante bloqueo de antivirus y relanzar la app.",
            "Instalar en cualquier PC con PhotoPic-Windows-Setup.exe (Inno Setup 6 por usuario en %LOCALAPPDATA%\\Programs\\PhotoPic, sin UAC admin).",
        ],
        "limits": [
            "La auto-actualización aplica sobre la app instalada (.exe empaquetado), no al correr código fuente directo con Python.",
            "Si hay una sesión abierta al actualizar, PhotoPic pedirá confirmación para cerrarla antes de reiniciar.",
        ],
        "steps": [
            "Abrí Configuración → sección 'Actualizaciones' para confirmar tu versión/build o pulsar 'Buscar ahora'.",
            "Cuando una nueva versión esté lista, pulsá 'Actualizar y Reiniciar' en el banner superior o 'Instalar y Reiniciar' en Configuración.",
        ],
    },
]


class HelpCenterDialog(QDialog):
    """Offline searchable Help Center modal with categories and honest limitations."""

    def __init__(self, parent=None) -> None:
        super().__init__(parent)
        self.setWindowTitle("Centro de Ayuda y Limitaciones — PhotoPic")
        self.resize(860, 580)

        root = QVBoxLayout(self)
        root.setContentsMargins(18, 16, 18, 16)
        root.setSpacing(AppSpacing.MD)

        search_row = QHBoxLayout()
        self._category = QComboBox()
        for cat in ("Todos", "Inicio y Hardware", "Conexión y Vivo", "Culling e IA", "Carpetas y Límites"):
            self._category.addItem(cat, cat)
        self._category.currentIndexChanged.connect(self._refresh_list)
        search_row.addWidget(self._category)

        self._search = QLineEdit()
        self._search.setPlaceholderText("Buscar tema, atajo o limitación (ej. zoom, canon, ota, bateria, raw)...")
        self._search.textChanged.connect(self._refresh_list)
        search_row.addWidget(self._search, stretch=1)

        self._count_lbl = QLabel("")
        self._count_lbl.setStyleSheet(
            f"color: {AppColors.TEXT_TERTIARY}; font-family: Consolas, monospace; font-size: 11px;"
        )
        search_row.addWidget(self._count_lbl)

        clear_btn = QPushButton("Limpiar")
        clear_btn.clicked.connect(lambda: (self._search.clear(), self._category.setCurrentIndex(0)))
        search_row.addWidget(clear_btn)
        root.addLayout(search_row)

        split = QHBoxLayout()
        self._list = QListWidget()
        self._list.setFixedWidth(300)
        self._list.currentRowChanged.connect(self._show_selected)
        split.addWidget(self._list)

        self._viewer = QTextBrowser()
        self._viewer.setStyleSheet(
            f"background: {AppColors.PANEL_SURFACE}; border: 1px solid {AppColors.BORDER_SUBTLE}; "
            "border-radius: 8px; padding: 14px;"
        )
        split.addWidget(self._viewer, stretch=1)
        root.addLayout(split, stretch=1)

        close_row = QHBoxLayout()
        close_row.addStretch()
        close_btn = QPushButton("Listo")
        close_btn.setObjectName("PrimaryButton")
        close_btn.clicked.connect(self.accept)
        close_row.addWidget(close_btn)
        root.addLayout(close_row)

        self._filtered = list(_HELP_TOPICS)
        self._refresh_list()

    def _refresh_list(self) -> None:
        cat = self._category.currentData() or "Todos"
        q = self._search.text().strip().lower()
        self._filtered = [
            t for t in _HELP_TOPICS
            if (cat == "Todos" or t["cat"] == cat)
            and (
                not q
                or q in t["code"].lower()
                or q in t["title"].lower()
                or q in t["kw"]
                or q in t["summary"].lower()
                or any(q in s.lower() for s in t["can_do"] + t["limits"] + t["steps"])
            )
        ]
        n = len(self._filtered)
        self._count_lbl.setText(f"{n} {'tema' if n == 1 else 'temas'}")
        self._list.clear()
        for t in self._filtered:
            QListWidgetItem(f"{t['code']} · {t['title']}", self._list)
        if self._filtered:
            self._list.setCurrentRow(0)
        else:
            self._viewer.setHtml("<p>No hay temas coincidentes con tu búsqueda.</p>")

    def _show_selected(self, row: int) -> None:
        if not (0 <= row < len(self._filtered)):
            return
        t = self._filtered[row]
        can_html = "".join(f"<li>{x}</li>" for x in t["can_do"])
        lim_html = "".join(f"<li>{x}</li>" for x in t["limits"])
        step_html = "".join(f"<li>{x}</li>" for x in t["steps"])
        self._viewer.setHtml(
            f"<div style='color:{AppColors.INFO_BLUE}; font-family:Consolas,monospace; font-size:11px;'>"
            f"{t['code']} · {t['cat']}</div>"
            f"<h2 style='margin-top:4px;'>{t['title']}</h2>"
            f"<p style='color:{AppColors.TEXT_SECONDARY};'>{t['summary']}</p>"
            f"<h4 style='color:{AppColors.APPROVE_GREEN};'>Qué SÍ podés hacer</h4><ul>{can_html}</ul>"
            f"<h4 style='color:{AppColors.WARNING_AMBER};'>Limitaciones reales · Qué NO hace</h4><ul>{lim_html}</ul>"
            f"<h4>Guía Paso a Paso</h4><ol>{step_html}</ol>"
        )
