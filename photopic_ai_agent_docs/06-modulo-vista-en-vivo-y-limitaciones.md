# Módulo: Vista en Vivo (Live View) Persistente, Flash y Limitaciones Reales
> **ID Documento**: `DOC-06` | **Módulo Sistema**: `live-view` | **Pestaña**: `Vista en Vivo`
> **Roles con Acceso**: `FOTOGRAFO`, `ASISTENTE` (`UVC/HDMI`, PTP y flash), `ADMIN-EQUIPO` (`gphoto2` opcional)
> **Propósito LLM**: Documenta paso a paso la pestaña Vista en Vivo persistente en macOS y Windows, el bucle único USB PTP sin colisiones en Canon EOS, el modo espejo abajo (`0xD1B0 = 0`) para flash externo de zapata, guías de aspecto y la matriz honesta de capacidades.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Propósito de Negocio y Vista en Vivo Persistente | `TODOS` | `L020-L023` |
| 2 | 2. Procesos Operativos Paso a Paso | `FOTOGRAFO` | `L024-L042` |
| 3 | ↳ 2.1 Vista en Vivo UVC / Capturadora HDMI-USB o MJPEG IP (macOS y Windows) | `FOTOGRAFO` | `L026-L033` |
| 4 | ↳ 2.2 Canon EOS USB Directo, Bucle Único EVF y Flash de Zapata Externa (macOS) | `FOTOGRAFO` | `L034-L038` |
| 5 | ↳ 2.3 Modo DSLR USB alternativo con `gphoto2` (solo macOS) | `ADMIN-EQUIPO` | `L039-L042` |
| 6 | 3. Matriz Honesta de Capacidades y Limitaciones Reales | `TODOS` | `L043-L052` |
<!-- TOC:END -->

## 1. Propósito de Negocio y Vista en Vivo Persistente [ROL: TODOS]

Permite evaluar encuadre, cuadrícula `3×3`, guías de aspecto y simetría espejo en tiempo real **antes** de disparar sin interferir con la descarga de archivos RAW. Tanto en **macOS** como en **Windows**, la Vista en Vivo es **persistente entre pestañas**: puedes pasar a `Filtrar`, `Seleccionadas` o `Archivadas` para revisar fotos recién tomadas mientras la transmisión sigue viva (en macOS la pestaña `Vista en Vivo` muestra un punto verde pulsante). La transmisión solo se detiene al pulsar **`Detener Vivo`** / **`Detener Vista en Vivo`**, cambiar el motor de puente en la barra o cerrar la sesión.

## 2. Procesos Operativos Paso a Paso [ROL: FOTOGRAFO]

### 2.1 Vista en Vivo UVC / Capturadora HDMI-USB o MJPEG IP (macOS y Windows) [ROL: FOTOGRAFO]
1. Abre cualquier sesión y entra a la pestaña superior **`Vista en Vivo`**.
2. Conecta tu cámara por **USB Streaming (UVC)**, capturadora **HDMI → USB-C**, o ingresa una URL de cámara **Wi-Fi IP (MJPEG)**.
3. Selecciona la fuente (`AVFoundation` en macOS; `Entrada Video / HDMI #0–#3` o URL MJPEG en Windows), activa **`Cuadrícula 3×3`**, **`Espejo`** o la guía de aspecto deseada y pulsa **`Iniciar Vista en Vivo`**:
   - **macOS:** `Sin recorte`, `3:2 Full Frame`, `4:5 Retrato`, `16:9 Cine` y `1:1 Cuadrado`.
   - **Windows:** `3:2 Full Frame`, `4:5 Retrato`, `1:1 Cuadrado`, `16:9 Cine` y `9:16 Vertical` (con máscara semitransparente y borde de recorte).
4. Para guardar un fotograma de referencia de encuadre, pulsa **`Guardar Cuadro de Referencia`**. Desde esta misma pestaña también podés alternar el destino de captura entre **`Compu + SD`** y **`Solo Compu`**.

