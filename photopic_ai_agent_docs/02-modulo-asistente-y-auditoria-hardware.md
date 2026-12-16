# Módulo: Asistente Guiado Inicial, Rendimiento e IA y Ajustes Generales
> **ID Documento**: `DOC-02` | **Módulo Sistema**: `hardware-auditor` | **Pantallas**: `Asistente Inicial`, `Configuración → Rendimiento e IA`, `Configuración → General`
> **Roles con Acceso**: `ADMIN-EQUIPO` (configuración), `TODOS` (consulta de perfil y atajos)
> **Propósito LLM**: Detalla la auditoría de hardware (CPU, RAM, GPU Metal, Apple Neural Engine / MediaPipe), los perfiles horizontales, switches compactos de IA/poses y ajustes generales (OTA, temporizador, carpeta raíz y atajos).

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Propósito y Origen del Motor Neural Engine | `TODOS` | `L021-L024` |
| 2 | 2. Qué Inspecciona el Auditor en la Franja de Hardware | `SISTEMA-AUTO` | `L025-L032` |
| 3 | 3. Reglas de Recomendación Automática de Perfiles | `SISTEMA-AUTO` | `L033-L039` |
| 4 | 4. Procesos Paso a Paso en Asistente y Configuración | `ADMIN-EQUIPO` | `L040-L064` |
| 5 | ↳ 4.1 Cómo completar el Asistente Guiado Inicial | `ADMIN-EQUIPO` | `L042-L047` |
| 6 | ↳ 4.2 Cómo prender, apagar la IA o re-auditar en vivo | `ADMIN-EQUIPO` | `L048-L055` |
| 7 | ↳ 4.3 Cómo administrar Actualizaciones, Temporizador, Carpeta Raíz y Atajos (`General`) | `ADMIN-EQUIPO` | `L056-L064` |
<!-- TOC:END -->

## 1. Propósito y Origen del Motor Neural Engine [ROL: TODOS]

El **Apple Neural Engine (ANE)** es un acelerador físico integrado en los chips Apple Silicon (M1–M5), no una descarga externa. En macOS, `Vision.framework` despacha la detección de rostros y poses sobre ese bloque físico cuando existe; en Macs Intel (sin ANE) o PCs Windows (`MediaPipe`/OpenCV), la inferencia corre en CPU/GPU. Para evitar lentitud en equipos modestos, PhotoPic audita el hardware al arrancar y permite regular o apagar la IA en vivo.

## 2. Qué Inspecciona el Auditor en la Franja de Hardware [ROL: SISTEMA-AUTO]

Tanto el Asistente Inicial como **`Configuración → Rendimiento e IA`** muestran una **franja horizontal unificada de 4 columnas** separadas por divisores finos (sin duplicar el nombre del chip en Apple Silicon):
1. **Chip / Procesador:** En macOS distingue `Apple Silicon (arm64)` vs `Intel (x86_64)`; en Windows muestra procesador y arquitectura `x64`.
2. **Neural Engine / MediaPipe:** En macOS indica con punto semántico si el ANE físico está `Activo` o si corre en CPU/GPU; en Windows reporta el estado de `MediaPipe`.
3. **Memoria y CPU:** Muestra RAM física en GB y núcleos activos, indicando si el equipo es apto para `Cola RAW + IA` (`>= 12 GB`) o conviene perfil ligero/equilibrado.
4. **GPU Metal / OpenCV:** En macOS indica si la aceleración `CIRAWFilter` en Metal está `Activa` (mostrando el nombre dedicado de GPU solo cuando difiere del chip principal); en Windows reporta disponibilidad de `OpenCV`.

## 3. Reglas de Recomendación Automática de Perfiles [ROL: SISTEMA-AUTO]

