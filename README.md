# GlucoPulse Link

**1.7.0 preview** · macOS · Windows · Android

[English](#english) · [Русский](#русский) · [Downloads / Скачать](https://github.com/BearRocker/GlucoPulse/releases/tag/v1.6.0)

<p align="center"><img height="350" src="docs/widget.png" alt="GlucoPulse Link on macOS with a simulated glucose reading and sample thresholds">
<img height="350" src="docs/android.png" alt="Android app checking the xDrip+ link with test data"></p>

## English

### Network recovery · 1.7.0 preview

After a network change, the apps reconnect automatically. Failed connections retry after 3, 5, 10 and then every 30 seconds. When offline, the desktop widget labels the last reading and hides it once it is 15 minutes old. The tray shows a dash.

Tailscale can connect directly over your LAN or use a relay. Both paths are encrypted. **Prefer a network without VPN** is off by default. Android tries to use an available physical network for the embedded connection. On macOS, if the physical connection fails, the app retries over the system route, which may use your VPN. On Windows this preference covers system TCP connections only. VPN restrictions still apply.

GlucoPulse Link shows the latest xDrip+ glucose reading, trend arrow and measurement time on a Mac or Windows PC. The Android app reads xDrip+ on the phone and shares the latest reading with each selected computer over [Tailscale](https://tailscale.com/docs/features/tsnet). The devices can be on different networks. The example above uses simulated data.

**Keep xDrip+ alerts enabled.** This is a secondary display. Computer sleep, network outages and Android background restrictions can delay or prevent alerts. Verify readings on your primary device before acting.

### Downloads · 1.6.0

Install the APK on your phone and the widget on each computer. You can switch between English and Russian in all three apps.

| Platform | Download | Requirements |
| --- | --- | --- |
| Android | [GlucoPulse-Link.apk](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-Link.apk) | Android 8+, ARM64, [xDrip+](https://github.com/NightscoutFoundation/xDrip) |
| macOS | [GlucoPulse-macOS.zip](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-macOS.zip) | macOS 13+, Apple Silicon or Intel |
| Windows | [GlucoPulse-Windows.zip](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-Windows.zip) | Windows 10/11 x64, .NET 10 Desktop Runtime x64 |

SHA-256 · [macOS + Android](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/SHA256SUMS-macOS-Android.txt) · [Windows](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/SHA256SUMS.txt)

The APK is signed with the project's own key. The Mac app is ad hoc signed and has not been notarized. The Windows executable is unsigned. The operating system may warn about the publisher.

### Pair the devices

1. **On your computer**, unpack the archive. Open GlucoPulse Link.app on macOS or GlucoPulse.exe on Windows. GlucoPulse.exe includes PulseLink. Right-click the tray icon for taskbar settings and licenses. Drag the tray icon from the hidden icons menu to the area beside the clock to keep readings visible. Sign in to Tailscale. In **Settings**, find **This Mac** or **This PC**.
2. **In xDrip+**, enable **xDrip Web Service** and disable **Open Web Service**. This closes direct Wi-Fi access for older clients. If you previously used the Termux bridge, stop it and disable its boot script.
3. **On Android**, install the APK. Select **Check xDrip+**, then **Start setup**. Allow notifications and use **Sign in to Tailscale** with the same personal account. Return to the app.
4. Type the address displayed by **This Mac** or **This PC** into the Android app. Tap **Add computer**. Enter the resulting **Phone IP** in the desktop widget. Both addresses begin with 100 and belong to the embedded Tailscale clients.
5. Enter your own low and high thresholds in mmol/L. Choose **Save and connect**. Compare the reading and time with xDrip+, then use **Test** to check the desktop alert. Check that the next sensor update arrives over mobile data.

### Computers and sharing

- On the desktop, **Settings → Disconnect from Tailscale** stops this widget’s network client and polling, including after a restart. **Connect to Tailscale** resumes with saved settings. On Android, disconnecting stops sharing with all computers. Neither action removes the device from your account.

- Repeat step 4 for each computer. The phone remembers verified IPs and the selection. Uncheck a computer to deny new requests without removing its address. An existing pairing from 1.5.1 is imported automatically.
- By default, sharing and automatic startup stop after **20 minutes without a request** from any selected computer. The timer restarts after the phone recovers connectivity. A sleeping or disconnected computer still counts as idle if the phone stays online. Use **Start sharing** on Android to resume, or disable the timeout for continuous use. Local xDrip+ checks do not reset the timer.
- **Desktop 1.7.0** shows the reading and trend in the Mac menu bar or Windows tray. Click for a compact view, select **Pin** to keep it visible and drag the reading to reposition it. **Open widget** returns to the full window. A dash means no current reading. Minimize to keep monitoring, close to quit.
- Choose **Light theme** or leave it off for charcoal. Set **Accent color** in desktop settings or below the Android source check. Android supports RGB sliders and hex codes.

### Language and refresh interval

<img src="docs/settings-en.png" width="390" alt="Desktop language and refresh interval settings">

- On Android, tap the current language at the top of the screen. On Mac and Windows, choose **Settings → Language**. Each device remembers its own selection.
- In the desktop widget, **Settings → Refresh interval** offers **30 seconds** (default), **1 minute**, **3 minutes** or **5 minutes**. Changes are saved immediately. **Refresh** requests a reading on demand. A longer interval may delay an alert until the next successful poll. This setting does not affect the sensor or xDrip+.

### Everyday use

- Drag the widget by the reading or window background. **Always on top** keeps it above normal windows. On macOS, alerts remain visible until dismissed, replaced or cleared by a reading in range. Use **Dismiss** to close a test alert. On Windows, minimizing sends the widget to the tray.
- Values are converted from mg/dL to mmol/L by dividing by 18 and rounding to one decimal place. Alerts include the threshold itself and repeat every 15 minutes while the same warning continues. Readings at least 15 minutes old are hidden. Future timestamps are displayed with the measurement date and time. Check both device clocks.
- Android starts sharing after reboot once enabled. **Disconnect from Tailscale** disables sharing and automatic startup. In desktop 1.7.0, use **Settings → Launch at login**. **Opacity** adjusts the full and compact reading views from 30% to 100%.

### Privacy and troubleshooting

The embedded Tailscale clients use their own identities. No separate Android VPN, Termux, router port forwarding or xDrip+ secret is required. INCY can remain the system VPN, although its rules may affect connectivity. Tailscale coordinates connections and can relay encrypted traffic. The Android bridge checks the Tailscale account, IP and stable node ID before returning only the latest value, timestamp and direction. Keep device keys and sign-in URLs private.

If **Check xDrip+** fails, check the phone's local endpoint at `http://127.0.0.1:17580/sgv.json?count=1`. An empty array means no readings are available. If pairing fails, confirm that both nodes appear in the [Tailscale device list](https://login.tailscale.com/admin/machines) under the same account. Restricted networks must allow the widget to reach the phone on TCP 18761 **inside Tailscale**. Remove an old pairing with **×** before adding its replacement. Remove lost devices from Tailscale.

## Русский

### Восстановление связи · предварительная версия 1.7.0

После смены сети приложения переподключаются автоматически. При неудаче они повторяют попытку через 3, 5, 10 и далее каждые 30 секунд. При потере связи виджет помечает последнее показание и скрывает его через 15 минут с момента измерения. В трее появляется прочерк.

Tailscale может подключаться напрямую по локальной сети или через ретранслятор. Оба пути зашифрованы. Опция **Предпочитать сеть без VPN** по умолчанию выключена. На Android она позволяет встроенному клиенту выбрать доступную физическую сеть. На macOS при сбое связи через физический интерфейс приложение повторяет попытку по системному маршруту, который может проходить через VPN. На Windows выбор касается только системных TCP-соединений. Ограничения VPN сохраняются.

GlucoPulse Link показывает на Mac или ПК с Windows последнее значение глюкозы из xDrip+, стрелку тренда и время измерения. Приложение Android получает данные на телефоне и передаёт последний замер выбранным компьютерам через Tailscale. Телефон и компьютер могут находиться в разных сетях. На иллюстрации выше показаны тестовые данные.

**Оставьте тревоги xDrip+ включёнными.** Виджет служит дополнительным экраном. Спящий режим, потеря сети и ограничения фоновой работы Android могут задержать или прервать оповещения. Перед принятием решений сверяйте показания на основном устройстве.

### Скачать версию 1.6.0

Установите APK на телефон и виджет на каждый компьютер. Во всех трёх приложениях можно выбрать русский или английский язык.

| Платформа | Скачать | Требования |
| --- | --- | --- |
| Android | [GlucoPulse-Link.apk](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-Link.apk) | Android 8+, ARM64, [xDrip+](https://github.com/NightscoutFoundation/xDrip) |
| macOS | [GlucoPulse-macOS.zip](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-macOS.zip) | macOS 13+, Apple Silicon или Intel |
| Windows | [GlucoPulse-Windows.zip](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/GlucoPulse-Windows.zip) | Windows 10/11 x64, .NET 10 Desktop Runtime x64 |

SHA-256 · [macOS + Android](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/SHA256SUMS-macOS-Android.txt) · [Windows](https://github.com/BearRocker/GlucoPulse/releases/download/v1.6.0/SHA256SUMS.txt)

APK подписан ключом проекта. У версии для Mac локальная подпись без нотариального заверения Apple. Версия для Windows без подписи издателя. Система может показать предупреждение.

### Первое подключение

1. **На компьютере** распакуйте архив. Запустите GlucoPulse Link.app на Mac или GlucoPulse.exe на Windows. В Windows запускайте только **GlucoPulse.exe**. PulseLink встроен в GlucoPulse.exe. Чтобы видеть показания рядом с часами, перетащите значок из меню скрытых значков в область уведомлений. По правому щелчку доступны параметры панели задач и лицензии. Войдите в Tailscale. В разделе **Настройки** найдите адрес **Этот Mac** или **Этот ПК**.
2. **В xDrip+** включите **xDrip Web Service** и выключите **Open Web Service**. Старые клиенты с прямым доступом по Wi-Fi перестанут подключаться. Если использовали версию для Termux, остановите её и отключите её автозапуск.
3. **На телефоне** установите APK. Нажмите **Проверить xDrip+**, затем **Начать настройку**. Разрешите уведомления. Через **Войти в Tailscale** войдите в тот же личный аккаунт и вернитесь в приложение.
4. Введите на телефоне адрес **Этот Mac** или **Этот ПК** из виджета. Нажмите **Добавить компьютер**. Появившийся адрес **IP телефона** перенесите в виджет. Оба адреса начинаются со 100 и принадлежат встроенным клиентам Tailscale.
5. Введите свои нижний и верхний пороги в ммоль/л. Нажмите **Сохранить и подключить**. Сравните показание и время с xDrip+, проверьте оповещение кнопкой **Тест**. Переключите телефон на мобильный интернет и убедитесь, что пришёл следующий замер.

### Компьютеры и передача

- На компьютере выберите **Настройки → Отключиться от Tailscale**. Виджет остановит свой сетевой модуль и опрос до ручного подключения, даже после перезапуска. Для возврата нажмите **Подключить Tailscale**. На телефоне отключение останавливает передачу всем компьютерам. Привязка устройств к аккаунту сохраняется.

- Повторите шаг 4 для каждого компьютера. Телефон запоминает проверенные IP и галочки. Снимите галочку, чтобы закрыть доступ для новых запросов и сохранить адрес. Привязка из 1.5.1 переносится автоматически.
- По умолчанию через **20 минут без запросов** от выбранных компьютеров отключаются передача и её автозапуск. После восстановления связи на телефоне отсчёт начинается заново. Если телефон в сети, а компьютер спит или отключён, время простоя учитывается. Для возобновления нажмите **Включить передачу** на телефоне. Если нужна непрерывная работа, отключите таймер. Локальная проверка xDrip+ таймер не сбрасывает.
- **Виджет 1.7.0** показывает значение и тренд в строке меню Mac и трее Windows. Нажмите на индикатор, чтобы открыть мини-окно. Выберите **Закрепить** и перетащите окно за показание. Кнопка **Открыть виджет** возвращает полное окно. Прочерк означает отсутствие актуальных данных. Для продолжения наблюдения сверните виджет. Закрытие основного окна завершает приложение.
- В настройках виджета или под проверкой источника на Android включите **Светлую тему** или оставьте тёмную графитовую тему. Выберите **Цвет акцента**. На Android доступны ползунки RGB и ввод HEX.

### Язык и интервал опроса

<img src="docs/settings-ru.png" width="390" alt="Выбор языка и интервала на компьютере">
<img src="docs/android-ru.png" height="350" alt="Выбор языка на Android">

- На Android нажмите название языка вверху экрана. На компьютере откройте **Настройки → Язык**. Выбор сохраняется отдельно на каждом устройстве.
- В виджете откройте **Настройки → Интервал опроса**. Доступны **30 секунд** (по умолчанию), **1 минута**, **3 минуты** и **5 минут**. Выбор сохраняется сразу. Для внеочередного запроса нажмите **Обновить**. Чем длиннее интервал, тем позже виджет может показать предупреждение. Настройка не меняет частоту замеров сенсора или работу xDrip+.

### Повседневная работа

- Перетаскивайте виджет за область показаний или фон окна. **Поверх окон** закрепляет его поверх обычных окон. На Mac предупреждение остаётся до нажатия **Закрыть**, смены предупреждения или возврата показания в заданный диапазон. Тестовое сообщение закрывается кнопкой **Закрыть**. На Windows виджет сворачивается в трей.
- Значение в мг/дл делится на 18 и округляется до десятых. Сигнал срабатывает на границе и за пределами порогов. Повтор при том же состоянии происходит через 15 минут. Замеры возрастом от 15 минут скрываются. При опережающем времени отображаются дата и время измерения. Проверяйте часы обоих устройств.
- После включения передачи Android запускает службу при перезагрузке. **Отключиться от Tailscale** отключает передачу и автозапуск. В виджете 1.7.0 доступны **Настройки → Запускать при входе** и **Непрозрачность** от 30 до 100% для обоих режимов просмотра.

### Конфиденциальность и диагностика

Отдельный VPN Tailscale, Termux, проброс портов и секрет xDrip+ не требуются. INCY может оставаться системным VPN, но его правила могут влиять на подключение. Tailscale координирует соединения и при необходимости ретранслирует зашифрованный трафик. Телефон проверяет аккаунт, адрес и постоянный идентификатор узла. Компьютер получает только последнее значение, время и направление изменения. Не передавайте другим людям ключи устройств и ссылки входа.

Если **Проверить xDrip+** не срабатывает, откройте на телефоне `http://127.0.0.1:17580/sgv.json?count=1`. Пустой список означает отсутствие показаний. При ошибке привязки проверьте оба узла в [панели Tailscale](https://login.tailscale.com/admin/machines). Если настроены ограничения доступа, разрешите подключение виджета к телефону на TCP 18761 **внутри Tailscale**. Удалите старую привязку кнопкой **×** и добавьте новую. Удалите потерянные устройства в панели Tailscale.

---

[Build from source / Сборка](BUILD.md) · [Android build / Сборка APK](apk/BUILD.md) · [Third-party notices / Сторонние компоненты](NOTICE.txt)
