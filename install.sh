#!/usr/bin/env bash
# Install the RTL8852BE (rtw89) suspend/resume fix.
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
    echo "Run as root: sudo ./install.sh" >&2
    exit 1
fi

cd "$(dirname "$0")"

if ! lspci -n 2>/dev/null | grep -qi '10ec:b852'; then
    echo "Warning: Realtek RTL8852BE (10ec:b852) not found on this machine."
    read -r -p "Install anyway? [y/N] " ans
    [[ ${ans,,} == y* ]] || exit 1
fi

install -Dm644 files/rtw89.conf            /etc/modprobe.d/rtw89.conf
install -Dm644 files/90-rtw89-d3cold.rules /etc/udev/rules.d/90-rtw89-d3cold.rules
echo "Installed /etc/modprobe.d/rtw89.conf"
echo "Installed /etc/udev/rules.d/90-rtw89-d3cold.rules"

udevadm control --reload-rules || true

echo "Regenerating initramfs..."
if command -v dracut >/dev/null; then
    dracut -f --regenerate-all          # Fedora, RHEL, openSUSE
elif command -v update-initramfs >/dev/null; then
    update-initramfs -u -k all          # Debian, Ubuntu, Mint
elif command -v mkinitcpio >/dev/null; then
    mkinitcpio -P                       # Arch, Manjaro, CachyOS
else
    echo "No known initramfs tool found; skipping (usually fine)."
fi

echo
echo "Done. Reboot, then check with: ./check.sh"
