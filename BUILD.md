# Windows x64 build

Install Go 1.27.5 and the .NET 10 SDK. Run these commands in PowerShell from the repository root.

```powershell
New-Item -ItemType Directory -Force work | Out-Null
go -C bridge build -tags ts_omit_logtail -trimpath -ldflags="-s -w" -o ../work/link-windows-amd64 .
if ($LASTEXITCODE -ne 0) { throw "PulseLink build failed" }
dotnet publish desktop/GlucoPulse.csproj -c Release -o outputs/Windows
```

Distribute only `outputs/Windows/GlucoPulse.exe`. The WPF client requires the .NET 10 Desktop Runtime x64. Rebuild the Go helper before publishing changes to the bridge. The client extracts the embedded helper under `%LOCALAPPDATA%\GlucoPulseLink\bin` and verifies its SHA-256 hash before reuse.

# Build on Apple Silicon

Use Go 1.27.5, Android NDK r28c, Swift 6.3, .NET SDK 10. Set NDK to the unzipped Android NDK root. Run the following in Bash from the project root.

```bash
set -eu
mkdir -p work
cd bridge
go test -tags ts_omit_logtail -timeout 80s .
for target in darwin/arm64 windows/amd64 darwin/amd64; do
  GOOS=${target%/*} GOARCH=${target#*/} CGO_ENABLED=0 go build -tags ts_omit_logtail -trimpath -ldflags="-s -w" -o ../work/link-${target%/*}-${target#*/} .
done
CC="$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin/aarch64-linux-android26-clang" CGO_ENABLED=1 GOOS=android GOARCH=arm64 go build -tags ts_omit_logtail -trimpath -ldflags="-s -w" -o ../work/glucopulse-phone .
cd ../desktop
sh build-mac.sh
sh build-win.sh
```

Run the [Android APK build](apk/BUILD.md) from the project root using the phone binary produced above. Ship GlucoPulse.app as GlucoPulse Link.app, and outputs/Windows/GlucoPulse.exe (requires .NET 10 Desktop Runtime x64). Include README.md and NOTICE.txt in the Mac archive. Windows embeds NOTICE.txt and work/link-windows-amd64 in the EXE. Run `go test -tags ts_omit_logtail .` inside `bridge` to test device access and a local Tailscale network. For the Swift decoding checks build main.swift with -DTEST. For a GUI layout smoke test use -DUITEST.
