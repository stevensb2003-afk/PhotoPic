# Módulo: Culling RAW GPU, Zoom Continuo, IA Offline y Archivadas
> **ID Documento**: `DOC-04` | **Módulo Sistema**: `culling-workspace` | **Pestañas**: `Filtrar`, `Seleccionadas`, `Archivadas`
> **Roles con Acceso**: `FOTOGRAFO`, `ASISTENTE` (culling/revisión/recuperación), `ADMIN-EQUIPO` (borrado definitivo)
> **Propósito LLM**: Explica paso a paso el visor RAW GPU, Zoom continuo `1.0x–8.0x` y Zoom 1:1, rotación persistente `Shift`, filtros IA con deduplicación y anti-oclusión, módulo `Seleccionadas` y borrado definitivo en `Archivadas`.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Visor Central RAW GPU, Zoom Continuo y Atajos de Estudio | `FOTOGRAFO` | `L023-L040` |
| 2 | 2. Filtros de IA Offline, Precisión Reforzada y Etiquetas Manuales | `FOTOGRAFO` | `L041-L056` |
| 3 | ↳ 2.1 Cómo filtrar por etiquetas IA y usar `Detectar rostros` | `FOTOGRAFO` | `L043-L047` |
| 4 | ↳ 2.2 Reglas de precisión anti-falsos positivos (macOS Vision y Windows MediaPipe) | `SISTEMA-AUTO` | `L048-L052` |
| 5 | ↳ 2.3 Cómo agregar etiquetas manuales y exportar `.xmp` | `FOTOGRAFO` | `L053-L056` |
| 6 | 3. Módulo `Seleccionadas` (`Para_Edicion`) y Precisión de Grilla | `FOTOGRAFO` | `L057-L062` |
| 7 | 4. Gestión de `Archivadas`: Recuperar o Eliminar Definitivamente | `ADMIN-EQUIPO` | `L063-L074` |
| 8 | ↳ 4.1 Recuperar una foto hacia `Seleccionadas` | `FOTOGRAFO` | `L065-L069` |
| 9 | ↳ 4.2 Eliminar una foto o vaciar `Archivadas` con Popover de confirmación | `ADMIN-EQUIPO` | `L070-L074` |
<!-- TOC:END -->

## 1. Visor Central RAW GPU, Zoom Continuo y Atajos de Estudio [ROL: FOTOGRAFO]

PhotoPic prohíbe usar miniaturas JPG incrustadas cuando existe un archivo RAW maestro: revela directamente desde el sensor mediante `CIRAWFilter` sobre Metal (macOS) o `LibRaw` (Windows).

| Atajo / Gesto | Acción | Efecto en Pantalla / Disco |
| :--- | :--- | :--- |
| **`↑` / `↓`** | Navegar cola pendiente | Cambia de foto sin mover archivos |
| **`→` / Swipe Derecha** | Aprobar foto | Mueve RAW (+ `.xmp`) a `Para_Edicion/RAW/` y su copia JPG a `Para_Edicion/JPG/` |
| **`←` / Swipe Izquierda** | Archivar foto | Mueve RAW (+ `.xmp`) a `Archivadas/RAW/` y su copia JPG a `Archivadas/JPG/` |
| **Pellizco trackpad / `Ctrl` o `⌘` + rueda** | Zoom continuo (`1.0x` a `8.0x`) | Amplía de `100%` a `800%` en `Filtrar`, `Seleccionadas` y `Archivadas`; en macOS `Filtrar`, al pasar `1.5x` precarga resolución completa del sensor |
| **Scroll dos dedos / Arrastrar ampliado** | Paneo libre dentro de la foto | Desplaza el encuadre dentro de los límites de la imagen ampliada sin disparar swipe accidental |
| **Doble clic (Seleccionadas, Archivadas y Windows)** | Alternar Zoom `1.0x ↔ 2.5x` | Salta instantáneamente al `250%` y vuelve a encajar con otro doble clic |
| **`Espacio` / Clic sostenido (`165 ms`)** | Zoom 1:1 píxel real (`100%`) / Lupa | En macOS `Filtrar` carga sensor completo sin interpolación; en Windows `Filtrar` activa sensor completo a `2.5x` (y soporta `Ctrl++`, `Ctrl+-`, `Ctrl+0`) |
| **`Esc` / botón `Esc` o `Ajustar`** | Salir de cualquier zoom | Devuelve el visor a `1.0x` centrado (en `Seleccionadas` y `Archivadas` de macOS también hay cápsula flotante `- / % / + / Ajustar`) |
| **`Shift` (toque rápido) / `↻ Rotar`** | Rotar 90° a la derecha | Guarda orientación EXIF (`0x0112`) sin pérdida directo en RAW (`.CR2/.DNG/.NEF/.ARW` o caja `CMT1` en `.CR3`), `.JPG/.HEIC`, par JPG asociado y `.xmp` |
| **`⌘I` / `Ctrl+I`** | Importar carpeta en la sesión | Escanea, segrega `RAW / JPG` y ejecuta detección facial IA en lote |
| **`⌘Z` / `Ctrl+Z`** | Deshacer última clasificación | Devuelve RAW (+ `.xmp`) y JPG juntos a su carpeta anterior |

## 2. Filtros de IA Offline, Precisión Reforzada y Etiquetas Manuales [ROL: FOTOGRAFO]

