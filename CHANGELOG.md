# GlucoPulse Link 1.8.0

## Русский

Обновите приложение на телефоне и компьютере. Если у вас уже установлена предварительная версия 1.8.0, скачайте финальную сборку вручную.

- **Windows и macOS** — три режима виджета, график за 1, 3, 6, 12 или 24 часа, разница с предыдущим замером и привязка к краям после отпускания мыши.
- **Уведомления** — предупреждения по двойным стрелкам xDrip+, отсрочка, настраиваемые повторы, звуки WAV и расписание тишины. При низком и высоком сахаре громкость сохраняется.
- **Android** — переименование компьютеров, время последнего запроса для каждого устройства, плитка в шторке и автоотключение через 15, 20, 30, 60 минут или «Никогда».
- **Диагностика** — журнал событий и экспорт без показаний и адресов устройств.
- **macOS** — откройте DMG, перетащите приложение в «Программы» и извлеките диск.

Для графика включите «История за 24 ч для выбранных ПК» на Android. История и резервный источник выключены по умолчанию. Включение Content Provider в xDrip+ может дать другим приложениям на телефоне доступ к данным. Не разрешайте запись. Оставьте оповещения xDrip+ включёнными.

## English

Update both your phone and computer. If you have an earlier 1.8.0 preview, download the final build manually.

- **Windows and macOS** — three widget modes, a 1, 3, 6, 12 or 24-hour chart, change since the previous reading and edge snapping on release.
- **Notifications** — optional xDrip+ double-arrow alerts, snooze, configurable repeats, WAV sounds and scheduled quiet hours. Low and high alerts keep their usual volume.
- **Android** — device names, per-device request times, a Quick Settings tile and auto-stop after 15, 20, 30 or 60 minutes or Never.
- **Diagnostics** — event logs and export without readings or device addresses.
- **macOS** — open the DMG, drag GlucoPulse Link to Applications and eject the disk.

For charts, enable “Share up to 24 h with selected PCs” on Android. History and backup are off by default. Enabling the xDrip+ Content Provider may expose data to other local apps. Keep write access off and xDrip+ alerts enabled.

# GlucoPulse Link 1.7.0

## Русский

- **Windows** — установщик с выбором папки, ярлыками и встроенной средой .NET 10. Отдельно устанавливать .NET и Tailscale не нужно.
- **Windows и macOS** — показание и тренд рядом с часами, компактное окно с закреплением и настройкой непрозрачности. Добавлен запуск при входе в систему.
- **Связь** — автоматическое переподключение при смене сети и после сна. На Mac при сбое прямого подключения приложение повторяет попытку по системному маршруту. Работа зависит от правил VPN.
- **Android** — при потере сети таймер простоя приостанавливается. После восстановления связи отсчёт 20 минут начинается заново. Добавлены повторный запрос к xDrip+ и пояснения при ошибках.
- **Все платформы** — ежедневная проверка стабильных выпусков и кнопка ручной проверки. Установка обновлений остаётся ручной.

## English

- **Windows** now includes a folder chooser, shortcuts and a bundled .NET 10 runtime. No separate .NET or Tailscale installation is required.
- **Windows and macOS** show readings and trends near the clock. Pin the compact view, adjust opacity in the widget and launch at login.
- **Connectivity** recovers automatically after network changes and sleep. On Mac, a failed physical connection falls back to the system route. VPN policies still apply.
- **Android** pauses its idle timer during outages and starts a fresh 20-minute interval when connectivity returns. The app retries xDrip+ requests and provides more specific errors.
- **All platforms** check for stable releases daily and support manual checks. You choose when to install an update.

# GlucoPulse Link 1.6.0

Windows x64 binaries and source code for all platforms. / Готовая сборка Windows x64 и исходники всех платформ.

## Windows

- Виджет переведён на WPF и .NET 10. Для запуска нужен .NET 10 Desktop Runtime x64. Закройте старый виджет и запустите новый GlucoPulse.exe из отдельной папки. Настройки сохранятся.
- PulseLink встроен в EXE. Щёлкните правой кнопкой по значку в трее, чтобы открыть параметры панели задач, посмотреть лицензии или выйти.
- The widget now uses WPF and requires the .NET 10 Desktop Runtime x64. Close the old widget and launch the new GlucoPulse.exe from a separate folder. Existing settings are preserved.
- GlucoPulse.exe includes PulseLink. Right-click the tray icon for taskbar settings, licenses or exit.

## Tailscale and macOS

- На Mac кнопки «Настройки» и «Назад» меняют экран с одного нажатия. Размер окна синхронизирован с активным экраном.
- Встроенное подключение Tailscale можно отключить и возобновить с сохранёнными настройками. Тёмная тема стала графитовой.
- macOS now switches between Settings and Back with one click and resizes the window after navigation.
- Disconnect or resume the embedded Tailscale client without losing settings. The dark theme now uses neutral charcoal tones.

## Devices and themes

- Android сохраняет несколько компьютеров. Можно выбирать получателей и автоматически отключать передачу через 20 минут без запросов. После остановки нажмите «Включить передачу».
- Показания доступны в строке меню macOS и трее Windows. Все три приложения поддерживают светлую тему, Midnight и выбор цвета акцента.

- Android remembers multiple computers and lets you select recipients. Sharing can stop after 20 minutes without requests. Tap “Start sharing” to resume.
- Readings appear in the macOS menu bar and Windows tray. All three apps support light and midnight themes with a custom accent.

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

Checked the Android upgrade in an Android 15 emulator, macOS preferences and alert behavior, and C# translations. The user confirmed successful startup on Windows. Keep xDrip+ alarms enabled.

Проверены обновление в эмуляторе Android 15, настройки и оповещения на Mac, переводы в коде Windows. Пользователь подтвердил успешный запуск на Windows. Оставьте тревоги xDrip+ включёнными.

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

Tested with simulated readings on macOS, Android 15 emulation and a local two-node Tailscale network. Physical Android devices and real INCY connections remain unverified.

Проверено с тестовыми данными на macOS, в эмуляторе Android 15 и локальной сети из двух узлов Tailscale. Работа на реальном телефоне с INCY не проверялась.
