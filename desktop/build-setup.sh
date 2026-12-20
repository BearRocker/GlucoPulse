#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root=$PWD
stage=$(mktemp -d "$root/work/setup.XXXXXX")
echo "Installer staging directory: $stage"
mkdir -p outputs
cp work/link-windows-amd64 "$stage/PulseLink.exe"
signer="$root/desktop/sign-windows.sh"
if [ -n "${GP_WIN_CERT:-}${GP_WIN_KEY:-}" ]; then
    sh "$signer" "$stage/PulseLink.exe"
    signed=yes
else
    signed=no
    echo "Building an unsigned preview"
fi
dotnet publish desktop/GlucoPulse.csproj -c Release -r win-x64 --self-contained true \
    -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true \
    -p:PulseLinkPath="$stage/PulseLink.exe" -p:UseSharedCompilation=false \
    -o "$stage/app" "$@"
set --
if [ "$signed" = yes ]; then
    sh "$signer" "$stage/app/GlucoPulse.exe"
    set -- "-DSIGNER=$signer"
fi
# Ship the license files from the exact runtime packs used in this build.
python3 - > "$stage/DOTNET-NOTICES.txt" <<'PYTHON'
import json
from pathlib import Path
assets = json.loads(Path("desktop/obj/project.assets.json").read_text())
framework = next(iter(assets["project"]["frameworks"].values()))
versions = {d["name"].lower(): d["version"].strip("[]").split(",")[0] for d in framework["downloadDependencies"]}
for pack, files in [("netcore", ["LICENSE.TXT", "THIRD-PARTY-NOTICES.TXT"]), ("windowsdesktop", ["LICENSE"])]:
    name = f"microsoft.{pack}.app.runtime.win-x64"
    for file in files:
        paths = (Path(root) / name / versions[name] / file for root in assets["packageFolders"])
        print(next(path for path in paths if path.is_file()).read_text())
PYTHON
makensis -V3 "$@" "-DSTAGE=$stage" "-DOUTPUT=$stage/GlucoPulse-Setup.exe" desktop/setup.nsi
mv "$stage/GlucoPulse-Setup.exe" outputs/GlucoPulse-Setup.exe
