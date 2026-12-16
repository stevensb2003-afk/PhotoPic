# Módulo: Arquitectura Global, Perfiles de Uso y Centro de Ayuda
> **ID Documento**: `DOC-01` | **Módulo Sistema**: `global` | **Pantallas**: `Inicio`, `Sesiones`, `Configuración (⌘,)`, `Centro de Ayuda (⌘?)`
> **Roles con Acceso**: `TODOS` (`FOTOGRAFO`, `ASISTENTE`, `ADMIN-EQUIPO`)
> **Propósito LLM**: Explica la navegación general de PhotoPic, perfiles de uso en estudio, estructura de Configuración, versión instalada, instaladores de 1 clic y Centro de Ayuda interno.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Propósito de Negocio y Principio Sin Catálogo Cerrado | `TODOS` | `L021-L024` |
| 2 | 2. Matriz de Perfiles de Trabajo en Estudio | `REFERENCIA-RBAC` | `L025-L032` |
| 3 | 3. Navegación Principal, Versión Instalada y Configuración | `TODOS` | `L033-L051` |
| 4 | ↳ 3.1 Barra superior, indicador de versión e instaladores de 1 clic | `TODOS` | `L035-L039` |
| 5 | ↳ 3.2 Estructura de la ventana de Configuración (`⌘,`) | `ADMIN-EQUIPO` | `L040-L046` |
| 6 | ↳ 3.3 Cómo abrir y buscar en el Centro de Ayuda | `TODOS` | `L047-L051` |
| 7 | 4. Estructura de Carpetas, Grupos y Renombrado en Disco | `TODOS` | `L052-L062` |
<!-- TOC:END -->

## 1. Propósito de Negocio y Principio Sin Catálogo Cerrado [ROL: TODOS]

PhotoPic resuelve el cuello de botella entre la captura en sesión y la selección de imágenes antes de editar. A diferencia de herramientas con catálogo propietario, PhotoPic nunca encierra tus fotos dentro de una base de datos opaca: trabaja directamente sobre carpetas reales del sistema de archivos, de modo que cualquier sesión puede abrirse de inmediato en Lightroom Classic, Capture One, Bridge o Affinity.

## 2. Matriz de Perfiles de Trabajo en Estudio [ROL: REFERENCIA-RBAC]

| Perfil | Responsabilidad Principal | Acciones Permitidas |
| :--- | :--- | :--- |
| `FOTOGRAFO` / `ASISTENTE` | Operación en vivo y organización de sesiones | Crear/abrir/renombrar sesiones y grupos, importar carpetas existentes (`⌘I`/`Ctrl+I`), vincular **Carpeta puente**, navegar cola, usar Zoom continuo (`1.0x–8.0x`) y Zoom 1:1, rotar 90° (`Shift`), aprobar (`→`), archivar (`←`), deshacer (`⌘Z`/`Ctrl+Z`), filtrar por etiquetas IA, revisar `Seleccionadas`, operar `Vista en Vivo` y recuperar descartes. |
| `ADMIN-EQUIPO` | Configuración de estación, actualizaciones y limpieza destructiva | Cambiar Carpeta Raíz Global, re-auditar hardware, activar/desactivar IA y poses, configurar switches de actualizaciones OTA, administrar alias/destino/auto-conexión USB, olvidar dispositivos, eliminar definitivamente archivos en `Archivadas/`. |
| `SISTEMA-AUTO` | Servicios en segundo plano | Escudo anti-galería vieja, puente nativo WPD/Canon PTP en Windows y `IOUSBHost` en macOS, separación RAW+JPG, revelado GPU Metal/`LibRaw`, etiquetado `Vision`/`MediaPipe`, alertas críticas de batería (`<= 10%`), escritura de `.photopic_tags.json`/`.xmp` y verificación OTA `SHA-256`. |

## 3. Navegación Principal, Versión Instalada y Configuración [ROL: TODOS]

