# GlucoPulse Link 1.5.1

## Русский

- Выбирайте русский или английский на Android, macOS и Windows. В виджете откройте **Настройки → Язык**, на телефоне нажмите название языка вверху экрана.
- В **Настройки → Интервал опроса** доступны 30 секунд, 1, 3 и 5 минут. По умолчанию выбраны 30 секунд. Более редкие запросы могут задержать предупреждение. Кнопка **Обновить** работает при любом интервале.
- Язык и интервал сохраняются сразу. Для обновления установите APK поверх предыдущей версии и замените файлы закрытого виджета. В Windows распакуйте весь ZIP и запустите **GlucoPulse.exe**. Соседний PulseLink.exe запускается автоматически.

## English

- Choose English or Russian on Android, macOS and Windows. Use **Settings → Language** in the widget or tap the language at the top of the Android screen.
- Set **Settings → Refresh interval** to 30 seconds (default), 1 minute, 3 minutes or 5 minutes. Longer intervals may delay alerts. **Refresh** still works on demand.
- Preferences are saved immediately. Install the APK over the previous version and close the widget before replacing its files. On Windows, extract the full archive and run **GlucoPulse.exe**. It starts PulseLink.exe automatically.

[Setup / Настройка](https://github.com/BearRocker/GlucoPulse#readme)

Checked the Android upgrade in an Android 15 emulator, macOS preferences and alert behavior, and C# translations. The Windows application was compiled but not run on Windows. Keep xDrip+ alarms enabled.

Проверены обновление в эмуляторе Android 15, настройки и оповещения на Mac, переводы в коде Windows. Приложение Windows собрано, но на Windows не запускалось. Оставьте тревоги xDrip+ включёнными.

# GlucoPulse Link 1.5.0

## English

- All three apps now use English for controls, alerts and connection errors.
- Drag the Mac or Windows widget by the reading or window background.
- Mac alerts stay visible until dismissed, replaced or cleared. Pinned windows restore their level after sleep and Space changes.
- The standalone Android APK includes the Tailscale connection and background service. No Termux setup is required.

Install the APK and one desktop archive. Keep the two Windows executables together. Keep xDrip+ alarms enabled.

## Русский

- Интерфейс, уведомления и сообщения об ошибках всех трёх приложений переведены на английский.
- На Mac и Windows можно перетаскивать виджет за показания или фон окна.
- На Mac предупреждение остаётся до закрытия, смены состояния или возврата показаний в диапазон. После сна и смены рабочего стола виджет восстанавливает закрепление.
- APK содержит Tailscale и фоновую службу. Termux не требуется.

Установите APK и один виджет. В Windows оставьте оба файла EXE в одной папке. Оставьте тревоги xDrip+ включёнными.

[Setup / Настройка](https://github.com/BearRocker/GlucoPulse#readme) · [Build instructions / Сборка](https://github.com/BearRocker/GlucoPulse/blob/v1.5.0/BUILD.md)

Tested with simulated readings on macOS, Android 15 emulation and a local two-node Tailscale network. Windows was compiled only. Physical Android devices and real INCY connections remain unverified.

Проверено с тестовыми данными на macOS, в эмуляторе Android 15 и локальной сети из двух узлов Tailscale. Для Windows проверена только сборка. Работа на реальном телефоне с INCY не проверялась.
