# Índice Maestro de Navegación Documental (`CONTENT TABLE`)
> **ID Documento**: `DOC-00` | **Módulo Sistema**: `global-router` | **Rutas**: `Todas`
> **Roles con Acceso**: `Router Maestro para Agente IA Multi-Rol y Centro de Ayuda Interno`
> **Propósito LLM**: Tabla central de enrutamiento con módulos, perfiles operativos y coordenadas exactas `Lxxx-Lyyy`.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Protocolo de Lectura Eficiente por Perfil | `REFERENCIA-RBAC` | `L019-L024` |
| 2 | 2. Matriz Rápida de Módulos y Perfiles del Sistema | `REFERENCIA-RBAC` | `L025-L036` |
| 3 | 3. Directorio Global de Archivos y Coordenadas de Línea | `TODOS` | `L037-L078` |
| 4 | ↳ Catálogo Maestro de Archivos de Documentación | `TODOS` | `L040-L051` |
| 5 | ↳ Mapa Directo de Secciones `H2` y Coordenadas de Línea por Archivo | `TODOS` | `L052-L078` |
<!-- TOC:END -->

## 1. Protocolo de Lectura Eficiente por Perfil [ROL: REFERENCIA-RBAC]

1. Identifica si la consulta corresponde a operación en sesión (`FOTOGRAFO` / `ASISTENTE`), configuración de equipo/hardware (`ADMIN-EQUIPO`) o procesos automáticos en segundo plano (`SISTEMA-AUTO`).
2. Selecciona el archivo `DOC-XX` correspondiente en el Directorio Global de la Sección 3 y lee primero su tabla de contenido `<!-- TOC:START -->`.
3. Responde únicamente con pasos accionables reales presentes en la interfaz vigente de PhotoPic (`v2.6.48`).

## 2. Matriz Rápida de Módulos y Perfiles del Sistema [ROL: REFERENCIA-RBAC]

| Módulo ID | Nombre Comercial | Acceso Principal | Alcance Operativo (`FOTOGRAFO` / `ASISTENTE`) | Alcance Configuración (`ADMIN-EQUIPO`) | Documento |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `global` | Arquitectura, Configuración y Ayuda | Barra superior (`?` / `⌘?`, `Configuración`, versión `vX.Y.Z`) | Consultar guías, atajos, versión instalada y carpetas/grupos | Elegir Carpeta Raíz Global, actualizar OTA e instalar 1 clic | `01-arquitectura-global-y-perfiles.md` |
| `hardware` | Asistente, Rendimiento e IA y General | Primer arranque / `Configuración → Rendimiento e IA` y `General` | Ver franja de hardware, perfil activo y grilla de 8 atajos | Re-auditar hardware, switches de IA/poses, temporizador y OTA | `02-modulo-asistente-y-auditoria-hardware.md` |
| `tether` | Captura USB, WPD/PTP, Batería y Watchfolder | Píldora USB / `Configuración → Dispositivos` / `Carpeta puente` | Ver estado/batería (`<= 10%`), recibir disparos y diagnosticar USB | Renombrar alias, elegir `Compu + SD` / `Solo Compu`, liberar macOS | `03-modulo-captura-usb-wifi-y-watchfolder.md` |
| `culling` | Culling RAW, Zoom `1–8x`, IA y Archivadas | Pestañas `Filtrar`, `Seleccionadas` y `Archivadas` | Navegar, Zoom continuo/1:1, rotar `Shift`, aprobar, archivar, recuperar | Eliminar definitivamente o vaciar `Archivadas/` | `04-modulo-culling-raw-ia-y-archivadas.md` |
| `auto` | Automatizaciones, OTA Cloud y Flujo E2E | Segundo plano | N/A (automático al ingerir, clasificar y actualizar) | Activar/desactivar búsqueda y descarga OTA con `SHA-256` | `05-automatizaciones-flujos-y-carpetas.md` |
| `live-view` | Vista en Vivo Persistente, Flash y Límites | Pestaña `Vista en Vivo` | Encuadre `3×3`, espejo, guías, disparo PTP/MF y `Modo Espejo Abajo` | Configurar modo `gphoto2` (`brew install gphoto2`) o fuente HDMI/IP | `06-modulo-vista-en-vivo-y-limitaciones.md` |
| `egm-map` | Mapa de Capas EGM | Referencia técnica | N/A | N/A | `07-mapa-capas-egm-referencia.md` |

## 3. Directorio Global de Archivos y Coordenadas de Línea [ROL: TODOS]

<!-- MASTER-INDEX:START -->
### Catálogo Maestro de Archivos de Documentación

