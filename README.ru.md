# Ноутбук ASUS TUF «не просыпается» после сна в Linux — исправление для Wi-Fi RTL8852BE

[English version](README.md)

## Симптомы

- Ноутбук уходит в сон (закрыли крышку или выполнили `systemctl suspend`). Вы нажимаете кнопку питания, а **экран остаётся чёрным**. Ноутбук кажется зависшим, и вы выключаете его долгим нажатием.
- После перезагрузки журнал прошлого сеанса **обрывается на `PM: suspend entry (s2idle)`**, строки `PM: suspend exit` нет:
  ```
  journalctl -b -1 -k | tail
  ```
- Это происходит и в `s2idle`, и в `deep`, с драйвером NVIDIA и без него. Поэтому кажется, что виноваты NVIDIA или BIOS. **Но это не так.**

## Причина

Wi-Fi-карта **Realtek RTL8852BE** (PCI ID `10ec:b852`, драйвер `rtw89_8852be`) во сне уходит в глубокий режим энергосбережения PCIe и **не отвечает при пробуждении**. Ядро больше минуты ждёт её и только потом сдаётся. Ноутбук на самом деле просыпается, но всё это время экран остаётся чёрным:

```
pcieport 0000:00:1c.7: broken device, retraining non-functional downstream link at 2.5GT/s
rtw89_8852be 0000:06:00.0: not ready 1023ms after resume; waiting
...
rtw89_8852be 0000:06:00.0: not ready 65535ms after resume; giving up
Hardware became unavailable upon resume. This could be a software issue prior to suspend or a hardware issue.
```

Обычно ноутбук выключают раньше, чем пройдут эти ~65 секунд. Сообщения о пробуждении не успевают записаться на диск, и по журналу кажется, что система вообще не просыпалась.

**Как нашли причину:** `sudo rtcwake -m mem -s 10`, то есть пробуждение по таймеру, без нажатия кнопок. Ноутбук проснулся через ~80 секунд вместо 10, и в журнале стало видно, кого он ждал.

## Исправление

Отключаем энергосбережение PCIe только для этой карты:

- `/etc/modprobe.d/rtw89.conf`: параметры драйвера, которые отключают ASPM L1, L1 substates, CLKREQ и режим энергосбережения прошивки;
- `/etc/udev/rules.d/90-rtw89-d3cold.rules`: запрет состояния D3cold для `10ec:b852`.

Результат: пробуждение занимает около 5 секунд вместо 65+, и Wi-Fi работает после сна. Плата за это — немного больший расход энергии на Wi-Fi, это почти незаметно.

### Установка

```bash
git clone https://github.com/adil2077kz-a11y/Asus_tuf_f16_suspend_issue.git
cd Asus_tuf_f16_suspend_issue
./check.sh            # только чтение: есть ли у вас эта карта и эта проблема
sudo ./install.sh
sudo reboot
./check.sh            # все значения должны быть Y, d3cold_allowed — 0
```

Проверка:
```bash
sudo rtcwake -m mem -s 10   # должен проснуться примерно через 10 с
systemctl suspend           # нажать кнопку питания: проснётся за несколько секунд
```

### Установка вручную

```bash
sudo cp files/rtw89.conf /etc/modprobe.d/
sudo cp files/90-rtw89-d3cold.rules /etc/udev/rules.d/
sudo dracut -f              # Fedora; Debian/Ubuntu: update-initramfs -u; Arch: mkinitcpio -P
sudo reboot
```

### Удаление

```bash
sudo ./uninstall.sh && sudo reboot
```

## Где проверено

| | |
|---|---|
| Ноутбук | ASUS TUF Gaming F16 **FX607VJB** |
| BIOS | FX607VJB.338 |
| CPU / GPU | Intel Raptor Lake + NVIDIA RTX 3050 6GB Laptop (гибрид) |
| Wi-Fi | Realtek RTL8852BE (`10ec:b852`, подсистема Foxconn) |
| ОС | Fedora 45, ядро 7.3.6, NVIDIA 620.73.04 (akmod) |
| Secure Boot | работает с включённым Secure Boot |

Исправление должно помочь на **любом** ноутбуке с RTL8852BE, если при пробуждении в журнале есть строки `not ready ... giving up`. Эта карта стоит и в других ASUS TUF и Vivobook, а также в ноутбуках Lenovo и HP. Если вам помогло, откройте issue и укажите свою модель, чтобы добавить её в список.

## Что *не* помогло на этом ноутбуке

Перечисляю, чтобы вы не тратили на это время:
- `mem_sleep_default=deep`
- отключение `nvidia-powerd.service` (mask)
- `NVreg_PreserveVideoMemoryAllocations=1`. Это не нужно: новые драйверы сами сохраняют видеопамять через kernel suspend notifiers, поэтому сообщение `nvidia-suspend.service: Skipped due to 'exec-condition'` — норма.
- загрузка с полностью заблокированным драйвером NVIDIA (`module_blacklist=nvidia,...`)
- заплатки ACPI/DSDT (`_PRW` для `LID0`), которые советуют для похожих моделей ASUS

## Лицензия

MIT
