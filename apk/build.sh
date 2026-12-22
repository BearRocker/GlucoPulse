#!/bin/bash
set -eu
: "${JAVA_HOME:?Specify JDK}" "${SDK:?Specify Android SDK}" "${GP_STORE:?Specify PKCS12 keystore}" "${GP_PASS:?Specify signing password}"
export PATH="$JAVA_HOME/bin:$PATH"
bt="${BT:-$SDK/build-tools/36.0.0}"
jar="${PLATFORM:-$SDK/platforms/android-36/android.jar}"
out="$PWD/outputs/GlucoPulse-Link.apk"
build="$PWD/work/bundle"
mkdir -p "$build"/{classes,resources,lib/arm64-v8a,assets} outputs
qr="$PWD/work/zxing-core.jar"
if [ ! -f "$qr" ]; then
    curl -fsSL "https://repo.maven.apache.org/maven2/com/google/zxing/core/3.5.3/core-3.5.3.jar" -o "$qr"
fi
echo "8d8064c1636fdaef7189dd9055c7d59950a8940a12f2293956446ec3c109fd82  $qr" | shasum -a 256 -c -
cp work/glucopulse-phone "$build/lib/arm64-v8a/libpulse.so"
cp NOTICE.txt "$build/assets/NOTICE.txt"
"$bt/aapt2" compile --dir apk/res -o "$build/compiled.zip"
"$bt/aapt2" link -I "$jar" --manifest apk/AndroidManifest.xml --java "$build/resources" -A "$build/assets" -o "$build/base.apk" "$build/compiled.zip"
javac -encoding UTF-8 --release 8 -classpath "$jar:$qr" -d "$build/classes" apk/src/*.java "$build/resources/local/glucopulse/link/R.java"
cd "$build"
java -cp "$bt/lib/d8.jar" com.android.tools.r8.D8 --min-api 26 --lib "$jar" --output . "$qr" classes/local/glucopulse/link/*.class
zip -q base.apk classes.dex lib/arm64-v8a/libpulse.so
"$bt/zipalign" -P 16 -f 4 base.apk aligned.apk
java -jar "$bt/lib/apksigner.jar" sign --ks "$GP_STORE" --ks-pass env:GP_PASS --ks-key-alias pulse --v4-signing-enabled false --out "$out" aligned.apk
java -jar "$bt/lib/apksigner.jar" verify --verbose --print-certs "$out"
"$bt/aapt2" dump badging "$out" | head -23
