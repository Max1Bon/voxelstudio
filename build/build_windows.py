"""Build the two portable Windows packages with official Godot templates."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import struct
import subprocess
import time
import zipfile
import tempfile

from generate_examples import examples

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "out"
VERSION = "3.6.3"
X86_VERSION = "3.5.3"
KIT_ROOT = Path(os.environ["LOCALAPPDATA"]) / "VoxelStudioBuild"
KIT = KIT_ROOT / VERSION
KIT_X86 = KIT_ROOT / X86_VERSION


def run(editor, args, log, timeout=100, source=True):
    project = ["--path", str(ROOT)] if source else []
    invocation = [str(editor), *project, "--video-driver", "GLES2", *args]
    with log.open("wb") as stream:
        process = subprocess.run(invocation, cwd=editor.parent, stdout=stream, stderr=subprocess.STDOUT, timeout=timeout)
    result = log.read_text(encoding="utf-8", errors="replace")
    if log.name.startswith("export-"):
        print(f"{log.name}: {len(result.splitlines())} lines")
    else:
        print(result.encode("ascii", "backslashreplace").decode("ascii"))
    if process.returncode or "SCRIPT ERROR:" in result or "ERROR:" in result:
        raise RuntimeError(f"Godot failed with code {process.returncode} ({process.returncode & 0xFFFFFFFF:#010x}), see {log}")
    return result


def inspect_pe(path):
    data = path.read_bytes()
    if data[:2] != b"MZ":
        raise RuntimeError(f"Missing MZ signature: {path}")
    pe, = struct.unpack_from("<I", data, 0x3C)
    if data[pe:pe+4] != b"PE\0\0":
        raise RuntimeError(f"Missing PE signature: {path}")
    machine, count, _, _, _, optional_size, _ = struct.unpack_from("<HHIIIHH", data, pe+4)
    optional = pe+24
    magic, = struct.unpack_from("<H", data, optional)
    major_os, minor_os = struct.unpack_from("<HH", data, optional+40)
    major_subsystem, minor_subsystem = struct.unpack_from("<HH", data, optional+48)
    directories = optional+(112 if magic == 0x20B else 96)
    import_rva, _ = struct.unpack_from("<II", data, directories+8)
    sections = optional+optional_size

    def offset(rva):
        for index in range(count):
            section = sections+index*40
            virtual_size, address, raw_size, raw_offset = struct.unpack_from("<IIII", data, section+8)
            if address <= rva < address+max(virtual_size, raw_size):
                return raw_offset+rva-address
        raise RuntimeError(f"PE address outside sections: {rva:#x}")

    imports = []
    descriptor = offset(import_rva)
    while True:
        record = struct.unpack_from("<IIIII", data, descriptor)
        if not any(record):
            break
        name = offset(record[3])
        imports.append(data[name:data.index(b"\0", name)].decode("ascii"))
        descriptor += 20
    return {"machine": hex(machine), "optional_magic": hex(magic),
            "minimum_os_field": f"{major_os}.{minor_os}",
            "minimum_subsystem_field": f"{major_subsystem}.{minor_subsystem}", "imports": imports}


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def release(engines):
    metadata = {}
    checksums = []
    licenses = (ROOT / "docs" / "LICENSES.txt").read_bytes()
    for arch, expected in [("x86", "0x14c"), ("x64", "0x8664")]:
        editor, template_directory, engine_version, bits = engines[arch]
        destination = Path(os.environ["APPDATA"]) / "Godot" / "templates" / f"{engine_version}.stable"
        destination.mkdir(parents=True, exist_ok=True)
        version_file = template_directory / "version.txt"
        if version_file.read_text(encoding="utf-8").strip() != f"{engine_version}.stable":
            raise RuntimeError(f"Incorrect export template version: {version_file}")
        name = f"windows_{bits}_release.exe"
        source = template_directory / name
        target = destination / name
        if not target.is_file() or sha(target) != sha(source):
            shutil.copy2(source, target)
        package = OUT / f"VoxelStudio_Windows_{arch}"
        package.mkdir(exist_ok=True)
        executable = package / "VoxelStudio.exe"
        pack = package / "VoxelStudio.pck"
        result = run(editor, ["--export", f"Windows {arch} Release", str(executable)], OUT / f"export-{arch}.log", 180)
        if not executable.is_file() or not pack.is_file() or pack.read_bytes()[:4] != b"GDPC":
            raise RuntimeError(f"Export did not create an EXE and PCK: {arch}\n{result}")
        details = inspect_pe(executable)
        if details["machine"] != expected:
            raise RuntimeError(f"Unexpected PE architecture: {details}")
        details["godot"] = engine_version
        metadata[arch] = details
        guide = (ROOT / "docs" / "README.txt").read_text(encoding="utf-8")
        (package / "README.txt").write_text(f"Сборка Windows {arch} · Godot {engine_version}\n\n"+guide,encoding="utf-8-sig")
        (package / "LICENSES.txt").write_bytes(licenses)
        archive = OUT / f"{package.name}.zip"
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED, compresslevel=7) as bundle:
            for name in ["VoxelStudio.exe", "VoxelStudio.pck", "README.txt", "LICENSES.txt"]:
                member = package / name
                bundle.write(member, f"{package.name}/{name}")
                checksums.append((member.relative_to(OUT).as_posix(), sha(member)))
        with zipfile.ZipFile(archive) as check:
            if check.testzip() is not None:
                raise RuntimeError(f"ZIP CRC check failed: {archive}")
        checksums.append((archive.name, sha(archive)))
        with tempfile.TemporaryDirectory(prefix=f"VoxelStudio-{arch}-") as staging:
            staging = Path(staging)
            with zipfile.ZipFile(archive) as check:
                check.extractall(staging)
            app = staging / package.name / executable.name
            smoke = run(app, ["--clean-demo", "--screenshot-and-quit"], OUT / f"smoke-{arch}.log", source=False)
            if "PNG:" not in smoke:
                raise RuntimeError(f"No rendered frame from packaged {arch} executable")
            shutil.copy2(ROOT / "examples" / "coin_circuit.voxelproject", app.parent / "game.voxelproject")
            runtime = run(app, ["--clean-demo", "--screenshot-and-quit"], OUT / f"runtime-{arch}.log", source=False)
            if "RUNTIME START" not in runtime or "PNG:" not in runtime:
                raise RuntimeError(f"Standalone game failed: {arch}")
            runtime_zip = OUT / f"VoxelStudio_Runtime_Demo_Windows_{arch}.zip"
            with zipfile.ZipFile(runtime_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=7) as bundle:
                for name in ["VoxelStudio.exe", "VoxelStudio.pck", "README.txt", "LICENSES.txt", "game.voxelproject"]:
                    bundle.write(app.parent / name, f"VoxelStudio_Runtime_Demo_Windows_{arch}/{name}")
            checksums.append((runtime_zip.name,sha(runtime_zip)))
    source_zip = OUT / "VoxelStudio_Source.zip"
    with zipfile.ZipFile(source_zip, "w", zipfile.ZIP_DEFLATED, compresslevel=7) as bundle:
        for path in sorted(ROOT.rglob("*")):
            relative = path.relative_to(ROOT)
            if not path.is_file() or any(piece in {".git", ".import", ".godot", "__pycache__", "out"} for piece in relative.parts):
                continue
            bundle.write(path, f"VoxelStudio/{relative.as_posix()}")
    checksums.append((source_zip.name,sha(source_zip)))
    (OUT / "SHA256SUMS.txt").write_text("".join(f"{digest}  {name}\n" for name,digest in checksums),encoding="ascii")
    (OUT / "pe-report.json").write_text(json.dumps(metadata,indent=2),encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["check", "release", "all"])
    parser.add_argument("--editor", type=Path, default=KIT / f"Godot_v{VERSION}-stable_win64.exe")
    parser.add_argument("--templates", type=Path, default=KIT / "templates")
    parser.add_argument("--editor-x86", type=Path, default=KIT_X86 / f"Godot_v{X86_VERSION}-stable_win64.exe")
    parser.add_argument("--templates-x86", type=Path, default=KIT_X86 / "templates")
    options = parser.parse_args()
    engines = {"x64": (options.editor, options.templates, VERSION, 64),
               "x86": (options.editor_x86, options.templates_x86, X86_VERSION, 32)}
    OUT.mkdir(parents=True, exist_ok=True)
    examples()
    if options.action in ("check", "all"):
        for arch, (editor, _, _, _) in engines.items():
            log = run(editor, ["--script", "res://tests/core_checks.gd"], OUT / f"core-checks-{arch}.log")
            if "FAILURES: 0" not in log:
                raise RuntimeError(f"The test suite did not report zero failures: {arch}")
        source = Path(os.environ["APPDATA"]) / "Godot" / "app_userdata" / "Voxel Studio 4.0" / "VoxelStudio.png"
        captures = [("editor", []), ("1024", ["--resolution", "1024x768"]), ("programming", ["--screen-program"]), ("game", ["--screen-game"])]
        for name, extra in captures:
            started = time.time()
            run(options.editor, ["--clean-demo", "--screenshot-and-quit", *extra], OUT / f"screenshot-{name}.log")
            if not source.is_file() or source.stat().st_mtime < started - 2:
                raise RuntimeError(f"Fresh screenshot missing: {name}")
            if name == "1024" and struct.unpack_from(">II",source.read_bytes(),16) != (1024,768):
                raise RuntimeError("Expected 1024×768 screenshot")
            shutil.copy2(source, OUT / f"VoxelStudio-{name}.png")
    if options.action in ("release", "all"):
        release(engines)


if __name__ == "__main__":
    main()
