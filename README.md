# GlucoPulse Link

[English](#english) · [Русский](#русский) · [Downloads / Скачать](https://github.com/BearRocker/GlucoPulse/releases/latest)

<p align="center"><img height="350" src="docs/widget.png" alt="GlucoPulse Link on macOS with a simulated glucose reading and sample thresholds">
<img height="350" src="docs/android.png" alt="Android app checking the xDrip+ link with test data"></p>

## English

GlucoPulse Link shows the latest xDrip+ glucose reading, trend arrow and measurement time on a Mac or Windows PC. The Android app reads xDrip+ on the phone and shares one reading with one paired computer over [Tailscale](https://tailscale.com/docs/features/tsnet). The devices can be on different networks. The example above uses simulated data.

**Keep xDrip+ alerts enabled.** This is a secondary display. Computer sleep, network outages and Android background restrictions can delay or prevent alerts. Verify readings on your primary device before acting.

### Downloads

Install the Android app and **one** desktop widget. The interface is in English on all three platforms.

| Platform | Release asset | Requirements |
| --- | --- | --- |
| Android | [GlucoPulse-Link.apk](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-Link.apk) | Android 8+, 64-bit ARM, [xDrip+](https://github.com/NightscoutFoundation/xDrip) |
| macOS | [GlucoPulse-macOS.zip](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-macOS.zip) | macOS 13+, Apple Silicon or Intel |
| Windows | [GlucoPulse-Windows.zip](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-Windows.zip) | Windows 10/11 x64, .NET Framework 4.8 |

The APK is signed with the project's own key. The Mac app is ad hoc signed and has not been notarized. The Windows executables are unsigned. The operating system may warn about the publisher. [SHA-256 checksums](https://github.com/BearRocker/GlucoPulse/releases/latest/download/SHA256SUMS.txt) are available for each download.

### Pair the devices

1. **On your computer**, unpack the archive. Open GlucoPulse Link.app on macOS or GlucoPulse.exe on Windows. Keep PulseLink.exe alongside GlucoPulse.exe. Sign in to Tailscale. In **Settings**, find **This Mac** or **This PC**.
2. **In xDrip+**, enable **xDrip Web Service** and disable **Open Web Service**. This closes direct Wi-Fi access for older clients. If you previously used the Termux bridge, stop it and disable its boot script.
3. **On Android**, install the APK. Select **Check xDrip+**, then **Start setup**. Allow notifications and use **Sign in to Tailscale** with the same personal account. Return to the app.
4. Type the address displayed by **This Mac** or **This PC** into the Android app. Tap **Pair computer**. Enter the resulting **Phone IP** in the desktop widget. Both addresses begin with 100 and belong to the embedded Tailscale clients.
5. Enter your own low and high thresholds in mmol/L. Choose **Save and connect**. Compare the reading and time with xDrip+, then use **Test** to check the desktop alert. Check that the next sensor update arrives over mobile data.

### Everyday use

- Drag the widget by the reading or window background. **Always on top** keeps it above normal windows. On macOS, alerts remain visible until dismissed, replaced or cleared by a reading in range. Use **Dismiss** to close a test alert. On Windows, minimizing sends the widget to the tray.
- The widget polls every 30 seconds. Values are converted from mg/dL to mmol/L by dividing by 18 and rounding to one decimal place. Alerts include the threshold itself and repeat every 15 minutes while the same warning continues. Readings at least 15 minutes old are hidden. Future timestamps are displayed with the measurement date and time. Check both device clocks.
- Android starts sharing after reboot once enabled. **Stop** disables sharing and automatic startup. For desktop startup, add the app to macOS Login Items or put a Windows shortcut to GlucoPulse.exe in `shell:startup`.

### Privacy and troubleshooting

The embedded Tailscale clients use their own identities. No separate Android VPN, Termux, router port forwarding or xDrip+ secret is required. INCY can remain the system VPN, although its rules may affect connectivity. Tailscale coordinates connections and can relay encrypted traffic. The Android bridge checks the Tailscale account, IP and stable node ID before returning only the latest value, timestamp and direction. Keep device keys and sign-in URLs private.

If **Check xDrip+** fails, check the phone's local endpoint at `http://127.0.0.1:17580/sgv.json?count=1`. An empty array means no readings are available. If pairing fails, confirm that both nodes appear in the [Tailscale device list](https://login.tailscale.com/admin/machines) under the same account. Restricted networks must allow the widget to reach the phone on TCP 18761 **inside Tailscale**. Use **Change computer** to replace a pairing. Remove lost devices from Tailscale.

## Русский

GlucoPulse Link показывает на Mac или ПК с Windows последнее значение глюкозы из xDrip+, стрелку тренда и время измерения. Приложение Android получает данные на телефоне и передаёт один замер привязанному компьютеру через Tailscale. Телефон и компьютер могут находиться в разных сетях. На иллюстрации выше показаны тестовые данные.

**Оставьте тревоги xDrip+ включёнными.** Виджет служит дополнительным экраном. Спящий режим, потеря сети и ограничения фоновой работы Android могут задержать или прервать оповещения. Перед принятием решений сверяйте показания на основном устройстве.

### Что установить

Скачайте [APK для Android 8+ ARM64](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-Link.apk) и виджет для [macOS 13+ на Intel или Apple Silicon](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-macOS.zip) либо [Windows 10/11 x64 с .NET Framework 4.8](https://github.com/BearRocker/GlucoPulse/releases/latest/download/GlucoPulse-Windows.zip). Интерфейс всех приложений на английском.

APK подписан ключом проекта. У версии для Mac локальная подпись без нотариального заверения Apple. Версия для Windows без подписи издателя. Система может показать предупреждение. Для проверки загрузок доступны [контрольные суммы SHA-256](https://github.com/BearRocker/GlucoPulse/releases/latest/download/SHA256SUMS.txt).

### Первое подключение

1. **На компьютере** распакуйте архив. Запустите GlucoPulse Link.app на Mac или GlucoPulse.exe на Windows. В Windows оставьте PulseLink.exe в той же папке. Войдите в Tailscale. В **Settings** найдите адрес **This Mac** или **This PC**.
2. **В xDrip+** включите **xDrip Web Service** и выключите **Open Web Service**. Старые клиенты с прямым доступом по Wi-Fi перестанут подключаться. Если использовали версию для Termux, остановите её и отключите её автозапуск.
3. **На телефоне** установите APK. Нажмите **Check xDrip+**, затем **Start setup**. Разрешите уведомления. Через **Sign in to Tailscale** войдите в тот же личный аккаунт и вернитесь в приложение.
4. Введите на телефоне адрес **This Mac** или **This PC** из виджета. Нажмите **Pair computer**. Появившийся адрес **Phone IP** перенесите в виджет. Оба адреса начинаются со 100 и принадлежат встроенным клиентам Tailscale.
5. Введите свои нижний и верхний пороги в ммоль/л. Нажмите **Save and connect**. Сравните показание и время с xDrip+, проверьте оповещение кнопкой **Test**. Переключите телефон на мобильный интернет и убедитесь, что пришёл следующий замер.

### Повседневная работа

- Перетаскивайте виджет за область показаний или фон окна. **Always on top** закрепляет его поверх обычных окон. На Mac предупреждение остаётся до нажатия **Dismiss**, смены предупреждения или возврата показания в заданный диапазон. Тестовое сообщение закрывается кнопкой **Dismiss**. На Windows виджет сворачивается в трей.
- Виджет запрашивает данные каждые 30 секунд. Значение в мг/дл делится на 18 и округляется до десятых. Сигнал срабатывает на границе и за пределами порогов. Повтор при том же состоянии происходит через 15 минут. Замеры возрастом от 15 минут скрываются. При опережающем времени отображаются дата и время измерения. Проверяйте часы обоих устройств.
- После включения передачи Android запускает службу при перезагрузке. **Stop** отключает передачу и автозапуск. На Mac добавьте виджет в объекты входа, на Windows поместите ярлык GlucoPulse.exe в папку `shell:startup`.

### Конфиденциальность и диагностика

Отдельный VPN Tailscale, Termux, проброс портов и секрет xDrip+ не требуются. INCY может оставаться системным VPN, но его правила могут влиять на подключение. Tailscale координирует соединения и при необходимости ретранслирует зашифрованный трафик. Телефон проверяет аккаунт, адрес и постоянный идентификатор узла. Компьютер получает только последнее значение, время и направление изменения. Не передавайте другим людям ключи устройств и ссылки входа.

Если **Check xDrip+** не срабатывает, откройте на телефоне `http://127.0.0.1:17580/sgv.json?count=1`. Пустой список означает отсутствие показаний. При ошибке привязки проверьте оба узла в [панели Tailscale](https://login.tailscale.com/admin/machines). Если настроены ограничения доступа, разрешите подключение виджета к телефону на TCP 18761 **внутри Tailscale**. Для замены компьютера используйте **Change computer**. Удалите потерянные устройства в панели Tailscale.

---

[Build from source / Сборка](BUILD.md) · [Android build / Сборка APK](apk/BUILD.md) · [Third-party notices / Сторонние компоненты](NOTICE.txt)
