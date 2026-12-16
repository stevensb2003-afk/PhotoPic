# Módulo: Automatizaciones, Actualizaciones OTA y Flujo End-to-End
> **ID Documento**: `DOC-05` | **Módulo Sistema**: `automations` | **Pantallas**: `Transversal`, `Banner OTA`, `Configuración → General`
> **Roles con Acceso**: `SISTEMA-AUTO`, `ADMIN-EQUIPO`, `TODOS`
> **Propósito LLM**: Documenta todas las reglas automáticas en segundo plano (ingesta RAW+JPG, importación, batería crítica y actualizaciones OTA con SHA-256) y el flujo End-to-End completo en estudio.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Automatizaciones en Segundo Plano | `SISTEMA-AUTO` | `L016-L039` |
| 2 | 2. Flujo End-to-End (E2E) Completo en Estudio | `TODOS` | `L040-L047` |
<!-- TOC:END -->

## 1. Automatizaciones en Segundo Plano [ROL: SISTEMA-AUTO]

1. **Separación automática RAW + JPG al ingresar (`SessionIngestRouter`):**
   - Todo RAW (25 extensiones soportadas) va a `Sesión/RAW/`.
   - Si ya había llegado antes una copia `.JPG` del mismo disparo en modo fallback móvil, se degrada automáticamente a `Sesión/JPG/`.
   - Si llega un `.JPG` tarde después de que su `.RAW` ya fue clasificado en `Para_Edicion/RAW/` o `Archivadas/RAW/`, el router lo envía directamente a `Para_Edicion/JPG/` o `Archivadas/JPG/`.
2. **Movimiento sincronizado de pares (`SessionFileManager+BucketSync`):**
   - Mover un RAW a `Para_Edicion` o `Archivadas` relocaliza simultáneamente: archivo RAW -> `<destino>/RAW/`, sidecar `.xmp` -> `<destino>/RAW/`, y contraparte JPG/HEIC -> `<destino>/JPG/`.
   - Deshacer (`⌘Z` / `Ctrl+Z`) revierte ambos archivos y el `.xmp` exactamente a su ubicación previa.
3. **Estabilidad de escritura en Watchfolder Wi-Fi/SD (`FolderWatchTetherService`):**
   - Espera un ciclo completo (`900 ms`) verificando que el tamaño en bytes del archivo no cambie antes de copiarlo e ingerirlo, evitando leer RAWs truncados durante transferencias inalámbricas.
4. **Resiliencia de cola en vivo (`CullingSessionViewModel`):**
   - Cuando entra un disparo nuevo mientras el usuario inspecciona una foto anterior, se agrega al final sin interrumpir la pantalla actual (a menos que esté activo **`Seguir última captura`**).
5. **Importación de carpetas existentes en 2 pasadas (`SessionFolderImporter`):**
   - Al elegir **`Importar carpeta` (`⌘I` / `Ctrl+I`)**, escanea la carpeta (omitiendo sesiones ya inicializadas y validando que origen y destino no se superpongan).
   - Pasada 1 empareja `RAW + JPG` dentro del mismo directorio; Pasada 2 empareja `RAW/` + `JPG/` entre subcarpetas separadas; Pasada 3 envía fotos comprimidas sueltas directo a `RAW/` (`Filtrar`).
   - Asigna sufijos sincronizados (`_2`) ante colisiones, conserva `.xmp` existentes, sugiere el nombre de la carpeta padre si se importa una subcarpeta genérica (`RAW`, `JPG`, `DCIM`, `Fotos`) y dispara detección facial IA en lote al abrir.
6. **Actualizaciones Automáticas en la Nube (Cloud OTA con verificación `SHA-256`):**
   - Consulta el manifiesto `latest.json` en GitHub Releases (`stevensb2003-afk/PhotoPic`) a los **3 segundos** de iniciar, cada **10 minutos** (`600 s`) y al volver a enfocar la ventana si pasaron al menos **5 minutos** (`300 s`) desde la última comprobación, comparando el número entero `buildNumber`.
   - Descarga el paquete OTA en segundo plano y valida su firma criptográfica **`SHA-256`** en bloques de `1 MiB` (en macOS valida además `CFBundleIdentifier` y `codesign --verify --deep --strict`, limpiando `com.apple.quarantine`).
   - Al pulsar **`Instalar y Reiniciar`** o **`Actualizar y Reiniciar`**, cierra automáticamente cualquier hoja modal abierta (evitando bloqueos de cierre desde Configuración), pide confirmación si hay una sesión activa, ejecuta un script desacoplado de reemplazo atómico (con respaldo `.backup` y rollback en macOS; deteniendo `photopic_wpd_helper.exe` con hasta 8 reintentos contra bloqueos de antivirus en Windows) y relanza la nueva versión.
7. **Alertas automáticas de batería crítica (`<= 10%`):**
   - Monitorea la telemetría de batería de la cámara conectada y dispara una alerta única (banner rojo + tono) al cruzar `<= 10%`, con histéresis de reinicio al superar `> 15%` o al desconectar el equipo.

## 2. Flujo End-to-End (E2E) Completo en Estudio [ROL: TODOS]

1. **Instalación de 1 clic:** Descargar desde GitHub Releases y abrir **`PhotoPic-Installer.dmg`** (macOS, arrastrar a `Aplicaciones`) o **`PhotoPic-Windows-Setup.exe`** (Windows Inno Setup 6 por usuario, sin UAC admin).
2. **Asistente Inicial:** Revisar la franja de hardware de 4 columnas, aceptar el perfil recomendado o elegir `Modo Ligero` y seleccionar la Carpeta Raíz Global.
3. **Conexión o Importación:** Conectar cámara DSLR/Mirrorless (nativo `IOUSBHost` en macOS o puente C++ WPD/Canon PTP en Windows) o teléfono en PTP por USB, vincular **`Carpeta puente`**, o importar una carpeta existente con **`Importar carpeta` (`⌘I` / `Ctrl+I`)**.
4. **Sesión y Grupos:** Organizar clientes con **`Crear grupo`**, crear con **`Nueva sesión`** (`⌘N` / `Ctrl+N`) o renombrar carpetas directo desde la interfaz.
5. **Vista en Vivo, Culling y Entrega:** Encuadrar en **`Vista en Vivo`** (que permanece activa al cambiar de pestaña), inspeccionar con Zoom continuo `1.0x–8.0x` o Zoom 1:1 (`Espacio`), rotar 90° persistente con **`Shift`**, filtrar por etiquetas IA (`Detectar rostros`), aprobar con `→` hacia **`Seleccionadas`** (`Para_Edicion/{RAW,JPG}`) y limpiar descartes desde **`Archivadas`** con el Popover de confirmación.
6. **Mantenimiento automático:** PhotoPic verifica y prepara nuevas versiones en segundo plano desde GitHub Releases y permite actualizar y reiniciar con un solo clic.
