#!/bin/sh
# Run in the directory containing the three final, signed installers.
set -eu
version=${1:?version}
key=${GP_RELEASE_KEY:?path to the offline Ed25519 release key}
public=$(openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | openssl base64 -A)
test "$public" = '1yDwymDg4AMBtKBJ8Ev+tDtpHnqecCLAnrT5GbCq3cs='
shasum -a 256 GlucoPulse-Link.apk GlucoPulse-Setup.exe GlucoPulse-macOS.dmg > SHA256SUMS.txt
{ echo "GlucoPulse $version"; cat SHA256SUMS.txt; } > GlucoPulse.txt
openssl pkeyutl -sign -inkey "$key" -rawin -in GlucoPulse.txt -out GlucoPulse.sig
