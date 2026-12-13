# Build on Apple Silicon

Use Go 1.27.5, Android NDK r28c, Swift 6.3, .NET SDK 10 and Microsoft.NETFramework.ReferenceAssemblies.net48 1.0.3. Extract the Microsoft NuGet package inside desktop so that desktop/build/.NETFramework/v4.8 is available. Set NDK to the unzipped Android NDK root. Run the following in Bash from the project root.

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
cp ../work/link-windows-amd64 PulseLink.exe
```

Run the [Android APK build](apk/BUILD.md) from the project root using the phone binary produced above. Ship GlucoPulse.app as GlucoPulse Link.app, and GlucoPulse.exe with PulseLink.exe. Include README.md and NOTICE.txt in both desktop archives. Run `go test -tags ts_omit_logtail .` inside `bridge` to test device access and a local Tailscale network. For the Swift decoding checks build main.swift with -DTEST. For a GUI layout smoke test use -DUITEST.
