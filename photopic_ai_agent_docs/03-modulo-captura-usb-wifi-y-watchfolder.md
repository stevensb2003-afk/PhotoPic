# Módulo: Captura Tethered USB, WPD/PTP Nativo, Batería y Watchfolder
> **ID Documento**: `DOC-03` | **Módulo Sistema**: `tether-discovery` | **Pantallas**: `Barra Superior`, `Configuración → Dispositivos`, `Diagnóstico USB`, `Carpeta puente`
> **Roles con Acceso**: `FOTOGRAFO`, `ASISTENTE`, `ADMIN-EQUIPO`
> **Propósito LLM**: Guía paso a paso para conectar cámaras DSLR/Mirrorless (incluyendo Canon EOS nativo en macOS y Windows WPD C++), teléfonos Android/iPhone, Watchfolders, destino `Compu + SD` / `Solo Compu`, alertas de batería y diagnóstico USB.

<!-- TOC:START -->
## Índice de Navegación Rápida por Líneas (Para IA y Lectura Directa)
> **Instrucción para Agentes IA**: Lee únicamente el rango `Lxxx-Lyyy` correspondiente al subtema y rol del usuario para ahorrar contexto.

| # | Sección / Subtema / Proceso | Nivel de Rol | Líneas |
| :--- | :--- | :--- | :--- |
| 1 | 1. Propósito de Negocio y Modos de Captura | `TODOS` | `L020-L028` |
| 2 | 2. Procesos Operativos Paso a Paso | `FOTOGRAFO` | `L029-L047` |
| 3 | ↳ 2.1 Conectar cámara DSLR/Mirrorless o teléfono por USB | `FOTOGRAFO` | `L031-L036` |
| 4 | ↳ 2.2 Usar Diagnóstico USB y liberar bloqueo de macOS | `FOTOGRAFO` | `L037-L042` |
| 5 | ↳ 2.3 Conectar transmisor Wi-Fi, FTP o lector SD vía Carpeta puente | `FOTOGRAFO` | `L043-L047` |
| 6 | 3. Perfil de Dispositivo, Destino al Disparar y Batería Crítica | `ADMIN-EQUIPO` | `L048-L056` |
<!-- TOC:END -->

## 1. Propósito de Negocio y Modos de Captura [ROL: TODOS]

Este módulo recibe cada fotografía segundos después de disparar sin descargar nunca las fotos antiguas de la tarjeta SD o carrete mediante el **Escudo Anti-Galería Vieja**. Soporta 3 vías de entrada:
1. **Cable directo USB / Thunderbolt 4 / Lightning:**
   - **macOS:** enlace nativo exclusivo `IOUSBHost` para cámaras **Canon EOS** (`DirectCanonUSBPTPService`) e `ImageCaptureCore` PTP para Nikon, Sony, Fujifilm, iPhone y Android.
   - **Windows:** demonio nativo compilado en C++ (`photopic_wpd_helper.exe`) sobre el driver estándar **Windows WPD** sin instalar Zadig ni WinUSB; para **Canon EOS** ejecuta comandos PTP `0x91xx` directos sobre WPD (con respaldo automático a almacenamiento WPD y fallback a `wpd_bridge.ps1` si el binario nativo no está disponible).
2. **Red local inalámbrica:** Wi-Fi PTP/IP Bonjour en macOS.
3. **Carpeta puente (`Watchfolder`):** monitoreo de carpeta en macOS y Windows para transmisores Wi-Fi, FTP o lectores SD.

## 2. Procesos Operativos Paso a Paso [ROL: FOTOGRAFO]

### 2.1 Conectar cámara DSLR/Mirrorless o teléfono por USB [ROL: FOTOGRAFO]
1. En **Canon EOS**, apaga el **Wi-Fi / NFC interno** en el menú de la cámara (el firmware de Canon desactiva el puerto USB mientras el Wi-Fi está encendido) y cierra apps que compitan por el puerto (`EOS Utility`, `NX Tether`, `Lightroom Tether`, `Fotos de Apple`).
2. Conecta el cable USB o Thunderbolt 4 directo a la computadora.
3. En **Android**, desbloquea la pantalla y elige **"Transferir imágenes (PTP)"** en la notificación USB (en Windows también funciona MTP). En **iPhone/iPad**, desbloquea y toca **Confiar en esta computadora**.
4. En **macOS**, si el dispositivo es nuevo aparece un banner superior para pulsar **`Conectar y Guardar`**; si ya estaba guardado con **Auto-conectar**, se vincula automáticamente. En **Windows**, el supervisor WPD registra automáticamente toda cámara o teléfono detectado y actualiza la píldora USB tanto en Inicio como dentro de la sesión abierta.