### 2.1 Cómo filtrar por etiquetas IA y usar `Detectar rostros` [ROL: FOTOGRAFO]
1. En la barra **`IA:`** sobre el visor aparecen los chips detectados (`Sin personas`, `1 persona` / `Individual`, `2 personas` / `Pareja`, `N personas` / `Grupo` o `Grupo grande`, `Primer plano`, `Plano medio`, `Cuerpo entero`, `Retrato`, `Ojos abiertos`, alerta ámbar `Ojos cerrados`, `Rostro nítido` en macOS, `Brazos arriba`, `Manos en cintura`, `De pie`, `Sentado` y `Pose dinámica` en macOS).
2. Si importaste una carpeta desde el disco o tenés activo el *Modo Ligero*, pulsá **`Detectar rostros`** para analizar por lotes todas las fotos pendientes bajo demanda (con barra de progreso visible).
3. Haz clic en cualquier chip para filtrar la vista sin mover archivos del disco; pulsa **`Todas`** para restaurar toda la cola.

### 2.2 Reglas de precisión anti-falsos positivos (macOS Vision y Windows MediaPipe) [ROL: SISTEMA-AUTO]
1. **Deduplicación de rostros (`IoU > 0.45`):** Tanto en macOS (`Vision` a `1280 px`, confianza `>= 0.62`) como en Windows (`MediaPipe` a `960 px`, confianza `>= 0.65`), las cajas faciales solapadas con intersección `IoU > 0.45` se fusionan para no duplicar el conteo de personas.
2. **Detección bilateral de parpadeo (EAR) con zona muerta:** Se omiten rostros pequeños (`< 5.5%` de altura) o girados de perfil; ambos ojos deben confirmar cierre (`< 0.125` en macOS, `< 0.16` en Windows) para emitir `Ojos cerrados`, evitando falsas alarmas por guiños o perfiles.
3. **Filtro anti-oclusión en poses corporales:** Solo se aceptan esqueletos con al menos **6 articulaciones confiables** (`>= 0.40` en macOS, `>= 0.55` de visibilidad en Windows), y cada gesto (`Brazos arriba`, `Manos en cintura`, `Sentado`/`De pie`) exige visibilidad real de muñecas, codos, hombros, caderas o rodillas.

### 2.3 Cómo agregar etiquetas manuales y exportar `.xmp` [ROL: FOTOGRAFO]
1. En el HUD derecho de la foto actual, pulsa **`+ Etiqueta`**, escribe el texto (ej. `Favorita`, `Novia`) y confirma.
2. La etiqueta se guarda al instante en `.photopic_tags.json`, se escribe en el sidecar `<foto>.xmp` junto al RAW (tanto en `Filtrar` como en `Seleccionadas` o `Archivadas`) y se aplica como Finder Tag en macOS.

## 3. Módulo `Seleccionadas` (`Para_Edicion`) y Precisión de Grilla [ROL: FOTOGRAFO]

1. Abre la pestaña **`Seleccionadas`** en la barra superior para revisar todas las tomas aprobadas con su badge `+JPG`, metadatos EXIF, etiquetas IA y Zoom continuo `1.0x–8.0x` en el panel derecho.
2. En macOS, cada miniatura de la grilla (`112 pt` de alto) se renderiza recortada dentro de un `Canvas` acotado (`BoundedFillThumbnailView`) sin desbordar su área de impacto, garantizando que fotos verticales nunca roben clics ni tooltips a filas vecinas. En Windows, la lista usa filas uniformes con selección estable al navegar.
3. Navega con **`↑` / `↓`**, rota con **`Shift`** o **`Rotar`**, abre la carpeta directo con **`Mostrar en Finder`** / **`Mostrar en Explorador`**, devuelve cualquier foto a la cola con **`Devolver a Filtrar`** o descártala con **`Mover a Archivadas`** (`←`).

## 4. Gestión de `Archivadas`: Recuperar o Eliminar Definitivamente [ROL: ADMIN-EQUIPO]

### 4.1 Recuperar una foto hacia `Seleccionadas` [ROL: FOTOGRAFO]
1. Abre la pestaña **`Archivadas`** en la barra superior de la sesión.
2. Selecciona la miniatura deseada (con la misma precisión de impacto acotado que `Seleccionadas`) o navega con `↑`/`↓` para inspeccionarla con Zoom continuo a la derecha; también podés rotarla con **`Shift`**.
3. Pulsa **`Recuperar a Seleccionadas`**: mueve el RAW (+ `.xmp`) a `Para_Edicion/RAW/` y su JPG a `Para_Edicion/JPG/`.

### 4.2 Eliminar una foto o vaciar `Archivadas` con Popover de confirmación [ROL: ADMIN-EQUIPO]
1. Para eliminar una sola foto descartada, selecciónala y pulsa **`Eliminar archivo...`**.
2. En el **Popover de confirmación**, revisa nombre y tamaño, decide si querés borrar también copias JPG asociadas y confirma con **`Eliminar para siempre`**.
3. Para liberar todo el espacio de descartes de la sesión, pulsa **`Vaciar carpeta...`** (`Vaciar Archivadas...` en Windows) y confirma en el Popover **`Vaciar (N)`**.
4. Por seguridad, `SessionArchiveCleaner` bloquea cualquier intento de borrado fuera de `Archivadas/` y limpia automáticamente la pila de `⌘Z` para las fotos eliminadas.
