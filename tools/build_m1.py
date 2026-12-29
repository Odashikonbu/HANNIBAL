"""Build only the M1 developer preview. Never run scc against the game's cache."""
from pathlib import Path
import argparse
import shutil
import subprocess
from uuid import uuid4
import zipfile

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ("Presentation.reds", "dev/Trigger.reds")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--game", type=Path, default=Path(r"N:\GOG\Games\Cyberpunk 2077"))
    game = parser.parse_args().game.resolve(strict=True)
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    work = build / ("m1-" + uuid4().hex[:8])
    work.mkdir()
    print("Work", work, flush=True)
    tools = work / "engine/tools"
    cache = work / "r6/cache"
    scripts = work / "r6/scripts"
    for folder in (tools, cache, scripts):
        folder.mkdir(parents=True)
    for name in ("scc.exe", "scc_lib.dll"):
        shutil.copyfile(game / "engine/tools" / name, tools / name)
    base = game / "r6/cache/final.redscripts"
    shutil.copyfile(base, cache / base.name)
    cw = game / "red4ext/plugins/Codeware/Scripts"
    for source in cw.rglob("*.reds"):
        target = scripts / "Codeware" / source.relative_to(cw)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
    files = {}
    for name in SOURCES:
        dest = scripts / "HannibalM1" / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        files[dest.relative_to(work).as_posix()] = (ROOT / "src" / name).read_bytes()
        dest.write_bytes(files[dest.relative_to(work).as_posix()])
    output = cache / "m1.redscripts"
    result = subprocess.run([tools / "scc.exe", "-compile", scripts, "-customCacheDir",
                             cache, "-outputCacheFile", output], cwd=work,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    (work / "compile.log").write_bytes(result.stdout)
    print(result.stdout.decode("utf-8", "replace")[-2200:])
    symbols = (b"Hannibal.M1.Presentation", b"Hannibal.M1.HannibalPreviewSystem",
               b"PlaySplatter", b"camera_blood_splatter.effect")
    compiled = output.read_bytes() if output.is_file() else b""
    if (result.returncode or b"[WARN" in result.stdout or b"Compilation complete" not in result.stdout
            or any(symbol not in compiled for symbol in symbols)
            or (cache / base.name).read_bytes() != base.read_bytes()):
        raise SystemExit("Isolated build failed. Check compile.log.")
    package = work / "HANNIBAL-M1-Dev.zip"
    with zipfile.ZipFile(package, "w", zipfile.ZIP_DEFLATED) as archive:
        for path, data in files.items():
            archive.writestr(path, data)
    with zipfile.ZipFile(package) as archive:
        if archive.namelist() != list(files) or any(
            archive.read(path) != data for path, data in files.items()
        ):
            raise SystemExit("Unexpected archive contents")
    stage = ROOT / "staging" / work.name
    stage.mkdir(parents=True)
    for path, data in files.items():
        (stage / path).parent.mkdir(parents=True, exist_ok=True)
        (stage / path).write_bytes(data)
    shutil.copyfile(package, stage / package.name)
    print("Verified", stage / package.name)


if __name__ == "__main__":
    main()
