"""Zip the x64 executable and runtime notices after dotnet publish."""
import json
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

build = Path(".build")
app = build / "windows" / "ClipRinse.exe"
assets = json.loads(Path("Windows/ClipRinse/obj/project.assets.json").read_text(encoding="utf-8-sig"))
roots = [Path(p) for p in assets["packageFolders"]]
framework = assets["project"]["frameworks"]
dependencies = next(iter(framework.values()))["downloadDependencies"]
with ZipFile(build / "ClipRinse-Windows-x64.zip", "w", ZIP_DEFLATED, compresslevel=6) as archive:
    archive.write(app, app.name)
    archive.write("LICENSE", "LICENSE.txt")
    included = 0
    for dep in dependencies:
        name = dep["name"].lower()
        if name not in {"microsoft.netcore.app.runtime.win-x64", "microsoft.windowsdesktop.app.runtime.win-x64"}:
            continue
        version = dep["version"].split(",")[0].strip("[ ]")
        package = next(root / name / version for root in roots if (root / name / version).is_dir())
        for entry in package.iterdir():
            if entry.name.lower() in {"license.txt", "license", "third-party-notices.txt"}:
                archive.write(entry, f"Notices/{name}/{entry.name}")
                included += 1
    if not included:
        raise RuntimeError("No runtime notices found")
