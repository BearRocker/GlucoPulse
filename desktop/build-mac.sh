set -eu
d=GlucoPulse.app/Contents
mkdir -p $d/MacOS $d/Resources
cp Info.plist $d/
cp Pulse.icns ru.json ../NOTICE.txt $d/Resources/
for arch in arm64 x86_64; do
 swiftc -module-cache-path "$PWD/cache" -target $arch-apple-macos13 -O main.swift Comfort.swift Audio.swift -o "$arch"
done
lipo -create arm64 x86_64 -output $d/MacOS/GlucoPulse
lipo -create ../work/link-darwin-arm64 ../work/link-darwin-amd64 -output "$d/MacOS/PulseLink"
if [ -n "${MAC_SIGN_IDENTITY:-}" ]; then
    set -- --sign "$MAC_SIGN_IDENTITY" --timestamp
else
    set -- --sign - --timestamp=none
fi
codesign --force --options runtime "$@" "$d/MacOS/PulseLink"
codesign --force --options runtime "$@" GlucoPulse.app
codesign --verify --deep --strict GlucoPulse.app
