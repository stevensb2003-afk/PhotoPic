# Base Documental Funcional de PhotoPic (`v2.6.48`)
> **Propósito**: Documentación operativa estilo BRD paso a paso para el Centro de Ayuda interno y Agentes IA de soporte, cubriendo macOS (`Swift 6 / SwiftUI / IOUSBHost`) y Windows (`PySide6 Qt6 / WPD C++ nativo`).
> **Carpeta Exclusiva**: `photopic_ai_agent_docs/` (índice maestro en `00-CONTENT-TABLE.md`).

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Visión General del Sistema y Filosofía de Archivos | `TODOS` | `L015-L020` |
| 2 | 2. Cómo Usar esta Documentación | `TODOS` | `L021-L025` |
<!-- TOC:END -->

## 1. Visión General del Sistema y Filosofía de Archivos [ROL: TODOS]

PhotoPic es una aplicación de escritorio 100% offline para fotografía en estudio, disponible de forma nativa en macOS (`PhotoPic-Installer.dmg`, Apple Silicon) y Windows (`PhotoPic-Windows-Setup.exe`, instalador de 1 clic sin permisos de administrador). Recibe capturas en vivo desde cámaras DSLR/Mirrorless (incluyendo enlace directo `IOUSBHost` Canon EOS en macOS y puente nativo C++ WPD + Canon EOS PTP en Windows sin Zadig ni WinUSB), teléfonos Android/iPhone, cámaras de acción UVC o una **Carpeta puente**, y permite importar carpetas ya existentes en disco con **`Importar carpeta (⌘I / Ctrl+I)`** segregando pares **RAW + JPG** y disparando análisis facial IA por lotes.

El flujo de trabajo opera en los módulos **Filtrar**, **Vista en Vivo** (persistente entre pestañas), **Seleccionadas** y **Archivadas**, con Zoom continuo `1.0x–8.0x`, lupa 1:1 de píxel real, rotación persistente de 90° (`Shift`), alertas críticas de batería (`<= 10%`), configuración unificada en 3 pestañas (`Dispositivos`, `Rendimiento e IA`, `General`) y actualizaciones automáticas en la nube (GitHub Releases con verificación `SHA-256`). Todos los archivos se gestionan directamente en disco (`RAW/`, `JPG/`, `Para_Edicion/{RAW,JPG}` y `Archivadas/{RAW,JPG}`) sincronizando sidecars `.xmp`.

## 2. Cómo Usar esta Documentación [ROL: TODOS]

1. Consulta primero `00-CONTENT-TABLE.md` para localizar el documento exacto y el rango de líneas `Lxxx-Lyyy` correspondiente a tu consulta.
2. Verifica la etiqueta `[ROL: ...]` de cada sección para responder acorde al perfil del usuario (`FOTOGRAFO`, `ASISTENTE`, `ADMIN-EQUIPO`, `SISTEMA-AUTO` o `TODOS`).
3. Para el mapa exacto hacia archivos fuente Swift, Python, C++ y flujos de CI/empaquetado, revisa `07-mapa-capas-egm-referencia.md`.
