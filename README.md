# ASUS TUF laptop "won't wake from sleep" on Linux — RTL8852BE Wi-Fi fix

[Русская версия](README.ru.md)

## Symptoms

- You suspend the laptop (lid close or `systemctl suspend`), press the power button and **the screen stays black**. It looks completely frozen, so you hold the power button.
- After reboot, the previous boot's log **ends at `PM: suspend entry (s2idle)`** with no `PM: suspend exit`:
  ```
  journalctl -b -1 -k | tail
  ```
- It happens in both `s2idle` and `deep`, with or without the NVIDIA driver, so it looks like an NVIDIA or BIOS problem. **It isn't.**

## Root cause

The **Realtek RTL8852BE** Wi-Fi card (PCI ID `10ec:b852`, driver `rtw89_8852be`) goes into a deep PCIe power-saving state during sleep and **does not answer on resume**. The kernel waits for it for more than a minute before giving up. The laptop is actually waking up, but the screen stays black the whole time:

```
pcieport 0000:00:1c.7: broken device, retraining non-functional downstream link at 2.5GT/s
rtw89_8852be 0000:06:00.0: not ready 1023ms after resume; waiting
...
rtw89_8852be 0000:06:00.0: not ready 65535ms after resume; giving up
Hardware became unavailable upon resume. This could be a software issue prior to suspend or a hardware issue.
```

Most people power the laptop off before those ~65 seconds pass. The resume messages never reach the disk, so the log looks like the system never woke up at all.

**How it was found:** `sudo rtcwake -m mem -s 10` (wake by RTC timer, no human pressing anything). The laptop woke up about 80 seconds later instead of 10, and the log showed what it was waiting for.

## Fix

Disable PCIe power saving for this card only:

- `/etc/modprobe.d/rtw89.conf`: driver options that disable ASPM L1, L1 substates and CLKREQ, plus firmware power-save mode;
- `/etc/udev/rules.d/90-rtw89-d3cold.rules`: forbid the D3cold state for `10ec:b852`.

The result: resume takes about 5 seconds instead of 65+, and Wi-Fi keeps working after sleep. The cost is slightly higher Wi-Fi power draw, which is barely noticeable.

### Install

```bash
git clone https://github.com/adil2077kz-a11y/Asus_tuf_f16_suspend_issue.git
cd Asus_tuf_f16_suspend_issue
./check.sh            # read-only: do you have this card / this bug?
sudo ./install.sh
sudo reboot
./check.sh            # all values should be Y, d3cold_allowed should be 0
```

Then test it:
```bash
sudo rtcwake -m mem -s 10   # should wake in about 10 s
systemctl suspend           # press power button: should wake in a few seconds
```

### Manual install

```bash
sudo cp files/rtw89.conf /etc/modprobe.d/
sudo cp files/90-rtw89-d3cold.rules /etc/udev/rules.d/
sudo dracut -f              # Fedora; Debian/Ubuntu: update-initramfs -u; Arch: mkinitcpio -P
sudo reboot
```

### Uninstall

```bash
sudo ./uninstall.sh && sudo reboot
```

## Tested on

| | |
|---|---|
| Laptop | ASUS TUF Gaming F16 **FX607VJB** |
| BIOS | FX607VJB.338 |
| CPU / GPU | Intel Raptor Lake + NVIDIA RTX 3050 6GB Laptop (hybrid) |
| Wi-Fi | Realtek RTL8852BE (`10ec:b852`, Foxconn subsystem) |
| OS | Fedora 45, kernel 7.3.6, NVIDIA 620.73.04 (akmod) |
| Secure Boot | works with Secure Boot enabled |

It should help on **any** laptop with an RTL8852BE that shows the `not ready ... giving up` lines on resume. Other ASUS TUF and Vivobook models, Lenovo and HP machines use this card too. If it worked for you, please open an issue with your model so it can be added to the list.

## Things that did *not* help on this laptop

Listed so you don't waste time on them:
- `mem_sleep_default=deep`
- masking `nvidia-powerd.service`
- `NVreg_PreserveVideoMemoryAllocations=1`. Not needed: modern drivers handle this through kernel suspend notifiers, so `nvidia-suspend.service: Skipped due to 'exec-condition'` is normal.
- booting with the NVIDIA driver completely blocked (`module_blacklist=nvidia,...`)
- ACPI/DSDT patches (`_PRW` on `LID0`) suggested for similar ASUS models

## License

MIT
