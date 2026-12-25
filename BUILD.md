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

## macOS disk image

After building the universal app, run the following from the repository root on macOS with Python 3.12 or later.

```bash
python3 -m venv work/dmg-env
work/dmg-env/bin/python -m pip install dmgbuild==2.0.0
PATH="$PWD/work/dmg-env/bin:$PATH" sh desktop/build-dmg.sh
```

The script generates a bilingual Finder layout, places the app and an Applications shortcut in `outputs/GlucoPulse-macOS.dmg`, and verifies the mounted bundle. Set `MAC_SIGN_IDENTITY` before building both the app and the image to sign both with Developer ID. Notarization remains a separate step.

## Windows installer from macOS

Build the Windows Go helper as above. Install NSIS 3 (Homebrew package `makensis`), Python 3 and the .NET 10 SDK. Run `sh desktop/build-setup.sh` from the project root. It produces `outputs/GlucoPulse-Setup.exe` for Windows x64, with the .NET and Windows Desktop runtimes included. The standalone executable built above remains framework-dependent.

For Authenticode, install `osslsigncode` and export `GP_WIN_CERT` and `GP_WIN_KEY` as paths to the PEM certificate chain and its private key outside this repository. For a CA-issued certificate, set `GP_WIN_CA` to the verification CA bundle and `GP_WIN_TIMESTAMP` to your RFC 3161 service. Without a CA bundle the script verifies against the certificate file provided for the preview. The build signs the embedded helper before publishing, then the app, uninstaller and installer. Do not distribute any private key.

For macOS, set `MAC_SIGN_IDENTITY` to a Developer ID Application identity before running `sh build-mac.sh` in `desktop`. The build enables Hardened Runtime and verifies the signature. Without an identity it uses ad hoc signing. Notarization is a separate release step.

## Signed updates

The Android build downloads ZXing Core 3.5.3 from Maven Central into `work` and verifies its SHA-256. The desktop QR encoder is pinned in `bridge/go.mod`. Restricted tailnets must allow TCP 18761 to the phone and TCP 18763 to the computer for pairing. Opt-in direct mode uses TCP 18762 on the phone's private Wi-Fi interface.

After all platform signing, run the following in the directory containing the three final installers with OpenSSL 3 or newer. Use the exact app version without the tag prefix. For a beta, use `1.10.1-beta.1` for the manifest and mark `v1.10.1-beta.1` as a GitHub prerelease. Increase the Android versionCode and Mac CFBundleVersion for each build. Set GPVersion in Info.plist and installed in Updates.cs to the full version, including the beta suffix. Keep CFBundleShortVersionString numeric. For the stable release remove the suffix everywhere.

```sh
GP_RELEASE_KEY=/private/path/to/release.pem sh /path/to/desktop/sign-release.sh 1.10.1-beta.1
shasum -a 256 -c SHA256SUMS.txt
```

Upload the three installers, `SHA256SUMS.txt`, `GlucoPulse.txt` and `GlucoPulse.sig` to the corresponding GitHub release (tag `v1.10.1-beta.1`). Keep the Ed25519 private key outside source control and back it up securely. The updater trusts the public key in `bridge/download.go`. Changing an installer requires signing the manifest again. Platform signing remains a separate step.
