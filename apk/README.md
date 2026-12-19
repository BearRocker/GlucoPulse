# GlucoPulse Link for Android

[Get the APK](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-Link.apk) · [Setup in English](../README.md#english) · [Настройка на русском](../README.md#русский) · [Build](BUILD.md)

Install on Android 8 or later with a 64-bit ARM runtime. Pair with the desktop widget using the same Tailscale account. The application starts the bundled tsnet executable as a foreground service. It does not need Termux, a separate system VPN or access to shared storage.

Tap the language name at the top of the screen to switch between Русский and English. Choose the polling interval on the computer.

**Disconnect from Tailscale** disables automatic startup. After a forced stop, open the app again. If sharing stops after reboot, check your device's background activity and startup restrictions. Keep xDrip+ alarms enabled.

Use **Add computer** for each Tailscale address, then select the devices allowed to request readings. Uncheck a device to suspend its access or use **×** to forget it. The optional timeout is enabled by default. The phone must stay online for 20 continuous minutes without authorized requests. Reconnecting starts a fresh interval. If sharing stops, tap **Start sharing** to restart the service. Turn off the timeout if you need continuous availability.
