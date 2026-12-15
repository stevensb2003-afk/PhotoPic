"""Windows USB Plug & Play tethering via native WPD + Canon EOS PTP helper, PowerShell fallback, and watchfolders."""

from __future__ import annotations

from collections import deque
from dataclasses import dataclass
import json
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile
import threading
import time
import uuid

from .baseline_gate import TetherBaselineGate
from .design_system import resolve_asset_path
from .models import DeviceCategory, KnownDevice, MediaFormatClassifier


CREATE_NO_WINDOW = 0x08000000


def _hidden_subprocess_kwargs() -> dict:
    """Prevents flashing PowerShell/helper console windows in frozen --windowed Windows builds."""
    kwargs: dict = {}
    if os.name == "nt":
        kwargs["creationflags"] = CREATE_NO_WINDOW
        si = subprocess.STARTUPINFO()
        si.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        si.wShowWindow = 0
        kwargs["startupinfo"] = si
    return kwargs


@dataclass
class WinConnectedDevice:
    fingerprint: str
    name: str
    category: DeviceCategory
    status_label: str
    is_live: bool = False
    battery_level: int | None = None
    transport_mode: str = "wpd"


class LowBatteryAlertTrackerWin:
    """Fires once when a tethered camera drops to <= 10% battery and resets above 15%."""

    ALERT_THRESHOLD = 10
    RECOVERY_THRESHOLD = 15

    def __init__(self) -> None:
        self._alerted: set[str] = set()

    def evaluate(self, fingerprint: str, battery_percent: int | None) -> bool:
        if battery_percent is None:
            return False
        if 0 <= battery_percent <= self.ALERT_THRESHOLD:
            if fingerprint not in self._alerted:
                self._alerted.add(fingerprint)
                return True
            return False
        if battery_percent > self.RECOVERY_THRESHOLD:
            self._alerted.discard(fingerprint)
        return False

    def reset(self, fingerprint: str) -> None:
        self._alerted.discard(fingerprint)

    def sync_connected(self, active_fingerprints: set[str]) -> None:
        self._alerted.intersection_update(active_fingerprints)


