#!/usr/bin/env bash
# Remove the RTL8852BE (rtw89) suspend/resume fix.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run as root: sudo ./uninstall.sh" >&2
    exit 1
fi

rm -fv /etc/modprobe.d/rtw89.conf /etc/udev/rules.d/90-rtw89-d3cold.rules
udevadm control --reload-rules || true

if command -v dracut >/dev/null; then
    dracut -f --regenerate-all
elif command -v update-initramfs >/dev/null; then
    update-initramfs -u -k all
elif command -v mkinitcpio >/dev/null; then
    mkinitcpio -P
fi

echo "Removed. Reboot to apply."
