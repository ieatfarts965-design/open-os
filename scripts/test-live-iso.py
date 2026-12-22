#!/usr/bin/env python3
"""Exercise the unmodified Open OS live ISO in QEMU/UEFI, using only a read-only CD."""
import glob
import json
import os
import pathlib
import shutil
import socket
import subprocess
import sys
import tempfile
import time

iso = pathlib.Path(sys.argv[1]).resolve(strict=True)
evidence = pathlib.Path("vm-evidence").resolve()
evidence.mkdir(exist_ok=True)
serial = evidence / "serial.txt"
serial.touch()
deadline = time.monotonic() + 600

def firmware(name):
    choices = [f"/usr/share/OVMF/OVMF_{name}_4M.fd", f"/usr/share/OVMF/OVMF_{name}.fd"]
    return next(path for path in choices if os.path.isfile(path))

with tempfile.TemporaryDirectory() as d, open(evidence / "qemu.log", "w") as log:
    varstore = shutil.copyfile(firmware("VARS"), d + "/vars.fd")
    mode = "kvm" if os.access("/dev/kvm", os.R_OK | os.W_OK) else "tcg"
    print(f"Booting read-only ISO with UEFI, 4 GiB RAM, two CPUs, {mode}, no network and no hard disks.", flush=True)
    cmd = ["qemu-system-x86_64", "-machine", "q35,accel=" + mode, "-cpu", "host" if mode == "kvm" else "max",
           "-smp", "2", "-m", "4096", "-boot", "order=d", "-nic", "none", "-no-reboot",
           "-drive", f"if=pflash,format=raw,unit=0,readonly=on,file={firmware('CODE')}",
           "-drive", f"if=pflash,format=raw,unit=1,file={varstore}", "-cdrom", str(iso),
           "-display", "none", "-vga", "std", "-serial", "file:" + str(serial),
           "-qmp", "unix:" + d + "/qmp,server=on,wait=off"]
    process = subprocess.Popen(cmd, stdout=log, stderr=log)
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            for _ in range(100):
                if process.poll() is not None:
                    raise RuntimeError("QEMU exited: " + (evidence / "qemu.log").read_text())
                try:
                    sock.connect(d + "/qmp")
                    break
                except (FileNotFoundError, ConnectionRefusedError):
                    time.sleep(.2)
            sock.settimeout(12)
            io = sock.makefile("rwb", buffering=0)
            if "QMP" not in json.loads(io.readline()):
                raise RuntimeError("Missing QMP greeting")
            def qmp(command, **args):
                io.write((json.dumps({"execute": command, "arguments": args}) + "\n").encode())
                while True:
                    result = json.loads(io.readline())
                    if "error" in result:
                        raise RuntimeError(result["error"])
                    if "return" in result:
                        return result["return"]
            qmp("qmp_capabilities")
            def key(name):
                qmp("human-monitor-command", **{"command-line": "sendkey " + name + " 45"})
                time.sleep(.07)
            def type_line(line):
                mapping = {" ": "spc", "-": "minus", "/": "slash", ".": "dot", "&": "shift-7", ">": "shift-dot", ";": "semicolon"}
                for char in line:
                    key(mapping.get(char, "shift-" + char.lower() if char.isupper() else char))
                key("ret")
            def screen(name):
                ppm = d + "/screen.ppm"
                qmp("screendump", filename=ppm)
                subprocess.run(["convert", ppm, evidence / (name + ".png")], check=True)
                return subprocess.run(["tesseract", ppm, "stdout", "--psm", "6"], capture_output=True, text=True, check=False).stdout
            start = time.monotonic()
            last_send = 0
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise RuntimeError("QEMU stopped before guest confirmation")
                elapsed = time.monotonic() - start
                ocr = screen("latest-screen")
                if elapsed < 60 and len(ocr.strip()) > 10 and not (evidence / "early-boot.png").exists():
                    shutil.copy(evidence / "latest-screen.png", evidence / "early-boot.png")
                with open(evidence / "screen-history.txt", "a") as f:
                    print(f"\n--- {elapsed:.0f} s ---\n{ocr}", file=f)
                proof = serial.read_text(errors="replace")
                if "OPENOSVMLIVEOK" in proof:
                    screen("live-console")
                    print(f"PASS: live guest confirmed after {elapsed:.0f}s with {mode}.\n{proof}", flush=True)
                    (evidence / "RESULT.txt").write_text(f"PASS: exact downloaded ISO booted via OVMF UEFI in QEMU ({mode}). The guest verified Archiso boot media and the Open OS logo file, then wrote its marker over the serial port. No installation or hardware boot was tested.\n{proof}")
                    break
                if elapsed > 50 and time.monotonic() - last_send > 55:
                    if "login:" in ocr.lower() and "root@" not in ocr.lower():
                        type_line("root")
                        time.sleep(2)
                    # Never trust OCR as proof: only the guest, after file and mount checks,
                    # can write the marker to the emulated serial port.
                    type_line("test -e /run/archiso/bootmnt/arch && test -f /usr/share/pixmaps/open-os-logo.svg && uname -r > /dev/ttyS0 && echo OPENOSVMLIVEOK > /dev/ttyS0")
                    last_send = time.monotonic()
                time.sleep(8)
            else:
                raise RuntimeError("Timed out without guest confirmation; inspect screenshots and serial log.")
    finally:
        process.terminate()
        try:
            process.wait(timeout=8)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
