# Guía de Instalación y Uso — Windows 10 / 11 (x64)

La edición de **PhotoPic para Windows** comparte el mismo esquema de carpetas (`RAW/`, `JPG/`, `Para_Edicion/`, `Archivadas/`), los mismos 36 formatos, la misma protección anti-galería antigua y el mismo formato `.photopic_tags.json` + sidecars `.xmp` que la versión de macOS.

---

## 1. Requisitos del Sistema y Asistente Inicial
- Windows 10 u 11 (64 bits).
- **Opción A (Instalador directo 1 clic — Recomendado):** Descargá [**PhotoPic-Windows-Setup.exe**](https://github.com/stevensb2003-afk/PhotoPic/releases/latest/download/PhotoPic-Windows-Setup.exe) desde **GitHub Releases**, hacé doble clic → **Siguiente** → **Instalar** (no requiere descomprimir `.zip` ni permisos de administrador, y habilita actualizaciones automáticas OTA).
- **Opción B (Desde código fuente):** Python 3.10 – 3.12.
- En el primer arranque, el **Asistente de Instalación Inicial** detecta CPU, núcleos, memoria RAM (`GlobalMemoryStatusEx`) y librerías IA instaladas para recomendar entre **Estudio Completo**, **Equilibrado** o **Modo Ligero (Sin IA)**. Podés reabrir este panel desde **"Rendimiento e IA..."** en la barra superior o borrar descartes en `Archivadas` con el Popover de confirmación (**`Eliminar archivo...`** / **`Vaciar Archivadas...`**).

---

## 2. Ejecutar o Compilar `PhotoPic.exe` desde Código Fuente

```powershell
cd windows
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt

# Ejecutar la aplicación directamente
python -m photopic_win.main
```

Para generar el ejecutable independiente **`dist\PhotoPic-Windows\PhotoPic.exe`** con el ícono nativo `AppIcon.ico`:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\windows\scripts\build_windows_exe.ps1
```

---

## 3. Tethering en Windows (WPD USB + Watchfolder / Tarjeta SD)

1. **Cámaras Canon EOS (70D, 80D, 90D, Rebel, 5D, 6D, serie R) por USB:** PhotoPic incluye el motor nativo **`photopic_wpd_helper.exe`** que habla **Canon EOS PTP directo sobre el driver estándar Windows WPD** (sin instalar Zadig ni WinUSB), soportando **`Compu + SD`** y **`Solo Compu`**, lectura de batería en tiempo real y descarga instantánea al disparar (apagá el Wi-Fi interno en la cámara y cerrá EOS Utility / Lightroom antes de conectar).
2. **Nikon, Sony, Fujifilm, Android y iPhone por USB:** El mismo motor nativo WPD escucha eventos `WPD_EVENT_OBJECT_ADDED` y sincroniza fotos nuevas por stream WPD directo (en cualquier idioma de Windows, incluyendo español) respetando el escudo anti-galería antigua.
2. **Watchfolder directo para cámaras con software del fabricante / lectores USB-C:** Desde el espacio de trabajo podés pulsar **"Vincular Carpeta/SD USB..."** para monitorear en vivo cualquier carpeta de captura (por ejemplo de EOS Utility, Nikon NX Tether o una tarjeta CFexpress/SD conectada por Thunderbolt 4).
3. El escudo `TetherBaselineGate` indexa las fotos previas al vincular para que **nunca se descarguen fotos viejas**.

---

## 4. Pruebas Automatizadas en Windows

```powershell
python -m unittest discover -s windows/tests -v
```
