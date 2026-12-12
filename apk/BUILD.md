# Building the Android application

Build the phone binary using the Android command in ../BUILD.md with Go 1.27.5, NDK r28c and the pinned tsnet module. The result must be work/glucopulse-phone. It is an Android ARM64 PIE with 16 KiB page alignment, packaged in the read-only, package-manager-provided native library directory and launched by LinkService. No executable files are downloaded at runtime.

Install Android platform 36, Build Tools 36.0.0 and JDK 21 or 25. Set JAVA_HOME, SDK (Android SDK directory), GP_STORE (absolute path to your own PKCS12 keystore with RSA key alias pulse) and GP_PASS (password). Keep the key and password outside the source tree. Run bash apk/build.sh at the repository root. Override BT and PLATFORM for nonstandard tool and android.jar paths.

The signing key for the distributed APK is not in this archive. A rebuild with a different signature requires removing the existing app and pairing again.