Los 3 perfiles se muestran en una **grilla horizontal de 3 tarjetas** de altura igualada, destacando con punto verde **`Recomendado para tu equipo`** (o **`Recomendado para tu PC`** en Windows):
1. **Estudio Completo:** Recomendado en Apple Silicon con Neural Engine y `>= 12 GB` de RAM (o Windows con `MediaPipe`, `>= 12 GB` de RAM y `>= 6` núcleos). Activa revelado RAW en GPU (`2400 px` viewport en macOS), conteo de personas, rostros, parpadeo y poses corporales de 19 puntos.
2. **Equilibrado:** Recomendado en Macs Intel sin Neural Engine o equipos con `8–11 GB` de RAM. Mantiene revelado RAW GPU (`1920 px` viewport) y detección rápida de rostros y ojos, omitiendo el esqueleto corporal pesado.
3. **Modo Ligero:** Recomendado cuando RAM `< 8 GB`, núcleos `< 4`, sin GPU Metal o sin `MediaPipe`/`OpenCV` en Windows. Desactiva toda la IA en segundo plano y reduce el viewport (`1600 px` en macOS, `1280 px` en Windows).

## 4. Procesos Paso a Paso en Asistente y Configuración [ROL: ADMIN-EQUIPO]

### 4.1 Cómo completar el Asistente Guiado Inicial [ROL: ADMIN-EQUIPO]
1. Al abrir PhotoPic por primera vez, revisa la franja **`Equipo detectado`** de 4 columnas en el **Paso 1: Auditoría de Capacidad**.
2. Acepta la tarjeta de perfil recomendada o haz clic en **`Equilibrado`** o **`Modo Ligero`**.
3. Ajusta los switches compactos derechos integrados debajo de los perfiles si deseás conservar detección facial sin poses corporales.
4. Pulsa **`Continuar al Paso 2 →`**, revisa el esquema de subcarpetas (`Para_Edicion/{RAW,JPG}` y `Archivadas/{RAW,JPG}`) y selecciona la Carpeta Raíz Global para entrar al estudio.

### 4.2 Cómo prender, apagar la IA o re-auditar en vivo [ROL: ADMIN-EQUIPO]
1. Abre **Configuración (`⌘,`) → pestaña `Rendimiento e IA`** (en Windows, botón de Configuración en Inicio).
2. Elige cualquiera de las 3 tarjetas horizontales o usa los switches compactos alineados a la derecha:
   - **`Auto-etiquetado IA de caras y personas al capturar`**: activa o pausa toda la clasificación automática en segundo plano.
   - **`Incluir detección corporal de poses (19 puntos)`** (en Windows: `MediaPipe Pose`): fila subordinada con guía lateral; si apagas el switch superior o seleccionas `Modo Ligero`, se desactiva y atenúa automáticamente.
3. En macOS, el cambio aplica de inmediato sobre la sesión abierta sin reiniciarla (si apagas la IA, se cancela la cola pendiente). En Windows, confirma con **`Aplicar cambios`**.
4. Para re-evaluar el hardware en macOS, pulsa la acción discreta **`Re-auditar hardware`** en la esquina superior derecha de `Equipo detectado`.

### 4.3 Cómo administrar Actualizaciones, Temporizador, Carpeta Raíz y Atajos (`General`) [ROL: ADMIN-EQUIPO]
1. Abre **Configuración (`⌘,`) → pestaña `General`** (en Windows, la tarjeta **`Actualizaciones`** y el switch del temporizador están integrados en el mismo diálogo de Configuración).
2. En **Actualizaciones** (con versión y build en texto mono limpio, ej. `v2.6.48 (build 48)`):
   - Activa o desactiva **`Buscar nuevas versiones automáticamente`** y (en macOS) la fila subordinada **`Descargar y verificar (SHA-256) en segundo plano`**.
   - Pulsa **`Buscar ahora`** para consultar GitHub Releases al instante; si hay una compilación verificada lista, pulsa **`Instalar y Reiniciar`**.
3. En **Sesiones y almacenamiento**:
   - Activa o desactiva **`Auto-iniciar temporizador con la primera foto`** (arranca el reloj usando la hora de captura de la primera foto en vivo).
   - En **`Carpeta raíz global`**, inspecciona la ruta en línea y usa **`Finder`** para abrirla o **`Cambiar…`** para elegir otra carpeta maestra.
4. En **Atajos de teclado y gestos** (macOS), consulta la grilla compacta de 2 columnas con los **8 atajos principales**: `↑`/`↓` (navegar), `→` (aprobar), `←` (archivar), `⌘Z` (deshacer), `Espacio` (Zoom 1:1), `Clic + Arrastrar` (lupa 1:1), `Shift` (rotar 90°) y `⌘I` (importar carpeta).