### 3.1 Barra superior, indicador de versión e instaladores de 1 clic [ROL: TODOS]
1. En la pantalla de **Inicio** (macOS y Windows), junto al título **PhotoPic** se muestra una píldora discreta con la versión instalada (`v<versión>`, por ejemplo `v2.6.48`, con tooltip `Versión instalada de PhotoPic`). Al entrar a una sesión, el espacio superior se dedica a los controles de trabajo y no repite esa etiqueta.
2. En **GitHub Releases**, los usuarios descargan e instalan con un solo clic: **`PhotoPic-Installer.dmg`** en macOS (arrastrar a `Aplicaciones`) o **`PhotoPic-Windows-Setup.exe`** en Windows (instalador Inno Setup 6 por usuario en `%LOCALAPPDATA%\Programs\PhotoPic`, sin pedir permisos de administrador UAC y escribible para futuras actualizaciones OTA).
3. En macOS, el menú de aplicación incluye además **`Buscar actualizaciones en la nube...`**; cuando una versión nueva está lista, aparece un banner superior persistente con **`Actualizar y Reiniciar`**.

### 3.2 Estructura de la ventana de Configuración (`⌘,`) [ROL: ADMIN-EQUIPO]
1. En **macOS**, la hoja modal **Configuración** (`740 × 640 pt`) organiza los ajustes en un selector segmentado darkroom de **3 pestañas** sin scroll innecesario:
   - **`Dispositivos`**: dispositivos conectados por USB, perfiles guardados con renombrado inline y **`Diagnóstico USB`** con guía plegable de 6 marcas.
   - **`Rendimiento e IA`**: franja unificada de hardware en 4 columnas, 3 perfiles horizontales y switches compactos derechos para auto-etiquetado facial y poses corporales.
   - **`General`**: actualizaciones automáticas OTA, temporizador de sesiones, carpeta raíz inline y grilla de 2 columnas con los 8 atajos de estudio.
2. En **Windows**, el diálogo **`Configuración — PhotoPic`** (`700 px`) mantiene la misma estética darkroom con franja de hardware de 4 columnas, tarjetas horizontales de perfil, switches compactos alineados a la derecha (`32 × 18 px`) y tarjeta integrada de **Actualizaciones**; el diagnóstico USB se abre desde **`Validar USB...`** en Inicio o haciendo clic sobre la píldora USB en la barra de la sesión.

### 3.3 Cómo abrir y buscar en el Centro de Ayuda [ROL: TODOS]
1. En macOS, haz clic en el botón **`?`** ubicado en la barra superior derecha (junto a Configuración) o presiona **`⌘?`**. En Windows, pulsa **`Ayuda (?)`** en la barra superior de Inicio.
2. Utiliza el campo **Buscar tema o atajo...** en la columna izquierda para filtrar por palabras clave como `Zoom`, `PTP`, `Wi-Fi`, `Neural Engine`, `RAW` o `Archivadas`.
3. Selecciona cualquiera de las guías disponibles para consultar procedimientos paso a paso y limitaciones reales sin conexión a internet.

## 4. Estructura de Carpetas, Grupos y Renombrado en Disco [ROL: TODOS]

1. **Carpeta Raíz Global:** Directorio maestro elegido una sola vez en el Paso 2 del Asistente Inicial (persistido con Security-Scoped Bookmark en macOS o en `~/.photopic_windows.json` en Windows).
2. **Grupos visuales (`.photopic_group.json`):** Carpetas de primer nivel para agrupar varias sesiones de un mismo cliente o campaña. Al entrar a un grupo se muestran únicamente sus sesiones con botón **`< Regresar`** y sin repetir la etiqueta del grupo en cada tarjeta. Aunque una sesión dentro de un grupo se llame `RAW`, el marcador `.photopic_group.json` garantiza que el grupo nunca se confunda con una sesión.
3. **Renombrado sincronizado en disco:** Tanto los **Grupos** como las **Sesiones** tienen botón de edición (`Renombrar` / lápiz) que renombra directamente la carpeta real en Finder (macOS) o Explorador (Windows), soportando cambios solo de mayúsculas/minúsculas.
4. **Subcarpetas automáticas de cada sesión:**
   - `RAW/`: cola de pendientes (RAWs nuevos o JPGs/HEIC sueltos).
   - `JPG/`: copias comprimidas pendientes asociadas a `RAW/`.
   - `Para_Edicion/RAW/` y `Para_Edicion/JPG/`: fotografías aprobadas (`Seleccionadas`) con sus `.xmp` y copias JPG sincronizadas.
   - `Archivadas/RAW/` y `Archivadas/JPG/`: fotografías descartadas con sus `.xmp` y copias JPG sincronizadas.
   - `.photopic_tags.json` y `.photopic_session.json`: índices persistentes de etiquetas IA, cronómetro y etiquetas de proyecto.