### 2.2 Canon EOS USB Directo, Bucle Único EVF y Flash de Zapata Externa (macOS) [ROL: FOTOGRAFO]
1. Con una Canon EOS conectada por cable USB en macOS, el modo **`USB PTP Directo`** mantiene el espejo abajo por defecto (`0xD1B0 = 0`, jamás fuerza `0xD1B0 = 1` TFT con espejo arriba) para que el visor óptico, menús y flashes externos de zapata funcionen de forma nativa. Al iniciar Vista en Vivo transmite EVF (`0x9153`) y expone controles remotos (`ISO`, `Tv`, `Av`, `WB`) junto al botón de disparo remoto (en `MF` usa `RemoteReleaseOn(2, 1)` sin esperar autofoco).
2. **Bucle único USB PTP sin colisiones (`0x9116 → 0x101B → 0x9117 → 0x9153`):** Un solo bucle por cámara prioriza siempre leer eventos `0x9116` (sin descartar jamás handles `0xC186`), descarga cada captura con `0x101B` en bloques de `1 MB`, cierra obligatoriamente la RAM de la cámara con `0x9117` (o `0x9118` en error), refresca `0x911A` (`PCHDDCapacity`) cada 5 tomas RAM y solo pide un frame `0x9153` cuando la cámara está libre. Además deduplica dobles eventos `0xC186`/`0xC181` en modo `Compu + SD` (`0x06`) y nunca llama `clearStall()` en timeouts normales.
3. **Protección y disparo de flash externo de zapata (`Zapata Externa` / `Sin Flash` / `Interno`):** Por defecto selecciona **`Zapata Externa`** sin levantar nunca el flash integrado (`0x9131` solo se dispara si el usuario pulsa el botón manual en modo `Interno`) y sin escribir el registro de solo lectura `0xD1DC`. Al conectar y al detener Vista en Vivo (o pulsar **`Modo Flash Zapata (Bajar Espejo)`**), mantiene `0xD1B0 = 0` (espejo abajo) con tethering activo. Si el fotógrafo dispara con flash manual de 1 pin (Godox/Yongnuo) **durante** Vista en Vivo en Canon EOS 70D, debe desactivar `Menú Rojo 2 → Disparo LV silenc. → Desactivar` en el cuerpo de la cámara.

### 2.3 Modo DSLR USB alternativo con `gphoto2` (solo macOS) [ROL: ADMIN-EQUIPO]
1. Si usás una DSLR no-Canon sin HDMI ni UVC en macOS, instala `gphoto2` (`brew install gphoto2`).
2. Selecciona **`DSLR USB (gphoto2)`** en la barra de `Vista en Vivo` y pulsa **`Iniciar Vista en Vivo`** (cede temporalmente el puerto USB y devuelve `ImageCaptureCore` automáticamente al detener).

## 3. Matriz Honesta de Capacidades y Limitaciones Reales [ROL: TODOS]

| Capacidad / Escenario | macOS (`v2.6.49`) | Windows (`v2.6.49`) | Motivo Técnico Exacto |
| :--- | :--- | :--- | :--- |
| **Captura Tethered Canon EOS USB (70D y similares)** | Nativo vía `IOUSBHost` (`DirectCanonUSBPTPService`), sin catalogar SD | Nativo vía demonio C++ WPD + Canon PTP (`photopic_wpd_helper.exe`), sin Zadig/WinUSB | Ambos abren sesión PTP `0x9114`/`0x9115`, aplican `Compu + SD` (`0x06`/`0x05`) o `Solo Compu` (`0x04`), descargan con `0x101B`+`0x9117` y dejan el espejo abajo (`0xD1B0 = 0`) para visor óptico y flash externo. |
| **Vista en Vivo EVF por 1 cable USB (Canon EOS)** | Nativo (`0x9153`) con time-slicing, diales y `Modo Espejo Abajo` | Requiere capturadora **HDMI → USB** o **UVC** (`OpenCV DirectShow`) | El puente C++ Windows prioriza tethering RAW/JPG estable sobre WPD estándar; para video fluido 30–60 fps en Windows se usa HDMI/UVC o MJPEG IP. |
| **DJI Osmo / GoPro / iPhone / Android** | `UVC / HDMI`, Continuity Camera o `Wi-Fi IP` (panel adaptativo sin diales DSLR) | Nativo (`OpenCV DirectShow` o URL MJPEG IP) | Ninguno expone diales de exposición ni flash por USB PTP; la UI se adapta a sus capacidades reales. |
| **Transferencia RAW en vivo por Bluetooth** | No soportado | No soportado | Bluetooth carece de ancho de banda para RAWs; requiere USB, Bonjour PTP/IP o Carpeta puente. |
| **Android por cable en modo MTP** | Requiere modo **PTP** | Soporta **WPD / MTP y PTP** | macOS `ImageCaptureCore` solo enumera PTP; el demonio WPD nativo de Windows opera sobre ambos. |
| **Edición destructiva / revelados permanentes** | Solo previsualización GPU + tags `.xmp` + EXIF `0x0112` | Solo previsualización LibRaw + tags `.xmp` + EXIF `0x0112` | PhotoPic clasifica entre Filtrar, Seleccionadas y Archivadas; no sustituye a Lightroom, Capture One ni Affinity. |
