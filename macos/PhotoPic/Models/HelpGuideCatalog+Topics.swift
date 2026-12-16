import Foundation

extension HelpGuideCatalog {
    package static let allTopics: [HelpTopic] = [
        HelpTopic(
            id: "e2e-workflow",
            docCode: "DOC-01",
            category: .setupFlow,
            title: "Flujo de Trabajo",
            subtitle: "Del primer arranque a la entrega organizada",
            iconSystemName: "square.stack.3d.up",
            keywords: ["inicio", "e2e", "sesion", "carpeta raiz", "flujo", "lightroom", "dmg", "importar", "carpeta", "offline", "version"],
            summary: "PhotoPic no encierra tus fotos en un catálogo cerrado: trabaja directo sobre tus carpetas, segrega pares RAW + JPG tanto en vivo como al importar carpetas existentes, y sincroniza sidecars .xmp.",
            steps: [
                "1. En el Asistente Inicial confirmá el perfil recomendado en la franja de hardware de 4 columnas (Estudio Completo, Equilibrado o Modo Ligero).",
                "2. Elegí tu Carpeta Raíz Global donde vivirán tus grupos y sesiones (podés ver tu versión instalada junto al título PhotoPic en Inicio).",
                "3. Creá una sesión vacía con 'Nueva sesión' (⌘N) o usá 'Importar carpeta' (⌘I) para traer una carpeta existente de tu Mac: PhotoPic separa RAW/ y JPG/ en 2 pasadas y analiza rostros por lotes.",
                "4. Conectá tu cámara o teléfono por USB (o vinculá una Carpeta puente para transmisores Wi-Fi/FTP).",
                "5. Revisá nitidez con Zoom continuo (100%–800%) o Zoom 1:1 (Espacio), rotá 90° con Shift, aprobá hacia Seleccionadas (→) o descartá con ←."
            ],
            canDo: [
                "Importar carpetas ya guardadas en tu Mac (con o sin subcarpetas) para segregar RAW + JPG y detectar rostros, ojos cerrados y poses en lote.",
                "Abrir cualquier carpeta de sesión directo en Lightroom Classic, Capture One, Bridge o Affinity.",
                "Trabajar 100% sin internet en estudio y recibir actualizaciones verificadas con SHA-256 desde GitHub Cloud cuando haya conexión."
            ],
            limitations: [
                "PhotoPic no aplica revelado destructivo ni edición de color sobre el RAW (clasifica, rota orientación EXIF 0x0112, etiqueta y previsualiza en GPU).",
                "La compilación actual de macOS es nativa Apple Silicon (arm64)."
            ],
            tips: [
                "Hacé clic en cualquier parte de la tarjeta de una sesión para abrirla al instante."
            ]
        ),
        HelpTopic(
            id: "hardware-ai-mode",
            docCode: "DOC-02",
            category: .setupFlow,
            title: "Rendimiento, IA y Configuración",
            subtitle: "Neural Engine, 3 pestañas de ajustes y switches de IA",
            iconSystemName: "cpu",
            keywords: ["neural engine", "ram", "cpu", "metal", "lento", "apagar ia", "modo ligero", "equilibrado", "configuracion", "switches", "atajos", "poses"],
            summary: "El Apple Neural Engine (ANE) acelera rostros y poses en Apple Silicon (M1–M5). Configuración (⌘,) organiza todo en 3 pestañas claras: Dispositivos, Rendimiento e IA, y General.",
            steps: [
                "1. Abrí Configuración (⌘,) y elegí la pestaña 'Rendimiento e IA' para ver la franja unificada de 4 columnas (Chip, Neural Engine, Memoria y CPU, GPU Metal).",
                "2. Elegí tu perfil en las 3 tarjetas horizontales: Estudio Completo (GPU + rostros, ojos y poses 19 pts), Equilibrado (solo rostros y ojos) o Modo Ligero (0% IA).",
                "3. Activá o apagá los switches derechos de 'Auto-etiquetado IA de caras y personas al capturar' y su fila subordinada 'Incluir detección corporal de poses (19 puntos)' sin reiniciar la sesión.",
                "4. En la pestaña 'General' administrás Actualizaciones OTA, Temporizador automático, Carpeta raíz global (Finder / Cambiar…) y la grilla de 8 atajos en 2 columnas."
            ],
            canDo: [
                "Prender o apagar auto-etiquetado de caras y poses por separado en tiempo real; al apagar la IA se cancela al instante la cola pendiente.",
                "Re-auditar el hardware del Mac con un clic desde 'Re-auditar hardware' en el encabezado."
            ],
            limitations: [
                "Sin Neural Engine físico, activar poses corporales completas puede reducir el ritmo en ráfagas rápidas.",
                "La IA no identifica nombres propios (solo conteo de personas, encuadre, ojos abiertos/cerrados y postura)."
            ],
            tips: [
                "Apagar la IA nunca detiene el tethering USB ni el revelado RAW por Metal."
            ]
        ),
        HelpTopic(
            id: "usb-wifi-watchfolder",
            docCode: "DOC-03",
            category: .connectionsLive,
            title: "Conexión USB, Batería y Diagnóstico",
            subtitle: "USB directo, Compu + SD / Solo Compu, batería <= 10% y guía por marca",
            iconSystemName: "cable.connector",
            keywords: ["usb", "thunderbolt", "android", "ptp", "mtp", "iphone", "wifi", "bluetooth", "ptpcamera", "watchfolder", "carpeta puente", "ftp", "expert raw", "tethering", "canon", "sony", "validador", "diagnostico", "bateria", "destino", "sd"],
            summary: "Recibe capturas por cable USB-C/Thunderbolt 4, Bonjour PTP/IP o Carpeta puente, con destino estricto Compu + SD / Solo Compu, alerta crítica de batería <= 10% y Diagnóstico USB en 3 etapas.",
            steps: [
                "1. Canon EOS (70D y compatibles): apagá el Wi-Fi / NFC interno (bloquea el USB por firmware) y cerrá EOS Utility / Fotos; PhotoPic abre sesión exclusiva IOUSBHost con auto-recuperación y tolerancia ZLP.",
                "2. Sony / Fujifilm: poné Conexión USB en 'MTP' o 'PTP' (no Mass Storage). Android: elegí 'Transferir imágenes (PTP)' y tocá Permitir. iPhone: desbloqueá y tocá 'Confiar'.",
                "3. En Configuración → Dispositivos elegí el destino por cámara: 'Compu + SD' (0xD11C = 0x06/0x05; si no hay SD cambia solo a Compu) o 'Solo Compu' (0x04). PhotoPic nunca usa modos de solo SD.",
                "4. Hacé clic en el ícono de lápiz junto a tu cámara guardada para renombrarla en línea (Enter guarda, Esc cancela), o abrí 'Diagnóstico USB' para probar las 3 etapas y consultar la 'Guía rápida por marca' plegable (6 marcas sin recorte).",
                "5. Para transmisores Wi-Fi, FTP o lectores SD, vinculá una 'Carpeta puente' dentro de la sesión."
            ],
            canDo: [
                "Escudo Anti-Galería Vieja: nunca descarga fotos previas de la tarjeta SD o carrete; solo captura tomas posteriores a la conexión.",
                "Alertas críticas de batería <= 10%: muestra banner rojo superior + tono audible una sola vez (se reinicia al superar > 15% o desconectar) y colorea el porcentaje en la barra superior.",
                "Liberar bloqueos de macOS PTPCamera / Fotos con un clic ('Liberar macOS') y copiar el diagnóstico técnico."
            ],
            limitations: [
                "Bluetooth no tiene ancho de banda suficiente para transferir archivos RAW.",
                "En macOS, Android debe estar en modo PTP (no Solo carga ni USB Tethering); Samsung Expert RAW puede tardar ~40s frente a ~1s en Modo Pro (DNG)."
            ],
            tips: [
                "Cuando tu cámara ya está conectada y sana, la Guía rápida por marca se pliega automáticamente para mantener Dispositivos limpio y sin scroll."
            ]
        ),
        HelpTopic(
            id: "live-view-guide",
            docCode: "DOC-06",
            category: .connectionsLive,
            title: "Vista en Vivo Persistente y Flash",
            subtitle: "Stream vivo entre pestañas, bucle único Canon PTP y flash de zapata",
            iconSystemName: "camera.viewfinder",
            keywords: ["live view", "vista en vivo", "hdmi", "uvc", "gphoto2", "android", "iphone", "continuity", "ip webcam", "droidcam", "samsung", "dji", "osmo", "flash", "zapata", "ttl", "tft", "lcd", "espejo", "persistente"],
            summary: "Vista en Vivo permanece activa al cambiar entre Filtrar, Seleccionadas y Archivadas, usa un único bucle USB PTP sin colisiones durante descargas RAW y mantiene el espejo abajo (0xD1B0 = 0) fuera de Vista en Vivo para que tu flash de zapata dispare siempre.",
            steps: [
                "1. Canon EOS USB (espejo abajo por defecto): al conectar tu Canon, PhotoPic deja el espejo abajo (0xD1B0 = 0) para que tu visor óptico, botones físicos y flashes externos de zapata funcionen de forma nativa.",
                "2. Vista en Vivo sin bloqueos: al pulsar 'Iniciar Vista en Vivo', un único bucle USB prioriza siempre eventos y descargas (0x9116 → 0x101B → 0x9117) antes de pedir un cuadro EVF (0x9153), evitando bloqueos tras la primera foto. El stream sigue vivo al cambiar de pestaña hasta pulsar 'Detener Vivo'.",
                "3. Flash externo en zapata: dejá seleccionado 'Zapata Externa' (nunca levanta el flash pop-up interno). Si querés disparar con flash manual de 1 pin (Godox/Yongnuo) DURANTE Vista en Vivo en Canon 70D, poné en la cámara Menú Rojo 2 → Disparo LV silenc. → Desactivar; o pulsá 'Modo Flash Zapata (Bajar Espejo)' para bajar el espejo (0xD1B0 = 0) sin cortar el tethering.",
                "4. En lentes en Enfoque Manual (MF), el disparo remoto usa liberación inmediata sin esperar autofoco. Para DJI Osmo / HDMI / iPhone Continuidad usá 'UVC / HDMI'; para Android usá 'Wi-Fi IP'; para otras DSLRs existe modo opcional 'DSLR USB (gphoto2)'."
            ],
            canDo: [
                "Mantener el stream de encuadre 3×3, espejo y guías (3:2, 4:5, 16:9, 1:1) vivo mientras revisás tomas en Filtrar o Seleccionadas.",
                "Controlar Velocidad, Apertura, ISO, Balance de Blancos, Medición, Enfoque AF/MF, Zoom 1x/5x/10x y DOF en cámaras Canon compatibles, con candado explicativo cuando manda el dial físico.",
                "Guardar fotogramas de referencia rápidos y alternar el destino entre Compu + SD y Solo Compu desde la misma barra."
            ],
            limitations: [
                "iPhone, Android PTP y cámaras de acción (DJI Osmo / GoPro) no exponen control remoto de exposición ni flash por USB PTP.",
                "En Canon EOS 70D, un flash manual de 1 pin durante Vista en Vivo exige configurar en el cuerpo de la cámara Menú Rojo 2 → Disparo LV silenc. → Desactivar (o usar 'Modo Flash Zapata (Bajar Espejo)')."
            ],
            tips: [
                "Podés probar todo el panel de control Canon EOS 70D sin cámara conectada usando 'Ver demo interactiva'."
            ]
        ),
        HelpTopic(
            id: "culling-raw-folders",
            docCode: "DOC-04",
            category: .cullingAI,
            title: "Filtrar, Seleccionadas y Zoom",
            subtitle: "Zoom continuo 100%–800%, Zoom 1:1, rotación Shift y grillas precisas",
            iconSystemName: "plus.magnifyingglass",
            keywords: ["zoom", "1:1", "atajos", "flechas", "para_edicion", "seleccionadas", "raw", "jpg", "deshacer", "cmd+z", "formatos", "rotar", "shift", "vertical", "horizontal", "orientacion", "pellizco", "paneo"],
            summary: "Cada clasificación mueve en disco el RAW (+ .xmp) junto a su pareja JPG entre Filtrar, Seleccionadas y Archivadas en 36 formatos, con Zoom continuo 1.0x–8.0x, rotación EXIF Shift y selección exacta en grillas.",
            steps: [
                "1. ↑ y ↓: recorrer fotos pendientes sin mover archivos (también navega dentro de Seleccionadas y Archivadas).",
                "2. → o Edición →: aprueba hacia Seleccionadas (Para_Edicion/{RAW,JPG}). ← o ← Archivar: descarta hacia Archivadas/{RAW,JPG}.",
                "3. Zoom continuo (100%–800%): hacé pellizco de 2 dedos en trackpad o Ctrl/⌘ + rueda del mouse en Filtrar, Seleccionadas y Archivadas. Deslizá 2 dedos o arrastrá para moverte; al pasar 1.5x en Filtrar se precarga el sensor completo. Doble clic en Seleccionadas/Archivadas alterna 1.0x ↔ 2.5x (también hay cápsula - / % / + / Ajustar).",
                "4. Zoom 1:1 píxel real: pulsá Espacio o sostené clic (165 ms) + arrastrá como lupa instantánea; Esc restablece.",
                "5. Shift (toque rápido) o ↻ Rotar: rota 90° a la derecha guardando la orientación EXIF (0x0112) sin pérdida en RAW TIFF (.CR2/.DNG/.NEF/.ARW), Canon .CR3, .JPG/.HEIC y .xmp.",
                "6. En Seleccionadas podés inspeccionar tus elegidas con miniaturas acotadas que nunca desbordan clics en fotos verticales, abrirlas en Finder, devolverlas a Filtrar o archivarlas; ⌘Z deshace la última acción."
            ],
            canDo: [
                "Rotar sin pérdida archivos RAW y JPG guardando el cambio en disco para que Finder y Lightroom abran la foto ya derecha.",
                "Inspeccionar foco fino con Zoom continuo 100%–800% y Zoom 1:1 sin interpolación en Filtrar, Seleccionadas y Archivadas.",
                "Revelar 25 formatos RAW desde sensor puro (CIRAWFilter Metal en Mac / LibRaw en Windows)."
            ],
            limitations: [
                "Modelos de cámara recién lanzados pueden requerir actualizar macOS para decodificación nativa de su nuevo formato RAW.",
                "Es un estudio de captura y selección rápida, no un editor de revelado de color."
            ],
            tips: [
                "Activá 'Seguir última captura' a la derecha de la barra inferior para saltar directo a cada nueva toma."
            ]
        ),
        HelpTopic(
            id: "ai-tags-xmp",
            docCode: "DOC-05",
            category: .cullingAI,
            title: "Etiquetas IA y Lightroom",
            subtitle: "Caras deduplicadas, ojos cerrados, poses confiables y sidecars .XMP",
            iconSystemName: "tag",
            keywords: ["tags", "etiquetas", "xmp", "ojos cerrados", "ear", "poses", "pareja", "grupo", "finder", "rostros", "detectar", "lote", "iou"],
            summary: "La IA local analiza cada foto al instante o por lotes ('Detectar rostros') con filtros anti-duplicados y anti-oclusión, habilita chips de filtrado arriba y escribe sidecars .XMP estándar.",
            steps: [
                "1. Conteo y encuadre: Sin personas, Individual, Pareja, Grupo, Grupo grande, Primer plano, Plano medio, Cuerpo entero o Retrato (fusión anti-duplicados IoU > 0.45).",
                "2. Detección bilateral de ojos (EAR): marca 'Ojos abiertos' o alerta ámbar 'Ojos cerrados' solo cuando ambos ojos confirman cierre y el rostro no está de perfil extremo.",
                "3. Poses corporales confiables: exige >= 6 articulaciones visibles para etiquetar De pie, Sentado, Brazos arriba, Manos en cintura o Pose dinámica (> 18°).",
                "4. Si importaste una carpeta o estás en Modo Ligero, pulsá 'Detectar rostros' en la barra IA: para analizar todas las fotos pendientes bajo demanda.",
                "5. Agregá etiquetas propias con '+ Etiqueta' en Filtrar, Seleccionadas o Archivadas para organizar tus entregas."
            ],
            canDo: [
                "Exportar sidecars .xmp compatibles con Adobe Lightroom Classic, Camera Raw y Capture One.",
                "Sincronizar macOS Finder Tags automáticamente y marcar 'Rostro nítido' cuando la calidad facial >= 0.65."
            ],
            limitations: [
                "Nunca modifica los píxeles del RAW binario original; usa sidecars .xmp no destructivos.",
                "Personas de espaldas o muy pequeñas (< 5.5% de altura) pueden omitirse en la alerta de ojos para evitar falsos positivos."
            ],
            tips: [
                "El modo 'Equilibrado' conserva conteo de personas y alerta de ojos cerrados consumiendo menos batería."
            ]
        ),
        HelpTopic(
            id: "archived-cleanup",
            docCode: "DOC-07",
            category: .foldersLimits,
            title: "Grupos, Timer y Archivadas",
            subtitle: "Organización por cliente, cronómetro, inspector EXIF y borrado seguro",
            iconSystemName: "folder.badge.gearshape",
            keywords: ["archivar", "archivadas", "eliminar", "borrar", "grupo", "carpeta master", "timer", "temporizador", "exif", "etiquetas", "buscar", "renombrar", "editar"],
            summary: "Creá y renombrá Grupos y Sesiones directo en disco, medí automáticamente el tiempo de sesión y liberá espacio borrando descartes confirmados.",
            steps: [
                "1. En Inicio pulsá 'Crear grupo' para agrupar sesiones por cliente; hacé clic en el grupo para entrar y usá '< Regresar' para volver.",
                "2. Usá el ícono de lápiz en cualquier Grupo o Sesión para renombrar su carpeta real en Finder/Explorador.",
                "3. El cronómetro inicia solo con la primera captura (o manualmente arriba) y se guarda por sesión.",
                "4. En Archivadas podés revisar miniaturas con precisión de selección y Zoom continuo, usar 'Recuperar a Seleccionadas' o liberar disco con 'Eliminar archivo...' / 'Vaciar carpeta...'."
            ],
            canDo: [
                "Renombrar grupos y sesiones desde PhotoPic manteniendo 100% sincronizadas las carpetas reales en Finder y Explorador.",
                "Filtrar sesiones por texto, grupo o #etiqueta de proyecto.",
                "Proteger cada eliminación permanente con confirmación explícita en popover y bloqueo estricto fuera de Archivadas/."
            ],
            limitations: [
                "La eliminación permanente en Archivadas o proyectos no pasa por la Papelera ni admite ⌘Z."
            ],
            tips: [
                "En Configuración → General podés desactivar el inicio automático del temporizador si preferís cronometrar manual."
            ]
        ),
        HelpTopic(
            id: "cloud-ota-updates",
            docCode: "DOC-08",
            category: .setupFlow,
            title: "Actualizaciones OTA e Instaladores",
            subtitle: "Verificación SHA-256 automática, GitHub Releases y 1 clic",
            iconSystemName: "arrow.down.circle",
            keywords: ["actualizar", "actualizacion", "ota", "github", "sha-256", "version", "instalar", "reiniciar", "dmg", "exe", "setup", "nube"],
            summary: "PhotoPic consulta GitHub Releases automáticamente en segundo plano, valida la integridad criptográfica SHA-256 y la firma de la app, y actualiza con un solo clic sin perder tus sesiones.",
            steps: [
                "1. Chequeo automático: al abrir PhotoPic (a los 3 s), cada 10 minutos y al volver a enfocar la app tras 5 minutos, verifica si existe un build más reciente en GitHub Releases.",
                "2. Descarga segura: con los switches activos en Configuración → General → Actualizaciones, descarga en segundo plano y verifica el hash SHA-256 y la firma del paquete.",
                "3. Instalación en 1 clic: pulsá 'Actualizar y Reiniciar' en el banner superior o 'Instalar y Reiniciar' en Configuración → General (cierra ventanas modales automáticamente y relanza en ~2 s).",
                "4. Para instalar desde cero en otra compu, descargá 'PhotoPic-Installer.dmg' (macOS) o 'PhotoPic-Windows-Setup.exe' (Windows, sin permisos de administrador) directo desde GitHub Releases."
            ],
            canDo: [
                "Verificar manualmente en cualquier momento desde Configuración → General → 'Buscar ahora' o el menú 'Buscar actualizaciones en la nube...'.",
                "Realizar reemplazo atómico con respaldo y rollback automático si algo falla durante la copia.",
                "Operar 100% offline si no hay conexión a internet o si desactivás la búsqueda automática."
            ],
            limitations: [
                "La actualización automática requiere estar ejecutando la app instalada (.app en Aplicaciones o versión instalada en Windows), no una ejecución de desarrollo.",
                "Si tenés una sesión abierta al actualizar, PhotoPic te pedirá confirmación para cerrarla de forma segura antes de reiniciar."
            ],
            tips: [
                "Podés confirmar tu versión exacta en la píldora junto a 'PhotoPic' en Inicio o en Configuración → General (ej. v2.6.48 · build 48)."
            ]
        )
    ]
}