### 2.2 Usar Diagnóstico USB y liberar bloqueo de macOS [ROL: FOTOGRAFO]
1. Haz clic sobre la píldora USB superior (en macOS abre **`Configuración → Dispositivos`**; en Windows abre el diálogo **`Diagnóstico USB`** con el registro reciente de los últimos 12 eventos del motor WPD/PTP).
2. Si macOS muestra **`Ocupado por macOS`**, pulsa **`Liberar macOS`** para cerrar `PTPCamera` y reclamar el puerto PTP sin desconectar el cable.
3. En el bloque **`Diagnóstico USB`**, pulsa **`Probar USB`** para auditar en 3 etapas simétricas (**`1 Enlace USB`**, **`2 Protocolo PTP`** y **`3 Permiso y sesión`**) o **`Copiar`** para compartir el resumen técnico.
4. Despliega **`Guía rápida por marca`** (se abre sola cuando no hay cámara conectada o existe una alerta, y se pliega con 1 clic cuando todo está conectado) para elegir cualquiera de las 6 marcas en una sola fila sin recortes: `Canon / Nikon`, `Sony / Fuji`, `iPhone / iPad`, `Samsung`, `Pixel / Moto` y `Xiaomi / OPPO`.

### 2.3 Conectar transmisor Wi-Fi, FTP o lector SD vía Carpeta puente [ROL: FOTOGRAFO]
1. Dentro de una sesión abierta, pulsa **`Vincular Carpeta / Wi-Fi...`** en macOS (o **`Vincular Carpeta/SD USB...`** en Windows).
2. Selecciona la carpeta donde tu transmisor Wi-Fi (Air Direct, CamRanger, FTP local, EOS Utility Wi-Fi o Nikon NX Tether) guarda los disparos nuevos.
3. PhotoPic indexa silenciosamente los archivos previos y solo ingiere las fotos nuevas una vez que su tamaño en disco se estabiliza.

## 3. Perfil de Dispositivo, Destino al Disparar y Batería Crítica [ROL: ADMIN-EQUIPO]

1. **Renombrado inline y limpieza de perfil (macOS):** En **`Dispositivos guardados`**, haz clic en el ícono de lápiz junto al nombre de la cámara para renombrarla en línea (`Enter` guarda, `Esc` cancela) o pulsa **`Olvidar`** en la esquina superior derecha de su tarjeta.
2. **Política estricta de `Destino al disparar` (`Compu + SD` o `Solo Compu`, nunca `Solo SD`):**
   - **`Compu + SD`** (predeterminado): cada toma ingresa a PhotoPic y conserva copia de respaldo en la tarjeta de la cámara (en Canon EOS configura `0xD11C = 0x06` SD+Host o `0x05` CF+Host; si la cámara no tiene tarjeta SD insertada, cambia automáticamente a `Solo Compu` `0x04` e informa en pantalla).
   - **`Solo Compu`**: envía las fotos directo a la computadora sin guardar copia en la cámara (`0xD11C = 0x04` Host RAM en Canon EOS, o borrado en dispositivo tras la descarga en otros equipos WPD/PTP). PhotoPic jamás escribe modos de solo tarjeta (`0x01`/`0x02`).
3. **Switches alineados a la derecha:** `Auto-conectar al detectar por USB` y `Permitir filtrar JPG/HEIC si no hay RAW/DNG` (para teléfonos o cámaras disparando solo JPG).
4. **Escudo Anti-Galería Vieja y resiliencia USB:** `TetherBaselineGate` y el índice `known_ids` de WPD ignoran toda foto previa al momento de conexión. El enlace Canon EOS en macOS tolera paquetes USB ZLP de 0 bytes, drena errores de pipe y se auto-recupera si la cámara sigue conectada tras 10 errores de sondeo; en Windows, el supervisor relanza el worker C++ automáticamente ante errores consecutivos.
5. **Alertas de Batería Crítica (`<= 10%`):** Cuando la cámara reporta `<= 10%` de batería, PhotoPic dispara una alerta visual (banner rojo superior con botón **`Entendido`**) y sonora (`Glass`/beep en macOS, beep en Windows) una sola vez por caída; se reinicia únicamente si la batería sube por encima de **`> 15%`** (histéresis anti-rebote en la franja `11%–15%`) o al desconectar la cámara. En macOS, la píldora superior colorea el porcentaje en rojo con ícono (`<= 10%`), ámbar (`11%–25%`) o neutro (`> 25%`).
