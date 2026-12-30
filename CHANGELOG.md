# GlucoPulse Link 1.10.2 Beta 4

## Русский

На macOS исправлена кнопка «Отложить». Меню открывается с первого нажатия, даже когда активно другое приложение. Выберите 5, 10, 15 или 30 минут. Отсрочка действует только для текущего типа оповещения.

В Windows и Android изменён только номер версии. Установщик Windows подписан тестовым сертификатом. Приложение macOS имеет локальную подпись без нотарификации.

## English

Fixed the Snooze button on macOS. The menu opens on the first click even when another app has focus. Choose 5, 10, 15 or 30 minutes. Only the current alert type is snoozed.

Windows and Android receive a version bump only. The Windows installer uses a test certificate. The Mac app is ad hoc signed and has not been notarized.

# GlucoPulse Link 1.10.2 Beta 3

## Русский

В Windows и macOS откройте «Оповещения и диагностика» → «За компьютером» → «Включение».

- «Вручную» — включайте игровой режим переключателем или горячими клавишами.
- «Выбранная игра» — оверлей появляется при запуске указанной игры. Если вы уже выбрали игру в Beta 2, настройка сохранится.
- «Любая полноэкранная игра» — оверлей появляется, когда распознанная игра активна на весь экран. При выходе из полноэкранного режима GlucoPulse возвращает ранее открытый виджет. Приватность имеет приоритет.

Проверка срабатывает примерно раз в две секунды. Если игра не распознаётся, используйте «Выбранная игра». В эксклюзивном полноэкранном режиме оверлей может быть недоступен.

На Mac включите «Глобальные сочетания». Нажмите Control + Option + Shift вместе с G для игрового режима, P для приватности или C для графика.

В Android изменён только номер версии. Установщик Windows подписан тестовым сертификатом. Приложение macOS имеет локальную подпись без нотарификации.

## English

On Windows and macOS, open Alerts & diagnostics → Desktop → Game activation.

- Manual — use the game mode switch or a keyboard shortcut.
- Selected game — show the overlay when the chosen game starts. Your selection from Beta 2 is preserved.
- Any full-screen game — show the overlay while a recognized game is active in full screen. GlucoPulse restores the previously visible widget when you leave full screen. Privacy mode takes priority.

Detection runs about every two seconds. If detection misses a game, use Selected game. Exclusive full-screen mode may prevent the overlay from appearing.

On Mac, enable Global shortcuts. Hold Control + Option + Shift and press G for game mode, P for privacy or C for the chart.

Android receives a version bump only. Windows uses a test signing certificate. The Mac app is ad hoc signed and has not been notarized.

# GlucoPulse Link 1.10.2 Beta 2

## Русский

Пользователям macOS рекомендуем обновиться с Beta 1.

- При включении игрового режима или приватности GlucoPulse скрывает главное окно и продолжает получать показания и обрабатывать оповещения. Раньше приложение могло завершиться.
- Повторное подключение к Tailscale сохраняет выбранную игру, ручную и автоматическую приватность, горячие клавиши и расширение виджета при предупреждении.

Если Beta 1 уже сбросила эти настройки, задайте их заново в разделе «Оповещения и диагностика» → «За компьютером». Перед демонстрацией экрана включайте приватность вручную, поскольку автоматическое обнаружение приложений занимает время.

В Windows и Android изменён только номер версии. Для обновлений через приложение включите «Получать обновления из Beta». Windows использует тестовый сертификат. Приложение macOS имеет локальную подпись без нотарификации.

## English

We recommend updating from Beta 1 on macOS.

- GlucoPulse keeps receiving readings and processing alerts when game mode or privacy mode hides the main window. Previously the app could quit.
- Reconnecting to Tailscale preserves your game selection, manual and automatic privacy settings, keyboard shortcuts and alert expansion.

If Beta 1 already cleared these settings, set them again under Alerts & diagnostics → Desktop. Enable privacy manually before sharing your screen because automatic detection takes time.

Windows and Android only receive a version bump. Enable beta updates in the app to receive this release. Windows uses a test certificate. The Mac app is ad hoc signed and has not been notarized.

# GlucoPulse Link 1.10.2 Beta 1

## Русский

В Windows и macOS откройте «Оповещения и диагностика» → «За компьютером».

