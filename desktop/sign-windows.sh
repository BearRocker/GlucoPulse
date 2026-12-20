#!/bin/sh
# Called only by the packaging job. Never place private keys in the output.
set -eu
file=${1:?expected a PE file}
: "${GP_WIN_CERT:?set path to a PEM signing certificate}"
: "${GP_WIN_KEY:?set path to the matching private key}"
tmp=$(mktemp -d "$file.sign.XXXXXX")
trap 'rm -f "$tmp/signed.exe"; rmdir "$tmp"' EXIT
set -- -certs "$GP_WIN_CERT" -key "$GP_WIN_KEY" -h sha256 -n "GlucoPulse Link"
if [ -n "${GP_WIN_TIMESTAMP:-}" ]; then set -- "$@" -ts "$GP_WIN_TIMESTAMP"; fi
osslsigncode sign "$@" -in "$file" -out "$tmp/signed.exe"
osslsigncode verify -CAfile "${GP_WIN_CA:-$GP_WIN_CERT}" -in "$tmp/signed.exe" >/dev/null
mv "$tmp/signed.exe" "$file"
