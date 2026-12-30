# GlucoPulse Link 1.10.2 Beta 4

[Скачать бета-версию / Download Beta 4](https://github.com/BearRocker/GlucoPulse/releases/tag/v1.10.2-beta.4)

**Тестовая версия.** Ссылки на скачивание в разделе 1.8.0 и основная инструкция ниже относятся к стабильной 1.8.0. Для проверки новых функций установите 1.10.2-beta.4 на телефон и компьютеры.

**Игровой режим.** В разделе «За компьютером» → «Включение» выберите «Вручную», «Выбранная игра» или «Любая полноэкранная игра». Если игра не распознаётся автоматически, укажите её через «Выбранная игра». Приватность имеет приоритет.

В «Оповещениях и диагностике» откройте «За компьютером». Здесь настраиваются игровой оверлей, приватность, монитор, горячие клавиши, аудиовыходы и речь. В полном графике видны изменения за 5, 15, 30 и 60 минут. [Что изменилось в бете](CHANGELOG.md)

- **История на компьютере.** В «Оповещениях и диагностике» включите «Хранить историю за 30 дней на компьютере». Архив накапливается с момента включения. Android может передать до суток прошлых замеров. На компьютере доступны периоды 3, 7, 14 и 30 дней. Колёсико меняет масштаб, перетаскивание перемещает увеличенный участок. Сводка относится ко всему выбранному периоду, в часовом режиме — к суткам. Стрелки показывают долю времени у нижнего порога и ниже, у верхнего порога и выше. CV — стандартное отклонение в процентах от среднего. «Пропуски» — число разрывов длиннее 10 минут.
- **Хранение.** Время и значения сохраняются в пользовательском кэше без дополнительного шифрования. Система может очистить кэш. При получении данных архив очищается от замеров старше 30 дней. Успешное подключение другого телефона заменяет прежнюю историю. Отключите опцию и подтвердите удаление, чтобы стереть архив. Архив не участвует в оповещениях.
- **Отсрочки.** Разрешите синхронизацию на Android и включите её отдельно на каждом доверенном компьютере. Пауза до 30 минут и её отмена передаются при следующем опросе через телефон. Применяется только последнее совпадающее событие. При обрыве связи отсрочка локальная. Телефон хранит паузу в памяти службы передачи. Оповещения xDrip+ не меняются.
- **Виджет и тесты.** В компактном режиме есть мини-график за 3 часа. В настройках можно включить цветную рамку. Рядом с показанием видны маршрут и задержка, а при разрешении на телефоне — заряд и срок сенсора. В меню «Тест» выберите тип события. На Android доступна имитация сбоя источника. «Проверить подключение» помогает найти причину неполадок на каждой платформе.
- **Обновления.** Перед загрузкой видны заметки к выпуску, если автор их добавил. При исчерпании лимита GitHub автоматическая проверка откладывается на час. Галочка «Получать обновления из Beta» на каждом устройстве добавляет бета-версии к стабильным выпускам. Альфы исключены. По умолчанию галочка снята. Отключение не откатывает установленную версию.
- **График.** Включите историю на телефоне. Наведите курсор на замер, чтобы увидеть время и значение. Сводка за последние 24 часа показывает среднее по замерам, минимум, максимум и долю учтённого времени строго между порогами виджета. До следующего замера учитывается предыдущее значение. Интервалы длиннее 10 минут пропускаются. «Учтено» показывает длительность в часах и минутах.
- **Виджет.** В разделе «Оповещения и диагностика» выберите палитру, скройте разницу или сводку. Для синхронизации включите «Синхронизировать виджет через телефон» на каждом компьютере. Первый компьютер сохраняет на телефоне режим, часовой период графика, палитру и видимость разницы и сводки. Остальные получают их при следующем запросе. При одновременных изменениях действует последняя запись. Пороги и звуки остаются локальными.
- **Напоминания.** Включите «Передавать заряд и дату сенсора» на Android и напоминания на компьютере. При заряде до 20% включительно без зарядки, в последние сутки и по достижении указанной даты появится напоминание. Оно ждёт обычного показания без активного предупреждения.
- **Связь.** После сна и смены сети подключение восстанавливается автоматически. В журнале видны события сети и задержки перед повторными попытками.

### Настройка связи и уведомлений

1. Войдите в одну сеть Tailscale на обоих устройствах через GlucoPulse. На Android начните настройку или добавление компьютера. Дождитесь поля для адреса. На компьютере откройте QR-код в настройках. На телефоне нажмите «Сканировать QR-код компьютера», разрешите камеру и подтвердите адрес. Сохраните подставленный адрес телефона на компьютере. Код одноразовый, действует две минуты. Можно по-прежнему ввести адрес вручную.
2. Для прямой передачи в одной сети включите на телефоне «Разрешить защищённый Wi-Fi» и оставьте приоритет Wi-Fi на компьютере. По умолчанию телефон не открывает локальный порт. Компьютер получает параметры через Tailscale, затем пробует TLS 1.3 по локальной сети. Если прямой путь недоступен, приложение возвращается к Tailscale. Он нужен при запуске и для обновления доступа примерно каждые 29 минут. VPN и гостевые сети могут блокировать связь. Не открывайте порты на роутере.
3. Проверьте путь передачи, время ответа, последнюю связь и источник данных в приложении на компьютере. Передача заряда и даты окончания сенсора включается отдельно на телефоне. Дату укажите вручную.
4. Задайте часы тишины отдельно для будней и выходных. На компьютере доступны повторы по типам, нарастание звука для некритичных событий, журнал и отмена паузы. На Android эти напоминания касаются сбоев источника. Громкостью управляет система, за предупреждения о сахаре на телефоне отвечает xDrip+.
5. Если доступна более новая версия, подтвердите загрузку. Перед установкой GlucoPulse проверит подпись списка файлов и контрольную сумму. Если проверка не прошла, установка не начнётся.

**Preview build.** Downloads and the main guide below cover stable 1.8.0. Install 1.10.2-beta.4 on the phone and computers to try these features.

**Game mode.** Under Desktop → Game activation, choose Manual, Selected game or Any full-screen game. If detection misses a game, use Selected game. Privacy mode takes priority.

Open Alerts & diagnostics → Desktop to configure game mode, privacy, display, global shortcuts, audio outputs and speech. The full chart now shows changes over 5, 15, 30 and 60 minutes. [Beta release notes](CHANGELOG.md)

- **Desktop history.** Enable “Save 30 days locally” in “Alerts & diagnostics”. History builds up from activation, with up to 24 hours of initial data from Android. Select 3, 7, 14 or 30 days. Zoom with the wheel and drag to pan. Statistics cover the whole selected period, or 24 hours in hourly mode. Arrows indicate the percentage of covered time at or beyond each threshold. CV is the population standard deviation as a percentage of the mean. Gaps count intervals longer than ten minutes.
- **Storage.** Readings and timestamps are saved in the user cache without additional encryption. The OS may clear the cache. New data prunes readings older than 30 days. Connecting to a different phone successfully replaces the archive. Disable the option and confirm deletion to erase it. Cached samples never trigger alerts.
- **Snoozes.** Allow snooze sync on Android and enable it separately on each trusted computer. The phone relays one active snooze of up to 30 minutes or its cancellation on the next poll. Only the matching event is affected. Disconnection snoozes stay local. The phone holds the pause in memory while sharing runs. xDrip+ alerts are unaffected.
- **Widget and testing.** Compact mode adds a three-hour sparkline. Enable a status border in settings. The widget shows the route, latency and optional phone battery and sensor end time. Choose an event under “Test” or simulate an outage on Android. Use “Run connection checks” on each platform to diagnose issues.
- **Updates.** Release notes appear before download when supplied. Automatic checks pause for an hour when GitHub rate limits are reached. Enable “Receive Beta updates” on each device to include betas alongside stable releases. Alphas are excluded. Turning the option off does not downgrade the app.
- **Chart.** Enable history on Android. Hover over a sample for its time and value. The rolling 24-hour summary shows the sample mean, minimum, maximum and percentage of covered time strictly between your widget thresholds. Each reading covers the interval to the next one. Gaps over ten minutes are excluded. Covered time is shown in hours and minutes.
- **Widget.** Open “Alerts & diagnostics” to choose a palette or hide the delta or summary. Enable “Sync widget via phone” on each computer. The first computer seeds the phone with the view, hourly chart period, palette and visibility of the delta and summary. Other computers pick these up at the next poll. The last write wins. Thresholds and sounds stay local.
- **Reminders.** Enable “Share battery and sensor date” on Android and reminders on desktop. Reminders cover battery at or below 20% while unplugged, the last 24 hours and the manual sensor end date. They wait for an in-range reading without an active alert.
- **Connection.** Automatic recovery after wake and network changes logs network events and retry delays.

### Connection and alert setup

1. Sign in to the same Tailscale network in both apps. Start setup or add a computer on Android. Wait for the address field. Open the QR code in desktop settings, tap **Scan computer QR code** on Android, allow camera access and confirm the address. Save the detected phone address on the computer. Each code works once for two minutes. Manual entry remains available.
2. On the same network, enable **Allow encrypted Wi-Fi** on Android and keep Wi-Fi preferred on the computer. Local access is off by default. The computer obtains access through Tailscale, tries local TLS 1.3 and falls back to Tailscale if needed. Tailscale is required at startup and for renewal about every 29 minutes. VPNs and guest networks may block traffic. Do not forward router ports.
3. Check the route, response time, last contact and data source on the computer. Optionally share battery status and a manually entered sensor end date from the phone.
4. Set separate weekday and weekend quiet hours. Desktop alerts support per-type repeats, rising volume for noncritical events, history and snooze cancellation. Android reminders cover source failures. Android controls volume and xDrip+ handles glucose alerts on the phone.
5. Confirm the download when a newer build is available. Installation requires a valid manifest signature and a matching installer checksum.

## 1.8.0

[Новые функции и настройка / New features and setup](docs/1.8.0.md)

**Стабильная версия / Stable version 1.8.0**

[Русский](#русский) · [English](#english) · [Релиз / Release 1.8.0](https://github.com/BearRocker/GlucoPulse/releases/tag/v1.8.0)

**Скачать / Download** · [Windows x64 · EXE](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Setup.exe) · [macOS · DMG](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-macOS.dmg) · [Android ARM64 · APK](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Link.apk) · [SHA-256](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/SHA256SUMS.txt)

## Русский

GlucoPulse Link показывает на компьютере последнее измерение глюкозы из xDrip+, время замера и стрелку тренда, если она есть. Показание видно и без большого окна — рядом с часами Windows или в верхней строке меню Mac. При выходе за заданные пороги виджет предупреждает вас.

> **Оставьте оповещения xDrip+ включёнными.** Виджет служит дополнительным экраном. Во время сна компьютера, при сбое сети или остановке приложения уведомление может задержаться или не прийти. Сверяйте значение и время с основным устройством.

[Установка](#ru-install) · [Первое подключение](#ru-pair) · [Проверка](#ru-check) · [Виджет](#ru-widget) · [Автоотключение](#ru-idle) · [VPN](#ru-vpn) · [Если не работает](#ru-help) · [Обновление](#ru-update)

**Как всё связано.** Сенсор передаёт данные в xDrip+ на телефоне. GlucoPulse на том же телефоне читает последний замер. Компьютер сам запрашивает его через Tailscale — сервис, который создаёт зашифрованное соединение между вашими устройствами. Телефон и компьютер могут находиться в разных сетях. Для первого входа обоим нужен интернет.

<a name="ru-install"></a>

### 1. Установка

**Вам нужны два файла.** Один откройте на телефоне, второй — на компьютере. Если у вас Windows, достаточно запустить **`GlucoPulse-Setup.exe`**. Установщик уже содержит .NET и модуль Tailscale.

| Где открыть | Какой файл выбрать |
| --- | --- |
| Телефон с Android 8 или новее (ARM64) | [GlucoPulse-Link.apk](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Link.apk) |
| Компьютер с Windows 10 или 11 (x64) | [GlucoPulse-Setup.exe](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Setup.exe) |
| Mac с macOS 13 или новее (Intel или Apple Silicon) | [GlucoPulse-macOS.dmg](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-macOS.dmg) |

Если GitHub открыл [страницу выпуска](https://github.com/BearRocker/GlucoPulse/releases/tag/v1.8.0), найдите нужный файл в **Assets**. Файлы **Source code** для установки не нужны.

#### Сначала на телефоне

1. Откройте [xDrip+](https://github.com/NightscoutFoundation/xDrip) и убедитесь, что видите свежий замер. Сенсор остаётся подключён к xDrip+.
2. В xDrip+ откройте **Настройки → Взаимодействие с приложениями** (Inter-app settings). Включите **xDrip Web Service**. Похожий переключатель **Open Web Service** оставьте выключенным. [Где найти эти настройки](https://psonnera.github.io/xdrip_docs/use/interapp.html).
3. В «Загрузках» телефона нажмите **GlucoPulse-Link.apk → Установить**. Если Android попросит разрешение на установку, дайте его только тому браузеру или файловому менеджеру, которым вы открыли доверенный файл. После установки разрешение можно отозвать.
4. Откройте **GlucoPulse Link → Проверить xDrip+**. Если отобразилось время свежего замера, переходите к компьютеру. Если нет, откройте [подсказки для телефона](#ru-help).

#### Если у вас Windows

1. Если старая версия запущена, щёлкните правой кнопкой по значку у часов и выберите **Выход**.
2. Откройте «Загрузки» и дважды нажмите **GlucoPulse-Setup.exe**. Если Windows скрывает окончания файлов, ищите **GlucoPulse-Setup**.
3. Нажмите **Далее**. Оставьте предложенную папку или нажмите **Обзор** и выберите другую, например `D:\Программы\GlucoPulse Link`. Если установщик сообщает, что нет доступа на запись, выберите папку в своём профиле.
4. Нажмите **Установить**. Дождитесь окончания установки, оставьте галочку запуска приложения и нажмите **Готово**. При обновлении установщик предложит ту же папку. Если выберете другую, старая копия останется на месте.
5. В следующий раз открывайте **GlucoPulse Link** с рабочего стола или из меню «Пуск». Установщик можно удалить. Чтобы удалить само приложение, найдите GlucoPulse Link в **Параметры → Приложения** и нажмите **Удалить**. Личные настройки и данные входа сохранятся.

Теперь [свяжите телефон с компьютером](#ru-pair). Инструкцию для Mac можно пропустить.

#### Если у вас Mac

1. Откройте **GlucoPulse-macOS.dmg** в «Загрузках». Если GlucoPulse уже работает, завершите его через **⌘Q**.
2. Перетащите **GlucoPulse Link** в папку **Программы**. Извлеките диск в Finder и запустите приложение из «Программ».
3. Перейдите к [подключению телефона](#ru-pair). Если виджет открылся на английском, выберите **Settings → Language → Русский**.

<details>
<summary>Windows или Mac предупреждает о неизвестном разработчике</summary>

Для Windows используется самоподписанный сертификат проекта. На Mac подпись локальная, приложение не проходило нотариальную проверку Apple. Система может не подтвердить издателя. Проверьте происхождение файла. Если оно вызывает сомнения или система сообщает о вредоносной программе, остановите установку. Не отключайте защиту компьютера и не добавляйте сертификат в доверенные.

На Mac для проверенной копии после первой попытки запуска откройте **Системные настройки → Конфиденциальность и безопасность**. Если рядом с GlucoPulse есть кнопка открытия, воспользуйтесь ей. [Инструкция Apple](https://support.apple.com/ru-ru/102445).

</details>

<details>
<summary>У меня GlucoPulse-Windows.zip вместо установщика</summary>

Для перехода на 1.8.0 скачайте [установщик Windows](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Setup.exe). Для запуска старой переносимой сборки из ZIP требуется [.NET Desktop Runtime 10.0.x для Windows x64](https://dotnet.microsoft.com/en-us/download/dotnet/10.0). Установите эту среду, щёлкните правой кнопкой по архиву, выберите **Извлечь всё** и откройте **GlucoPulse.exe** из распакованной папки. Если у вас есть новый установщик, используйте его и пропустите эти шаги.

</details>

<a name="ru-pair"></a>

### 2. Как связать телефон и компьютер

**Используйте один и тот же личный аккаунт Tailscale на обоих устройствах.** Вход откроется в браузере. Если аккаунта ещё нет, создайте его при первом входе. Участия в одной общей сети под разными аккаунтами недостаточно. Отдельно устанавливать Tailscale, Termux или второй системный VPN не требуется.

| Где посмотреть адрес в GlucoPulse | Пример | Куда ввести |
| --- | --- | --- |
| Компьютер → Настройки → **Этот ПК** или **Этот Mac** | `100.90.10.8` | На телефоне в поле **IP компьютера** |
| Телефон → **IP телефона** | `100.85.20.4` | На компьютере в поле **IP телефона** |

Адреса в таблице вымышлены. **IP — это адрес устройства.** Перепишите свои четыре числа с точками, без пробелов, `http://` и номера порта. Используйте адреса из GlucoPulse, даже если у вас уже установлен Tailscale. Адрес домашнего Wi-Fi вида `192.168.…` и адрес `127.0.0.1` для привязки не подходят.

1. **На компьютере** откройте **Настройки**. Нажмите **Войти** или **Войти в Tailscale**. Если видите **Подключить Tailscale**, сначала нажмите эту кнопку. Завершите вход в браузере и вернитесь к виджету. Дождитесь адреса **Этот ПК** или **Этот Mac**. Если адрес уже виден, вход выполнен.
2. **На телефоне** нажмите **Начать настройку**. Если есть сохранённые компьютеры, кнопка называется **Включить передачу**. Разрешите уведомления, чтобы видеть состояние фоновой службы. Если видите **Отключиться от Tailscale**, служба уже запущена.
3. Нажмите **Войти в Tailscale**, если кнопка появилась. Проверьте аккаунт в браузере, подтвердите подключение и вернитесь в GlucoPulse. Дождитесь поля **IP компьютера**.
4. Введите на телефоне адрес **компьютера** из шага 1. Нажмите **Добавить компьютер**. Дождитесь сообщения **Доступ для компьютера включён**. Проверьте галочку у его адреса.
5. **На компьютере** введите адрес **телефона** из GlucoPulse. В полях **Нижний** и **Верхний** укажите свои пороги оповещений в ммоль/л. Значения должны быть больше 0 и меньше 100, верхнее больше нижнего. Допускается одна цифра после запятой. Не переносите числа в мг/дл без перевода единиц.
6. Нажмите **Сохранить и подключить**. Кнопка **Назад** только возвращает к предыдущему экрану. Дождитесь значения и времени замера.

<details>
<summary>Примеры экранов телефона и настроек компьютера</summary>

<img src="docs/android-ru.png" height="410" alt="Пример экрана GlucoPulse на Android">
<img src="docs/settings-ru.png" height="410" alt="Настройки виджета на русском языке">

На иллюстрациях показан пример интерфейса. В 1.8.0 есть дополнительные переключатели. Используйте свои адреса и пороги.

</details>

<a name="ru-check"></a>

### 3. Как убедиться, что всё работает

1. Нажмите **Обновить** на компьютере. На телефоне строка **Последний запрос … с назад** должна показать недавний запрос. Это подтверждает обращение одного из разрешённых компьютеров. При нескольких виджетах проверьте каждый отдельно.
2. Сравните **время измерения** и значение с xDrip+. Виджет делит мг/дл на 18 и округляет до одного знака. Повторный запрос может показать то же число, пока сенсор не передал новый замер.
3. Нажмите **Тест** на компьютере. Убедитесь, что видите сообщение и слышите звук. На Mac нажмите **Закрыть** в тестовом оповещении. Тест проверяет только местное оповещение, поэтому важны и первые два шага.
4. Если планируете пользоваться виджетом вне дома, оставьте компьютер в интернете, переключите телефон с Wi-Fi на мобильные данные и повторите проверку. После смены сети дайте приложению время переподключиться.

<a name="ru-widget"></a>

### 4. Виджет и уведомления

**Показание видно и в пределах диапазона.** Всплывающее предупреждение появляется отдельно. Оно может сообщить о низком или высоком значении, пропаже связи, отсутствии или устаревании данных. Прочитайте заголовок сообщения.

| Задача | Что сделать |
| --- | --- |
| Видеть значение рядом с часами | На Windows нажмите стрелку скрытых значков и перетащите GlucoPulse к часам. Правый щелчок по значку открывает меню с параметрами панели задач. На Mac ищите значение в верхней строке меню. |
| Оставить маленькое окно | Нажмите на индикатор, выберите **Закрепить**, перетащите окно за показание. Кнопка **Открыть виджет** возвращает полный вид. |
| Оставить большой виджет поверх других окон | Включите **Поверх окон**. Перемещайте виджет за область показания или свободный фон. |
| Продолжать получать замеры | **Сверните** основное окно. На Windows оно скроется в трей. Закрытие основного окна завершает работу. Во сне компьютер не запрашивает данные. |
| Запускать виджет автоматически | В **Настройках** включите **Запускать при входе**. На Mac при необходимости подтвердите разрешение в объектах входа. Приложение запускается после входа пользователя в систему. |
| Изменить частоту | **Настройки → Интервал опроса**. Выберите 30 секунд (по умолчанию), 1, 3 или 5 минут. Выбор сохраняется сразу. **Обновить** запрашивает данные вручную. |
| Настроить внешний вид | **Светлая тема** переключает светлый и тёмно-серый фон. **Цвет акцента** задаётся отдельно на каждом устройстве. На Android доступны ползунки RGB и код цвета. |
| Изменить непрозрачность | Нажмите на показание у часов, затем на значок ползунков рядом с **Открыть виджет**. Выберите от 30 до 100% и нажмите галочку, чтобы скрыть ползунок. Значение сразу сохраняется для обоих размеров виджета. |

- Интервал опроса влияет на задержку уведомления. Например, при опросе раз в 5 минут новый замер может появиться в виджете почти на 5 минут позже даже при хорошей связи. Частота измерений сенсора не меняется.
- Порог срабатывает и при точном совпадении. По умолчанию повтор возможен через 15 минут при следующей проверке. В разделе **Уведомления** можно изменить интервал и задать режим тишины. Для графика включите **История за 24 ч для выбранных ПК** на Android и выберите **График** в маленьком окне у часов. [Настройка виджета и звуков](docs/1.8.0.md#на-компьютере).
- При кратком обрыве связи в основном окне может остаться число с пометкой **Нет связи · последний замер**. В трее появится прочерк. Когда с момента **измерения** пройдёт 15 минут, число скрывается. Если время замера оказалось в будущем, виджет показывает его дату и время. Проверьте автоматическую настройку часов на обоих устройствах.

<a name="ru-idle"></a>

### 5. Несколько компьютеров и автоотключение Android

Для второго компьютера повторите вход и добавление с его собственным адресом. В каждый виджет впишите один и тот же **IP телефона**. В списке **Компьютеры** можно отметить сразу несколько адресов. Снимите галочку для временного запрета доступа. Нажмите **× → Удалить**, чтобы забыть компьютер.

**Автоотключение** учитывает запросы всех выбранных компьютеров. Выберите 15, 20, 30, 60 минут или «Никогда». В таблице показан стандартный интервал 20 минут.

| Что произошло | Что делает телефон |
| --- | --- |
| Хотя бы один отмеченный компьютер отправил разрешённый запрос | Снова отсчитывает 20 минут, даже если xDrip+ не вернул свежего замера. |
| Вы нажали **Проверить xDrip+** на телефоне | Проверяет источник локально. Таймер продолжает идти. |
| Телефон потерял сеть или восстанавливает Tailscale | Показывает **Подключение · таймер на паузе**. После восстановления начинает полные 20 минут заново. |
| Все компьютеры уснули, виджеты закрыты или VPN компьютера мешает запросам, а телефон остаётся на связи | Через 20 минут без запросов отключает передачу и её автозапуск. Пробуждение компьютера само по себе передачу не включит. |

Если видите **Отключено из-за простоя**, нажмите **Включить передачу** на телефоне, затем **Обновить** на компьютере. Чтобы виджет снова заработал после ночного сна без действий на телефоне, отключите этот таймер и оставьте передачу включённой.

- После перезагрузки Android пытается возобновить включённую передачу. Если этого не произошло, откройте приложение, проверьте разрешения фоновой работы и автозапуска. После принудительной остановки откройте приложение вручную.
- **Отключиться от Tailscale** на телефоне останавливает передачу для всех и отключает её автозапуск. На компьютере эта кнопка приостанавливает только данный виджет до нажатия **Подключить Tailscale**, в том числе после перезапуска. Сохранённые устройства остаются в аккаунте.

<a name="ru-vpn"></a>

### 6. RedShield, INCY и другие VPN

Начните с выключенной опции **Предпочитать сеть без VPN**. Тогда приложение может использовать обычный маршрут системы, в том числе через работающий VPN. Если связь нестабильна, изменяйте настройку на одном устройстве за раз и проверяйте результат кнопкой **Обновить**.

- **Android.** При активном VPN приложение может выбрать доступную сеть вне него. Приоритет у Wi-Fi, также могут использоваться мобильные данные. Если хотите, чтобы трафик шёл только по правилам вашего VPN, оставьте опцию выключенной.
- **macOS.** При включённой опции виджет сначала пробует физическую сеть. Если запрос не проходит, виджет пересоздаёт соединение по системному маршруту. При проверке с RedShield первый запрос не прошёл, затем два запроса подряд прошли через ретранслятор. Если связь не восстанавливается, проверьте, какую копию приложения вы открыли.
- **Windows.** Опция влияет на выбор сети для системных TCP-соединений. Она не исключает весь трафик из VPN. Если связь пропадает только с VPN, попробуйте оба положения переключателя и проверьте правила VPN.

**Как читать статус.** На Android «физическая сеть» и «системный маршрут» показывают выбор сети телефона. На компьютере **локальная сеть** означает прямой путь внутри локальной сети, **напрямую** — прямое соединение между устройствами, **через ретранслятор** — зашифрованные пакеты проходят через промежуточный сервер Tailscale. Ретранслятор — штатный режим. Статус «напрямую» сам по себе не доказывает, что системный VPN выключен.

После смены сети приложения пытаются восстановить связь. При повторных сбоях задержки между попытками составляют 3, 5, 10 и затем 30 секунд. Сам запрос тоже занимает время. Если VPN запрещает нужные подключения, автоматическое восстановление не гарантировано.

<a name="ru-help"></a>

### 7. Если что-то не работает

Проверяйте по порядку — сначала телефон, затем привязку, потом виджет.

| Что видите | Что проверить |
| --- | --- |
| **Нет ответа. Проверьте xDrip Web Service** | На том же телефоне откройте в браузере `http://127.0.0.1:17580/sgv.json?count=1`. Если страница не открывается, проверьте запуск xDrip+ и переключатель веб-сервиса. **Open Web Service** оставьте выключенным. |
| Браузер показывает `[]` или приложение пишет **Нет измерений** | Сервис отвечает, но список пуст. Проверьте, поступают ли замеры в xDrip+. Текст с данными в квадратных скобках означает, что сервис вернул запись. Не публикуйте этот текст. |
| **Не удалось запустить модуль ARM64** | Проверьте, поддерживает ли система телефона 64-битные приложения ARM. Одного 64-битного процессора при 32-битной системе недостаточно. |
| Нет кнопки входа или адреса | Если адрес уже виден, вход выполнен. Иначе проверьте интернет, браузер и завершите вход. Откройте [список устройств Tailscale](https://login.tailscale.com/admin/machines) и проверьте оба подключения GlucoPulse. |
| **Компьютер не найден** или отказ в доступе | Сверьте аккаунты и адреса по таблице выше. Проверьте галочку у компьютера. После переустановки удалите старую привязку на телефоне и добавьте компьютер заново, даже если цифры не изменились. |
| **Нет связи**, прочерк или старый замер | Проверьте передачу на телефоне и время последнего запроса. Нажмите **Обновить**. Если запросов нет, проверьте таймер, сон компьютера, IP и VPN. Если запросы есть, проверьте время замера в xDrip+. |
| Проблема появляется при блокировке телефона | Проверьте, разрешает ли Android фоновую работу GlucoPulse и xDrip+. Проверьте ограничения батареи и мобильных данных для этих приложений. |
| Число видно, но нет предупреждений | Проверьте пороги и нажмите **Тест**. Проверьте громкость и устройство вывода звука. На Windows проверьте системные уведомления и режим «Не беспокоить». |
| После обновления нет новых настроек | Полностью закройте старый виджет, включая значок в трее. Откройте новую копию из постоянной папки. Проверьте, какая копия запускается при входе. |

**Конфиденциальность.** GlucoPulse проверяет аккаунт, адрес, идентификатор устройства и галочку доступа. По умолчанию телефон отправляет только последний замер, его время и тренд. Если включить историю, выбранным компьютерам будут доступны до 350 замеров за последние сутки. При ограничениях в Tailscale разрешите соединение от виджета к телефону на TCP `18761` внутри Tailscale. Не открывайте порты на роутере. Секрет xDrip+ для настройки не нужен. При потере компьютера снимите галочку на телефоне и удалите устройство из аккаунта Tailscale. Для обращения за помощью сообщите версии приложений, систему и текст ошибки. Скройте показания, адреса, данные аккаунта и ссылки входа.

<a name="ru-update"></a>

### 8. Обновление с предыдущей версии

Если вы уже установили тестовую сборку 1.8.0, скачайте файлы выпуска вручную. Приложение сравнивает номера версий и не предложит обновление с тем же номером.

При запуске GlucoPulse проверяет [последний стабильный выпуск](https://github.com/BearRocker/GlucoPulse/releases/latest) на GitHub. Успешный результат сохраняется на сутки. Проверка повторяется, пока работает виджет, открыто приложение Android или включена передача на телефоне. GitHub получает обычный сетевой запрос без показаний и адресов привязанных устройств.

На Mac откройте **Настройки → Обновления**, на Windows прокрутите **Настройки** вниз, на Android найдите раздел **Обновления** внизу экрана. Здесь можно отключить ежедневную проверку или нажать **Проверить** в любой момент. Если доступна новая версия, нажмите на её номер, чтобы открыть GitHub, и выберите файл для своего устройства. Установка выполняется вручную.

1. На Android установите новый APK поверх старого, чтобы сохранить настройки. Если подпись не совпадает, сначала проверьте происхождение файла. Удаление приложения может потребовать повторного входа и привязки.
2. Завершите виджет. На Windows запустите новый `GlucoPulse-Setup.exe`. Если раньше пользовались ZIP, после установки запускайте виджет через «Пуск». На Mac замените приложение целиком. Сохраните прежнюю копию до проверки новой. Если раньше использовали мост Termux, после перехода остановите его и отключите его автозапуск.
3. Проверьте выбранные компьютеры, пороги, интервал, автозапуск и таймер Android. Повторите [проверку связи и уведомлений](#ru-check).

---

## English

GlucoPulse Link shows the latest xDrip+ glucose reading, measurement time and trend arrow when available. You can see the value next to the Windows clock or in the Mac menu bar even when the main window is minimized. The widget warns you when a reading reaches or crosses your thresholds.

> **Keep xDrip+ alerts enabled.** Use the widget as a secondary display. Computer sleep, connection problems or a stopped app can delay or prevent alerts. Check the reading and time on your primary device.

[Install](#en-install) · [Pair devices](#en-pair) · [Verify](#en-check) · [Widget](#en-widget) · [Auto-stop](#en-idle) · [VPN](#en-vpn) · [Troubleshooting](#en-help) · [Update](#en-update)

**How it works.** The sensor sends readings to xDrip+ on your phone. GlucoPulse on the same phone reads the latest measurement. Your computer requests it through Tailscale, a service that creates an encrypted connection between your devices. The devices can use different networks. Both need internet access for initial sign-in.

<a name="en-install"></a>

### 1. Installation

**You need two files.** Open one on your phone and the other on your computer. On Windows, just run **`GlucoPulse-Setup.exe`**. It includes .NET and the Tailscale component.

| Open on | File to choose |
| --- | --- |
| Android 8 or later (ARM64) | [GlucoPulse-Link.apk](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Link.apk) |
| Windows 10 or 11 (x64) | [GlucoPulse-Setup.exe](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Setup.exe) |
| macOS 13 or later (Intel or Apple Silicon) | [GlucoPulse-macOS.dmg](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-macOS.dmg) |

On the [release page](https://github.com/BearRocker/GlucoPulse/releases/tag/v1.8.0), look for the file under **Assets**. Skip the **Source code** downloads.

#### Start on your phone

1. Open [xDrip+](https://github.com/NightscoutFoundation/xDrip) and check that you have a recent reading. Leave the sensor connected to xDrip+.
2. In xDrip+, go to **Settings → Inter-app settings**. Turn on **xDrip Web Service**. Leave the similarly named **Open Web Service** off. [Find these settings](https://psonnera.github.io/xdrip_docs/use/interapp.html).
3. In Downloads, tap **GlucoPulse-Link.apk → Install**. If Android asks for permission, allow installation only for the browser or file manager you used to open the trusted file. You can revoke this permission afterwards.
4. Open **GlucoPulse Link → Check xDrip+**. If you see a recent measurement time, continue on your computer. Otherwise, [check the phone first](#en-help).

#### If you use Windows

1. If an older copy is running, right-click its icon next to the clock and choose **Exit**.
2. Open Downloads and double-click **GlucoPulse-Setup.exe**. If Windows hides file extensions, look for **GlucoPulse-Setup**.
3. Click **Next**. Keep the suggested folder or click **Browse** to choose another one, such as `D:\Apps\GlucoPulse Link`. If setup cannot write to the folder, choose one in your user profile.
4. Click **Install**. Wait for setup to finish, leave the launch option checked and click **Finish**. Updates default to the same folder. If you choose a different one, the previous copy stays in its original folder.
5. Next time, open **GlucoPulse Link** from your desktop or Start menu. You can delete the installer. To remove the app, find GlucoPulse Link under **Settings → Apps** and click **Uninstall**. Your preferences and sign-in data remain on the computer.

Now [pair your phone and computer](#en-pair). You can skip the Mac instructions.

#### If you use a Mac

1. Open **GlucoPulse-macOS.dmg** in Downloads. Quit any running copy of GlucoPulse with **⌘Q**.
2. Drag **GlucoPulse Link** to **Applications**. Eject the disk in Finder and launch the app from Applications.
3. Continue to [pairing](#en-pair). If the widget opens in Russian, select **Настройки → Язык → English**.

<details>
<summary>Windows or macOS warns about an unknown publisher</summary>

The Windows installer uses a self-signed project certificate. The Mac app is ad hoc signed and has not been notarized by Apple. Your system may be unable to verify the publisher. Check where the file came from. Stop if you are unsure or if your system reports malware. Keep device protection enabled and leave the certificate out of your trusted store.

For a trusted Mac copy, after the first launch attempt go to **System Settings → Privacy & Security**. If **Open Anyway** appears next to GlucoPulse, use it to open the app. See [Apple’s instructions](https://support.apple.com/en-us/102445).

</details>

<details>
<summary>I have GlucoPulse-Windows.zip instead of the installer</summary>

To upgrade to 1.8.0, download the [Windows installer](https://github.com/BearRocker/GlucoPulse/releases/download/v1.8.0/GlucoPulse-Setup.exe). The older ZIP contains the portable build. It requires [.NET Desktop Runtime 10.0.x for Windows x64](https://dotnet.microsoft.com/en-us/download/dotnet/10.0). Install the runtime, right-click the ZIP, select **Extract All** and open **GlucoPulse.exe** in the extracted folder. If you have the new installer, use it and skip these steps.

</details>

<a name="en-pair"></a>

### 2. Pair your phone and computer

**Use the same personal Tailscale account on both devices.** Sign-in opens in a browser. Create an account during the first sign-in if needed. Two different accounts in the same shared network will not work. Tailscale is built in. There is no need to install a separate Tailscale client, Termux or another system VPN.

| Where to find the address in GlucoPulse | Example | Where to enter it |
| --- | --- | --- |
| Computer → Settings → **This PC** or **This Mac** | `100.90.10.8` | **Computer IP** on your phone |
| Phone → **Phone IP** | `100.85.20.4` | **Phone IP** on your computer |

The examples are fictional. **An IP is a device address.** Copy your own four numbers separated by dots. Leave out spaces, `http://` and port numbers. Use the addresses shown by GlucoPulse even if you already use Tailscale. A home Wi-Fi address like `192.168.…` or the local address `127.0.0.1` will not work here.

1. **On your computer**, open **Settings**. Click **Sign in** or **Sign in to Tailscale**. If you see **Connect to Tailscale**, click it first. Finish sign-in in the browser, then return to the widget. Wait for **This PC** or **This Mac** and its address. If you already see an address, you are signed in.
2. **On your phone**, tap **Start setup**. With saved computers the button reads **Start sharing**. Allow notifications so you can see the background service status. If the button reads **Disconnect from Tailscale**, the service is already running.
3. Tap **Sign in to Tailscale** if prompted. Confirm the account in the browser, approve the connection and return to GlucoPulse. Wait for **Computer IP**.
4. On the phone, enter the **computer address** from step 1. Tap **Add computer**. Wait for **Desktop access enabled** and check that the box next to the address is selected.
5. **On the computer**, enter the **phone address** from GlucoPulse. Enter your own **Low** and **High** alert thresholds in mmol/L. Both must be greater than 0 and below 100, with High greater than Low. Use up to one decimal place. Convert any mg/dL thresholds to mmol/L before entering them.
6. Click **Save and connect**. **Back** only returns to the previous screen. Wait for a value and measurement time.

<details>
<summary>Example phone and desktop settings screens</summary>

<img src="docs/android.png" height="410" alt="Example GlucoPulse screen on Android">
<img src="docs/settings-en.png" height="410" alt="Desktop widget settings in English">

These examples illustrate the layout. 1.8.0 has additional switches. Use your own addresses and thresholds.

</details>

<a name="en-check"></a>

### 3. Check that everything works

1. Click **Refresh** on the computer. **Last request … s ago** on Android should show a recent request. This means one of the selected computers contacted the phone. Check each widget separately if you have several.
2. Compare the **measurement time** and value with xDrip+. The widget divides mg/dL by 18 and rounds to one decimal place. A second request can show the same number until the sensor sends another measurement.
3. Click **Test** on the computer. Check that you see the message and hear the sound. On Mac click **Dismiss** in the test alert. This checks only the desktop alert, so complete the first two checks as well.
4. To check use away from home, keep the computer online, switch the phone from Wi-Fi to mobile data and repeat the check. Allow time for reconnection.

<a name="en-widget"></a>

### 4. Widget and alerts

**The widget also shows readings within range.** A separate alert can indicate low or high glucose, lost connectivity, missing data or an old reading. Read the heading to identify the cause.

| Goal | What to do |
| --- | --- |
| See the value near the clock | On Windows open the hidden icons arrow and drag GlucoPulse beside the clock. Right-click the icon for taskbar settings. On Mac look in the menu bar at the top of the screen. |
| Keep a small window visible | Click the indicator, select **Pin** and drag the reading to reposition it. **Open widget** returns to the full view. |
| Keep the full widget above other windows | Enable **Always on top**. Drag the reading or empty background to move it. |
| Keep receiving readings | **Minimize** the main window. On Windows it hides in the tray. Closing the main window quits the app. A sleeping computer cannot request readings. |
| Start automatically | Enable **Settings → Launch at login**. On Mac approve the login item if prompted. The widget starts when you sign in to the computer. |
| Adjust polling | **Settings → Refresh interval** offers 30 seconds (default), 1, 3 or 5 minutes. Changes save immediately. **Refresh** makes a manual request. |
| Change appearance | Toggle **Light theme** for light or charcoal. Choose **Accent color** on each device. Android has RGB sliders and a hex field. |
| Adjust opacity | Click the reading near the clock, then the sliders icon next to **Open widget**. Choose 30–100% and click the checkmark to hide the slider. Changes save immediately for both widget sizes. |

- A five-minute interval can delay the display of a new reading by almost five minutes even on a healthy connection. It does not change how often the sensor measures.
- A reading equal to a threshold triggers an alert. By default it can repeat on the next check after 15 minutes. Change repeats and quiet hours under **Notifications**. To see the chart, enable **Share up to 24 h with selected PCs** on Android and select **Chart** in the small window near the clock. [Widget and sound settings](docs/1.8.0.md#phone-and-desktop-settings).
- During a brief outage, the main window can show **Offline · last reading**. The tray displays a dash. The value disappears once the **measurement** is 15 minutes old. Future timestamps are shown with their date and time. Check automatic clock settings on both devices.

<a name="en-idle"></a>

### 5. Multiple computers and Android auto-stop

Sign in on each additional computer and add its own address to the phone. Enter the same **Phone IP** in every widget. You can select multiple addresses under **Computers**. Uncheck an address to suspend access temporarily. Tap **× → Remove** to forget a computer.

**Auto-stop** counts requests from all selected computers. Choose 15, 20, 30 or 60 minutes or Never. The table uses the default 20 minutes.

| What happens | What the phone does |
| --- | --- |
| Any selected computer sends an authorized request | Restarts the 20-minute timer even if xDrip+ cannot supply a fresh reading. |
| You tap **Check xDrip+** on the phone | Checks the local source. The timer keeps counting. |
| The phone loses connectivity or Tailscale is reconnecting | Shows **Reconnecting · idle timer paused**. A full 20-minute interval starts after recovery. |
| All computers sleep, widgets close or a computer VPN blocks requests while the phone remains online | Stops sharing and automatic startup after 20 minutes without requests. Waking a computer alone cannot restart sharing. |

If you see **Stopped due to inactivity**, tap **Start sharing** on Android, then **Refresh** on the computer. To resume monitoring after overnight sleep without touching the phone, disable the timer and leave sharing on.

- Android attempts to resume enabled sharing after reboot. If it does not, open the app and check background activity and startup permissions. After a force stop, open it manually.
- **Disconnect from Tailscale** on the phone stops sharing with everyone and disables automatic startup. On a computer it pauses only that widget, including after a restart, until you click **Connect to Tailscale**. The account retains the devices.

<a name="en-vpn"></a>

### 6. RedShield, INCY and other VPNs

Start with **Prefer a network without VPN** off. This allows the app to follow the system route, which can include a running VPN. If the connection is unreliable, change the setting on one device at a time and click **Refresh** to check the result.

- **Android.** When a VPN is active, the app can try an available network outside it. Wi-Fi has priority, but mobile data may also be used. Leave the switch off if traffic should follow your VPN policy exclusively.
- **macOS.** With the switch on, the widget tries the physical network first. If the request fails, the widget recreates the connection using the system route. In a RedShield test the first request failed, then two requests succeeded through a relay. If this switch does not happen, check which copy of the app you launched.
- **Windows.** The setting affects network selection for system TCP connections only. Some traffic may still use the VPN. If connectivity fails only with the VPN active, try both switch positions and check the VPN rules.

**Reading the status.** Android’s “physical network” and “system route” describe the phone’s choice of network. On the computer, **local network** indicates a direct local path, **direct** indicates a peer-to-peer connection and **relay** means an intermediate Tailscale server forwards encrypted packets. Relay is a normal operating mode. A direct connection alone does not tell you whether the system VPN is active.

The apps attempt to reconnect after network changes. Repeated failures lead to waits of 3, 5, 10 and then 30 seconds between attempts. Requests themselves also take time. A VPN that blocks required connections can prevent automatic recovery.

<a name="en-help"></a>

### 7. Troubleshooting

Start with the phone, then check pairing and finally the widget.

| Symptom | What to check |
| --- | --- |
| **No response. Check xDrip Web Service.** | In a browser on the same phone, open `http://127.0.0.1:17580/sgv.json?count=1`. If it fails, check that xDrip+ is running with the web service enabled. Keep **Open Web Service** off. |
| The browser shows `[]` or the app reports **No readings** | The service is responding with an empty list. Check that xDrip+ receives measurements. A record inside square brackets means the service returned data. Keep that text private. |
| **Could not start the ARM64 module** | Check that Android supports 64-bit ARM apps. A 64-bit processor with a 32-bit operating system is insufficient. |
| Missing sign-in button or address | An address means you are signed in. Otherwise check the browser and internet connection and complete sign-in. Check both GlucoPulse devices in the [Tailscale device list](https://login.tailscale.com/admin/machines). |
| **Computer not found** or access denied | Compare accounts and addresses with the pairing table. Check the computer’s box on the phone. After reinstallation, remove the old pairing and add the computer again even if its address is unchanged. |
| Offline, dash or old reading | Check sharing and the last request time on Android. Click **Refresh**. If requests are missing, check the timer, computer sleep, IP and VPN. If they arrive, check the measurement time in xDrip+. |
| Connection fails when the phone locks | Check Android background activity, battery restrictions and mobile data permissions for both GlucoPulse and xDrip+. |
| Value visible but no alert | Check thresholds and click **Test**. Check sound volume and output device. On Windows check notification permissions and Do Not Disturb. |
| New settings missing after update | Quit the old widget completely, including its tray icon. Open the new copy from its permanent folder. Check which copy launches at login. |

**Privacy.** GlucoPulse checks the account, address, device identity and access checkbox. By default the phone returns only the latest value, time and trend. Enabling history gives selected computers access to up to 350 readings from the last 24 hours. With restricted Tailscale access rules, allow the widget to reach the phone on TCP `18761` inside Tailscale. Keep router ports closed. Setup requires no xDrip+ secret. If a computer is lost, uncheck it on the phone and remove it from Tailscale. When requesting help, include app versions, operating system and error text. Hide readings, addresses, account details and sign-in links.

<a name="en-update"></a>

### 8. Updating from a previous version

If you installed an early build numbered 1.8.0, download the final files manually. The update checker only offers higher version numbers.

At startup, GlucoPulse checks the [latest stable release](https://github.com/BearRocker/GlucoPulse/releases/latest) on GitHub. Successful checks are cached for 24 hours. Checks continue while the widget runs, the Android app is open or phone sharing is active. The GitHub request contains no readings or paired device addresses.

On Mac, open **Settings → Updates**. On Windows, scroll to the bottom of **Settings**. On Android, find **Updates** near the bottom of the screen. You can turn off daily checks or select **Check now** at any time. When an update is available, click its version to open GitHub and choose the file for your device. Installation is manual.

1. Install the new Android APK over the existing app to preserve settings. If signatures differ, check the file source first. Uninstalling may require a new sign-in and pairing.
2. Quit the widget. On Windows run the new `GlucoPulse-Setup.exe`. If you previously used the ZIP, use the Start menu shortcut after installation. On Mac replace the entire app. Keep the old copy until the new one works. If you used a Termux bridge, stop it and disable its boot script after switching.
3. Check selected computers, thresholds, refresh interval, startup and the Android timer. Repeat the [connection and alert checks](#en-check).