class WindowsTetherService:
    """Manages native Windows WPD/Canon-EOS-PTP camera tethering, PowerShell fallback, and watchfolders."""

    def __init__(self, on_file_staged=None, on_devices_changed=None) -> None:
        self.on_file_staged = on_file_staged
        self.on_devices_changed = on_devices_changed
        self.known_devices: dict[str, KnownDevice] = {}
        self.gates: dict[str, TetherBaselineGate] = {}
        self.active_watch_folders: dict[str, Path] = {}
        self.keep_originals_on_device: bool = True
        self.connected_devices: list[WinConnectedDevice] = []
        self.diagnostic_logs: deque[str] = deque(maxlen=40)

        self._pending_sizes: dict[str, int] = {}
        self._stop_event = threading.Event()
        self._thread: threading.Thread | None = None
        self._native_thread: threading.Thread | None = None
        self._native_proc: subprocess.Popen | None = None
        self._native_lock = threading.Lock()
        self._native_active = False

        self._helper_path = self._locate_native_helper()
        self._script_path = self._locate_fallback_script()

    @staticmethod
    def _locate_native_helper() -> Path | None:
        candidates: list[Path] = [
            resolve_asset_path("bin/photopic_wpd_helper.exe"),
            resolve_asset_path("photopic_wpd_helper.exe"),
            Path(__file__).resolve().parents[1] / "bin" / "photopic_wpd_helper.exe",
        ]
        if getattr(sys, "frozen", False):
            exe_dir = Path(sys.executable).resolve().parent
            candidates.insert(0, exe_dir / "photopic_wpd_helper.exe")
            candidates.insert(1, exe_dir / "_internal" / "bin" / "photopic_wpd_helper.exe")
        for cand in candidates:
            if cand.is_file():
                return cand
        return None

    @staticmethod
    def _locate_fallback_script() -> Path:
        bundled = resolve_asset_path("scripts/wpd_bridge.ps1")
        if bundled.is_file():
            return bundled
        return Path(__file__).resolve().parents[1] / "scripts" / "wpd_bridge.ps1"

    def _record_log(self, msg: str) -> None:
        stamp = time.strftime("%H:%M:%S")
        self.diagnostic_logs.append(f"[{stamp}] {msg}")

    def start(self) -> None:
        if self._thread and self._thread.is_alive():
            return
        self._stop_event.clear()
        if platform.system() == "Windows" and self._helper_path is not None and self._helper_path.is_file():
            self._native_thread = threading.Thread(target=self._native_helper_supervisor, daemon=True)
            self._native_thread.start()
        self._thread = threading.Thread(target=self._poll_loop, daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop_event.set()
        self._send_native_command({"cmd": "quit"})
        with self._native_lock:
            proc = self._native_proc
            self._native_proc = None
        if proc is not None:
            try:
                proc.wait(timeout=2.0)
            except Exception:
                try:
                    proc.terminate()
                except Exception:
                    pass

    def set_keep_originals(self, keep_on_sd: bool) -> None:
        self.keep_originals_on_device = bool(keep_on_sd)
        for prof in self.known_devices.values():
            prof.keep_originals_on_device = self.keep_originals_on_device
        self._send_native_command({"cmd": "set_keep_originals", "keep": self.keep_originals_on_device})

    def request_reconnect(self) -> None:
        """Triggers an immediate WPD device rescan / reconnect attempt."""
        self._record_log("Reescaneo / reconexión USB solicitado por el usuario.")
        if self._native_active:
            self._send_native_command({"cmd": "refresh"})
        elif platform.system() == "Windows":
            threading.Thread(target=self._poll_wpd_devices, daemon=True).start()

    def _send_native_command(self, payload: dict) -> bool:
        with self._native_lock:
            proc = self._native_proc
            if proc is None or proc.poll() is not None or proc.stdin is None:
                return False
            try:
                proc.stdin.write(json.dumps(payload, separators=(",", ":")) + "\n")
                proc.stdin.flush()
                return True
            except Exception:
                return False

    def ensure_profile_for_device(self, dev: WinConnectedDevice) -> KnownDevice:
        """Auto-registers connected USB/WPD cameras so plug-and-play capture works immediately."""
        existing = self.known_devices.get(dev.fingerprint)
        if existing is not None:
            existing.display_name = dev.name
            existing.keep_originals_on_device = self.keep_originals_on_device
            return existing
        profile = KnownDevice(
            fingerprint=dev.fingerprint,
            display_name=dev.name,
            alias=dev.name,
            category=dev.category,
            auto_connect_on_plug=True,
            keep_originals_on_device=self.keep_originals_on_device,
            allow_jpg_when_no_raw=True,
        )
        self.known_devices[dev.fingerprint] = profile
        self._record_log(f"Dispositivo registrado automáticamente: {dev.name} ({dev.category.display_title})")
        return profile

    @staticmethod
    def _is_hidden_path(path_parts: tuple[str, ...] | list[str]) -> bool:
        return any(part.startswith(".") or part.lower() == "thumbnails" for part in path_parts)

    def attach_watch_folder(self, folder: Path, profile: KnownDevice) -> None:
        """Indexes pre-existing files in a tethered watch/SD folder so old files never import."""
        gate = TetherBaselineGate(connected_at_epoch=time.time())
        if folder.exists():
            for path in folder.rglob("*"):
                if path.is_file() and MediaFormatClassifier.is_supported_image(path):
                    if self._is_hidden_path(path.relative_to(folder).parts):
                        continue
                    stat = path.stat()
                    if stat.st_size <= 0:
                        continue
                    key = gate.item_key(str(path), path.name, stat.st_size)
                    gate.record_pre_catalog_item(key, stat.st_mtime)
        gate.mark_catalog_complete()
        self.known_devices[profile.fingerprint] = profile
        self.gates[profile.fingerprint] = gate
        self.active_watch_folders[profile.fingerprint] = folder

    # =========================================================================
    # Native C++ WPD + Canon EOS PTP Daemon Supervisor
    # =========================================================================

    def _native_helper_supervisor(self) -> None:
        staging_root = Path(tempfile.gettempdir()) / "PhotoPicStaging"
        staging_root.mkdir(parents=True, exist_ok=True)
        failures = 0

        while not self._stop_event.is_set() and self._helper_path is not None:
            cmd = [
                str(self._helper_path),
                "--staging-dir",
                str(staging_root),
                "--keep-originals",
                "1" if self.keep_originals_on_device else "0",
            ]
            try:
                proc = subprocess.Popen(
                    cmd,
                    stdin=subprocess.PIPE,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    text=True,
                    encoding="utf-8",
                    errors="replace",
                    bufsize=1,
                    **_hidden_subprocess_kwargs(),
                )
            except Exception as exc:
                self._record_log(f"No se pudo iniciar photopic_wpd_helper.exe: {exc}")
                self._native_active = False
                return

            with self._native_lock:
                self._native_proc = proc
            self._native_active = True
            self._record_log("Motor nativo WPD + Canon PTP directo iniciado.")
            failures = 0

            try:
                assert proc.stdout is not None
                for raw_line in proc.stdout:
                    if self._stop_event.is_set():
                        break
                    line = raw_line.strip()
                    if not line:
                        continue
                    self.handle_native_event_line(line)
            except Exception as exc:
                self._record_log(f"Error leyendo stream nativo WPD: {exc}")
            finally:
                with self._native_lock:
                    if self._native_proc is proc:
                        self._native_proc = None
                try:
                    proc.wait(timeout=1.0)
                except Exception:
                    try:
                        proc.kill()
                    except Exception:
                        pass
                self._native_active = False

            if self._stop_event.is_set():
                break
            failures += 1
            if failures >= 4:
                self._record_log("Motor nativo detenido repetidamente; activando respaldo PowerShell WPD.")
                break
            self._stop_event.wait(min(3.0, 0.8 * failures))

    def handle_native_event_line(self, line: str) -> None:
        """Parses a single JSON-line event emitted by photopic_wpd_helper.exe (unit-testable)."""
        try:
            payload = json.loads(line)
        except json.JSONDecodeError:
            return
        if not isinstance(payload, dict):
            return

        event = payload.get("event")
        if event == "devices":
            raw_list = payload.get("devices") or []
            connected: list[WinConnectedDevice] = []
            for entry in raw_list:
                if not isinstance(entry, dict) or not entry.get("name"):
                    continue
                dev = self._from_native_device_entry(entry)
                self.ensure_profile_for_device(dev)
                connected.append(dev)
            self.connected_devices = connected
            if self.on_devices_changed:
                self.on_devices_changed(connected)
        elif event == "photo":
            staged_str = str(payload.get("staged_path") or "").strip()
            filename = str(payload.get("filename") or "").strip()
            if not staged_str or not filename:
                return
            staged_path = Path(staged_str)
            if not staged_path.is_file() or staged_path.stat().st_size <= 0:
                return
            dev_id = str(payload.get("device_id") or "")
            dev_name = str(payload.get("device_name") or "Cámara USB")
            mfg = str(payload.get("manufacturer") or "")
            dev = self._from_native_device_entry({
                "id": dev_id,
                "name": dev_name,
                "manufacturer": mfg,
                "status": "Conectado",
                "is_live": True,
            })
            profile = self.ensure_profile_for_device(dev)
            self._record_log(f"Foto recibida: {filename} desde {dev.name}")
            if self.on_file_staged:
                self.on_file_staged(staged_path, filename, profile)
        elif event == "log":
            level = str(payload.get("level") or "info").upper()
            msg = str(payload.get("message") or "")
            if msg:
                self._record_log(f"[{level}] {msg}")

    # =========================================================================
    # Watchfolder Loop + PowerShell WPD Fallback Loop
    # =========================================================================

    def _poll_loop(self) -> None:
        while not self._stop_event.is_set():
            self._scan_watch_folders()
            if platform.system() == "Windows" and not self._native_active:
                self._poll_wpd_devices()
            self._stop_event.wait(1.5)

    def _scan_watch_folders(self) -> None:
        for fp, folder in list(self.active_watch_folders.items()):
            gate = self.gates.get(fp)
            profile = self.known_devices.get(fp)
            if not gate or not profile or not folder.exists():
                continue

            for path in folder.rglob("*"):
                if not path.is_file() or not MediaFormatClassifier.is_supported_image(path):
                    continue
                if self._is_hidden_path(path.relative_to(folder).parts):
                    continue
                stat = path.stat()
                if stat.st_size <= 0:
                    continue
                path_key = str(path)
                if self._pending_sizes.get(path_key) != stat.st_size:
                    self._pending_sizes[path_key] = stat.st_size
                    continue
                key = gate.item_key(path_key, path.name, stat.st_size)
                if gate.should_download_live_item(key, stat.st_mtime, was_added_after_catalog=False):
                    self._pending_sizes.pop(path_key, None)
                    staging = Path(tempfile.gettempdir()) / "PhotoPicStaging" / str(uuid.uuid4())
                    staging.mkdir(parents=True, exist_ok=True)
                    staged_file = staging / path.name
                    staged_file.write_bytes(path.read_bytes())
                    if not (profile.keep_originals_on_device and self.keep_originals_on_device):
                        try:
                            path.unlink()
                        except OSError:
                            pass
                    if self.on_file_staged:
                        self.on_file_staged(staged_file, path.name, profile)

    def _poll_wpd_devices(self) -> None:
        if not self._script_path.exists():
            return
        try:
            proc = subprocess.run(
                ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(self._script_path), "-Action", "list"],
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=8,
                **_hidden_subprocess_kwargs(),
            )
            if proc.returncode != 0:
                return
            raw_out = proc.stdout.strip()
            devices_raw = json.loads(raw_out) if raw_out else []
            if isinstance(devices_raw, dict):
                devices_raw = [devices_raw]
            connected = [self._to_device_state(entry) for entry in devices_raw if isinstance(entry, dict) and entry.get("Name")]
            for dev in connected:
                self.ensure_profile_for_device(dev)
            self.connected_devices = connected
            if self.on_devices_changed:
                self.on_devices_changed(connected)
            for dev in connected:
                self._sync_wpd_device_items(dev)
        except Exception as exc:
            self._record_log(f"Error en sondeo WPD respaldo: {exc}")

    def _sync_wpd_device_items(self, dev: WinConnectedDevice) -> None:
        profile = self.ensure_profile_for_device(dev)
        if not profile.auto_connect_on_plug:
            return
        gate = self.gates.setdefault(dev.fingerprint, TetherBaselineGate(connected_at_epoch=time.time()))
        try:
            proc = subprocess.run(
                ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", str(self._script_path), "-Action", "scan", "-DeviceName", dev.name],
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=12,
                **_hidden_subprocess_kwargs(),
            )
            if proc.returncode != 0 or not proc.stdout.strip():
                return
            items = json.loads(proc.stdout)
            if isinstance(items, dict):
                items = [items]
            first_pass = not gate.is_catalog_complete
            for item in items:
                if not isinstance(item, dict):
                    continue
                name = str(item.get("Name", ""))
                size = int(item.get("Size", 0) or 0)
                sub_path = str(item.get("SubPath", name))
                if self._is_hidden_path(sub_path.split("/")):
                    continue
                if not MediaFormatClassifier.classify(name):
                    continue
                # NOTE: Shell.Application WPD items often report Size == 0; key by sub_path and verify size after copy.
                key = gate.item_key(f"{dev.fingerprint}:{sub_path}", name, size)
                if first_pass:
                    gate.record_pre_catalog_item(key, None)
                elif gate.should_download_live_item(key, time.time(), was_added_after_catalog=True):
                    self._copy_wpd_item(dev.name, sub_path, name, profile)
            if first_pass:
                gate.mark_catalog_complete()
        except Exception as exc:
            self._record_log(f"Error sincronizando WPD ({dev.name}): {exc}")

    def _copy_wpd_item(self, device_name: str, sub_path: str, filename: str, profile: KnownDevice) -> None:
        staging = Path(tempfile.gettempdir()) / "PhotoPicStaging" / str(uuid.uuid4())
        staging.mkdir(parents=True, exist_ok=True)
        candidate = staging / filename
        for attempt in range(3):
            if attempt > 0:
                time.sleep(0.3 * attempt)
            subprocess.run(
                [
                    "powershell", "-NoProfile", "-ExecutionPolicy", "Bypass",
                    "-File", str(self._script_path),
                    "-Action", "copy", "-DeviceName", device_name,
                    "-ItemPath", sub_path, "-DestDir", str(staging),
                ],
                capture_output=True,
                timeout=25,
                **_hidden_subprocess_kwargs(),
            )
            if candidate.exists() and candidate.stat().st_size > 0:
                break
        if candidate.exists() and candidate.stat().st_size > 0 and self.on_file_staged:
            self.on_file_staged(candidate, filename, profile)

    @staticmethod
    def _classify_category(name: str, manufacturer: str = "", raw_id: str = "") -> DeviceCategory:
        hay = f"{name} {manufacturer} {raw_id}".lower()
        if any(k in hay for k in ("iphone", "ipad", "apple", "vid_05ac")):
            return DeviceCategory.IPHONE_IOS
        if any(k in hay for k in (
            "canon", "eos", "vid_04a9",
            "nikon", "vid_04b0",
            "sony", "alpha", "ilce", "vid_054c",
            "fujifilm", "fuji", "vid_04cb",
            "lumix", "panasonic", "olympus", "om system", "leica", "hasselblad", "pentax", "ricoh",
        )):
            return DeviceCategory.DSLR_MIRRORLESS
        return DeviceCategory.ANDROID_PTP

    @classmethod
    def _from_native_device_entry(cls, entry: dict) -> WinConnectedDevice:
        raw_id = str(entry.get("id") or "")
        name = str(entry.get("name") or "Cámara USB")
        mfg = str(entry.get("manufacturer") or "")
        cat = cls._classify_category(name, mfg, raw_id)
        slug = (raw_id or name).lower().replace(" ", "_")
        battery = entry.get("battery")
        battery_int = int(battery) if isinstance(battery, (int, float)) and 0 <= int(battery) <= 100 else None
        return WinConnectedDevice(
            fingerprint=f"wpd:{slug}",
            name=name,
            category=cat,
            status_label=str(entry.get("status") or "Conectado vía WPD nativo"),
            is_live=bool(entry.get("is_live", False)),
            battery_level=battery_int,
            transport_mode=str(entry.get("mode") or "wpd_storage"),
        )

    @classmethod
    def _to_device_state(cls, entry: dict) -> WinConnectedDevice:
        name = str(entry.get("Name", "USB Camera"))
        raw_path = str(entry.get("Path", ""))
        cat = cls._classify_category(name, "", raw_path)
        return WinConnectedDevice(
            fingerprint=f"wpd:{name.lower().replace(' ', '_')}",
            name=name,
            category=cat,
            status_label="Conectado vía WPD (respaldo Shell)",
            is_live=True,
            transport_mode="wpd_shell",
        )