| Archivo | ID | Módulo Sistema | Líneas | Contenido Funcional Principal |
| :--- | :--- | :--- | :--- | :--- |
| `01-arquitectura-global-y-perfiles.md` | `DOC-01` | `global` | `62` | Explica la navegación general de PhotoPic, perfiles de uso en estudio, estructura de Configuración, versión instalada, instaladores de 1 clic y Centro de Ayuda interno. |
| `02-modulo-asistente-y-auditoria-hardware.md` | `DOC-02` | `hardware-auditor` | `64` | Detalla la auditoría de hardware (CPU, RAM, GPU Metal, Apple Neural Engine / MediaPipe), los perfiles horizontales, switches compactos de IA/poses y ajustes generales (OTA, temporizador, carpeta raíz y atajos). |
| `03-modulo-captura-usb-wifi-y-watchfolder.md` | `DOC-03` | `tether-discovery` | `56` | Guía paso a paso para conectar cámaras DSLR/Mirrorless (incluyendo Canon EOS nativo en macOS y Windows WPD C++), teléfonos Android/iPhone, Watchfolders, destino `Compu + SD` / `Solo Compu`, alertas de batería y diagnóstico USB. |
| `04-modulo-culling-raw-ia-y-archivadas.md` | `DOC-04` | `culling-workspace` | `74` | Explica paso a paso el visor RAW GPU, Zoom continuo `1.0x–8.0x` y Zoom 1:1, rotación persistente `Shift`, filtros IA con deduplicación y anti-oclusión, módulo `Seleccionadas` y borrado definitivo en `Archivadas`. |
| `05-automatizaciones-flujos-y-carpetas.md` | `DOC-05` | `automations` | `47` | Documenta todas las reglas automáticas en segundo plano (ingesta RAW+JPG, importación, batería crítica y actualizaciones OTA con SHA-256) y el flujo End-to-End completo en estudio. |
| `06-modulo-vista-en-vivo-y-limitaciones.md` | `DOC-06` | `live-view` | `52` | Documenta paso a paso la pestaña Vista en Vivo persistente en macOS y Windows, el bucle único USB PTP sin colisiones en Canon EOS, el modo espejo abajo (`0xD1B0 = 0`) para flash externo de zapata, guías de aspecto y la matriz honesta de capacidades. |
| `07-mapa-capas-egm-referencia.md` | `DOC-07` | `egm-reference` | `32` | Vincula cada documento funcional `DOC-XX` con las rutas exactas de código fuente en `macos/`, `windows/` y `.github/workflows/`. |

### Mapa Directo de Secciones `H2` y Coordenadas de Línea por Archivo

| Archivo Destino | Tema / Bloque Funcional | Nivel de Rol | Rango Exacto |
| :--- | :--- | :--- | :--- |
| `01-arquitectura-global-y-perfiles.md` | 1. Propósito de Negocio y Principio Sin Catálogo Cerrado | `TODOS` | `L021-L024` |
| `01-arquitectura-global-y-perfiles.md` | 2. Matriz de Perfiles de Trabajo en Estudio | `REFERENCIA-RBAC` | `L025-L032` |
| `01-arquitectura-global-y-perfiles.md` | 3. Navegación Principal, Versión Instalada y Configuración | `TODOS` | `L033-L051` |
| `01-arquitectura-global-y-perfiles.md` | 4. Estructura de Carpetas, Grupos y Renombrado en Disco | `TODOS` | `L052-L062` |
| `02-modulo-asistente-y-auditoria-hardware.md` | 1. Propósito y Origen del Motor Neural Engine | `TODOS` | `L021-L024` |
| `02-modulo-asistente-y-auditoria-hardware.md` | 2. Qué Inspecciona el Auditor en la Franja de Hardware | `SISTEMA-AUTO` | `L025-L032` |
| `02-modulo-asistente-y-auditoria-hardware.md` | 3. Reglas de Recomendación Automática de Perfiles | `SISTEMA-AUTO` | `L033-L039` |
| `02-modulo-asistente-y-auditoria-hardware.md` | 4. Procesos Paso a Paso en Asistente y Configuración | `ADMIN-EQUIPO` | `L040-L064` |
| `03-modulo-captura-usb-wifi-y-watchfolder.md` | 1. Propósito de Negocio y Modos de Captura | `TODOS` | `L020-L028` |
| `03-modulo-captura-usb-wifi-y-watchfolder.md` | 2. Procesos Operativos Paso a Paso | `FOTOGRAFO` | `L029-L047` |
| `03-modulo-captura-usb-wifi-y-watchfolder.md` | 3. Perfil de Dispositivo, Destino al Disparar y Batería Crítica | `ADMIN-EQUIPO` | `L048-L056` |
| `04-modulo-culling-raw-ia-y-archivadas.md` | 1. Visor Central RAW GPU, Zoom Continuo y Atajos de Estudio | `FOTOGRAFO` | `L023-L040` |
| `04-modulo-culling-raw-ia-y-archivadas.md` | 2. Filtros de IA Offline, Precisión Reforzada y Etiquetas Manuales | `FOTOGRAFO` | `L041-L056` |
| `04-modulo-culling-raw-ia-y-archivadas.md` | 3. Módulo `Seleccionadas` (`Para_Edicion`) y Precisión de Grilla | `FOTOGRAFO` | `L057-L062` |
| `04-modulo-culling-raw-ia-y-archivadas.md` | 4. Gestión de `Archivadas`: Recuperar o Eliminar Definitivamente | `ADMIN-EQUIPO` | `L063-L074` |
| `05-automatizaciones-flujos-y-carpetas.md` | 1. Automatizaciones en Segundo Plano | `SISTEMA-AUTO` | `L016-L039` |
| `05-automatizaciones-flujos-y-carpetas.md` | 2. Flujo End-to-End (E2E) Completo en Estudio | `TODOS` | `L040-L047` |
| `06-modulo-vista-en-vivo-y-limitaciones.md` | 1. Propósito de Negocio y Vista en Vivo Persistente | `TODOS` | `L020-L023` |
| `06-modulo-vista-en-vivo-y-limitaciones.md` | 2. Procesos Operativos Paso a Paso | `FOTOGRAFO` | `L024-L042` |
| `06-modulo-vista-en-vivo-y-limitaciones.md` | 3. Matriz Honesta de Capacidades y Limitaciones Reales | `TODOS` | `L043-L052` |
| `07-mapa-capas-egm-referencia.md` | 1. Mapa de Correspondencia Documentos vs Código Fuente | `REFERENCIA-RBAC` | `L016-L026` |
| `07-mapa-capas-egm-referencia.md` | 2. Invariantes de Arquitectura, Empaquetado e Indexación | `SISTEMA-AUTO` | `L027-L032` |
<!-- MASTER-INDEX:END -->