- Игровой режим показывает значение, направление и возраст замера поверх игры. Оверлей пропускает клики. Можно выбрать игру для автозапуска и настроить громкость.
- Включите глобальные сочетания. Удерживайте Ctrl + Alt + Shift (на Mac Control + Option + Shift) и нажмите G для игры, P для приватности, W для виджета, R для обновления или C для графика.
- Выберите один или несколько аудиовыходов, голос, темп и события для озвучивания.
- Виджет можно расширять при предупреждении и размещать на выбранном мониторе. Полный график показывает изменения за 5, 15, 30 и 60 минут. Прочерк означает, что данных недостаточно.
- Приватность скрывает окна, значения и отключает речь. Можно включать её при запуске OBS, Discord, Zoom или Teams. Перед демонстрацией включите режим вручную, поскольку автоопределение срабатывает с задержкой.

В Android обновлён номер версии. Оставьте оповещения xDrip+ включёнными. Установщик Windows подписан тестовым сертификатом. Приложение macOS имеет локальную подпись без нотарификации.

## English

On Windows and macOS, open Alerts & diagnostics → Desktop.

- Game mode adds a click-through overlay with the reading, trend and age. Choose a game for automatic activation and set a separate volume.
- Enable global shortcuts. Hold Ctrl + Alt + Shift (Control + Option + Shift on Mac) and press G for game mode, P for privacy, W for the widget, R to refresh or C for the chart.
- Choose one or more audio outputs, a voice, speech rate and events to announce.
- Pick a display and optionally expand the widget on warnings. The full chart shows changes over 5, 15, 30 and 60 minutes. A dash indicates insufficient data.
- Privacy mode hides windows and readings and silences speech. It can activate when OBS, Discord, Zoom or Teams starts. Enable it manually before sharing your screen because automatic detection takes time.

Android receives a version bump only. Keep xDrip+ alerts enabled. Windows uses a test signing certificate. The Mac app is ad hoc signed and has not been notarized.

# GlucoPulse Link 1.10.1 Beta 1

## Русский

**Установите 1.10.1 Beta 1 на телефон и компьютер.** Выберите GlucoPulse-Link.apk для Android ARM64, GlucoPulse-Setup.exe для Windows x64 или GlucoPulse-macOS.dmg для Mac с Apple Silicon или Intel. При переходе с 1.8.0 или 1.9.0 Alpha скачайте файлы вручную. Оставьте оповещения xDrip+ включёнными.

- **История и графики.** На компьютере можно включить локальный архив за 30 дней. Доступны графики за 3, 7, 14 и 30 дней, масштабирование колёсиком и перемещение по графику. Сводка показывает время в диапазоне, выше и ниже порогов, вариабельность и пропуски.
- **Виджет.** Мини-график, цветная рамка, три палитры, время ответа и маршрут. Заряд и срок сенсора передаются с разрешения на Android.
- **Уведомления.** Тесты по типам событий, напоминания о заряде и сроке сенсора. Синхронизация оформления и отсрочек через телефон включается отдельно. Отсрочку получают только подключённые компьютеры с тем же событием при следующем опросе.
- **Диагностика и обновления.** Проверка связи, восстановление после сна и смены сети, заметки к выпуску и обработка лимитов GitHub. Для будущих бет включите «Получать обновления из Beta» на каждом устройстве.

Архив выключен по умолчанию. Он накапливается постепенно в пользовательском кэше без дополнительного шифрования. Установщик Windows подписан самоподписанным сертификатом, приложение macOS имеет локальную подпись без нотарификации.

## English

**Install 1.10.1 Beta 1 on both phone and computer.** Use the APK on Android ARM64, EXE on Windows x64 or DMG on Apple Silicon and Intel Macs. Download manually from 1.8.0 or 1.9.0 Alpha. Keep xDrip+ alerts enabled.

- **History and charts.** Optional 30-day local archive, 3/7/14/30-day charts, zoom and pan. Summaries include time in, above and below range, variability and gaps.
- **Widget.** Sparkline, status border, three palettes, latency and route. Battery and sensor end date require permission on Android.
- **Alerts.** Test individual events and enable battery and sensor reminders. Widget sync and snooze sync are separate options. Participating computers apply a snooze on the next poll only for the matching event.
- **Diagnostics and updates.** Connection checks, recovery after wake and network changes, release notes and GitHub rate-limit handling. Enable “Receive Beta updates” on each device for future betas.

The archive is off by default. It builds up in the user cache without additional encryption. Windows uses a self-signed certificate. The Mac app is ad hoc signed and has not been notarized.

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
