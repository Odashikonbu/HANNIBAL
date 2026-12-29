"""Compile against copies only. Pack only the explicit project payload."""
from pathlib import Path
import hashlib
import json
import re
import sys
import shutil
import subprocess
import zipfile
from uuid import uuid4
from catalog import ROOT, generate
from localization import LOCALES

game = Path(r"N:\GOG\Games\Cyberpunk 2077")
plugins = game / "red4ext/plugins"
mods = game / "r6/scripts"
data = ROOT / "build/m2data"


def check_data():
    # m2intlverify is an independent WkMCP extraction and CR2W round trip.
    yaml = (data/"Hannibal.yaml").read_text(encoding="utf8")
    keys = re.findall(r"LocKey#(\d+)", yaml)
    assert len(keys) == len(set(keys)) == 109
    assert len(re.findall(r"^Items\.Hannibal\w+(Flesh|Blood):", yaml, re.M)) == 34
    assert yaml.count("$base: BaseStatusEffect.WellFed\n") == 19
    def entries(path):
        return json.loads(path.read_text(encoding="utf-8-sig"))["Data"]["RootChunk"]["root"]["Data"]["entries"]
    for lang in LOCALES:
        path = data/(lang+".json.json")
        src = entries(path)
        checked = data.parent/"m2intlverify"/path.name
        assert checked.stat().st_mtime_ns >= (data/"HannibalIntl.archive").stat().st_mtime_ns
        assert entries(checked) == src, "Repack localization and repeat the archive round trip"
        assert [e["primaryKey"] for e in src] == keys
        assert all(e["femaleVariant"] for e in src)


def payload():
    result = {}
    for f in [ROOT/"src/Presentation.reds", *sorted((ROOT/"src/m2").glob("*.reds")),
              data/"Catalog.reds"]:
        result["r6/scripts/Hannibal/"+f.name] = f.read_bytes()
    for f in sorted((data/"Localization").glob("*.reds")):
        result["r6/scripts/Hannibal/Localization/"+f.name] = f.read_bytes()
    result["r6/tweaks/Hannibal.yaml"] = (data/"Hannibal.yaml").read_bytes()
    result["archive/pc/mod/Hannibal.archive"] = (data/"HannibalIntl.archive").read_bytes()
    result["archive/pc/mod/Hannibal.archive.xl"] = (data/"Hannibal.archive.xl").read_bytes()
    return result


def compile_variant(work, profile, files):
    sandbox = work/profile
    cache = sandbox/"r6/cache"
    tools = sandbox/"engine/tools"
    scripts = sandbox/"r6/scripts"
    cache.mkdir(parents=True)
    tools.mkdir(parents=True)
    for name in ("scc.exe","scc_lib.dll"):
        shutil.copyfile(game/"engine/tools"/name, tools/name)
    shutil.copyfile(game/"r6/cache/final.redscripts",cache/"final.redscripts")
    deps = [plugins/"Codeware/Scripts", plugins/"TweakXL/Scripts", plugins/"ArchiveXL/Scripts",
            mods/"RedFunctions",plugins/"RedFunctions/scripts/game/2_51",
            mods/"RedscriptConfigFramework"]
    if profile in ("df","both"):
        deps += [plugins/"mod_settings",ROOT/"references/DarkFuture/r6/scripts"]
    if profile in ("fac","both"):
        deps += [mods/"DigitalVixenCore",mods/"RedLogger",ROOT/"references/FleshAndChrome/r6/scripts"]
    for i, folder in enumerate(deps):
        for f in folder.rglob("*.reds"):
            dest = scripts/str(i)/f.relative_to(folder)
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(f,dest)
    for name, body in files.items():
        if name.endswith(".reds"):
            (sandbox/name).parent.mkdir(parents=True,exist_ok=True)
            (sandbox/name).write_bytes(body)
    output = cache/"hannibal.redscripts"
    proc = subprocess.run([tools/"scc.exe","-compile",scripts,"-customCacheDir",cache,
                           "-outputCacheFile",output],cwd=sandbox,stdout=subprocess.PIPE,stderr=subprocess.STDOUT)
    (sandbox/"compile.log").write_bytes(proc.stdout)
    log = proc.stdout.decode(errors="replace").replace(str(scripts),"")
    print(profile,proc.returncode,log.count("[WARN"),"warnings",flush=True)
    if proc.returncode or not output.exists():
        print(log[log.find("[ERROR"):][:3600])
        return False
    binary = output.read_bytes()
    assert all(name in binary for name in (b"Hannibal.State", b"Hannibal.M1.Presentation", b"Hannibal.Meal"))
    assert (b"DarkFuture.Main.DFMainSystem" in binary) == (profile in ("df","both"))
    assert (b"FleshAndChrome.FACSystem" in binary) == (profile in ("fac","both"))
    return True


if __name__ == "__main__":
    variants = ["base","df","fac","both"]
    profiles = sys.argv[1:] or variants
    if not set(profiles).issubset(variants) or len(set(profiles)) != len(profiles):
        sys.exit("Specify each profile at most once: base df fac both")
    generate()
    check_data()
    files = payload()
    work = ROOT/"build"/("m2-"+uuid4().hex[:8])
    print(work,flush=True)
    results = [compile_variant(work,p,files) for p in profiles]
    if not all(results):
        sys.exit(1)
    if "base" in profiles:
        stage = ROOT/"staging"/work.name
        stage.mkdir(parents=True)
        path = stage/"HANNIBAL-M2-Preview.zip"
        with zipfile.ZipFile(path,"w",zipfile.ZIP_DEFLATED) as z:
            for name, body in files.items():
                z.writestr(name,body)
        with zipfile.ZipFile(path) as z:
            assert z.testzip() is None and z.namelist()==list(files)
            assert all(z.read(name)==body for name,body in files.items())
        print(path,hashlib.sha256(path.read_bytes()).hexdigest())
