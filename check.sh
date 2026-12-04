#!/usr/bin/env bash
# Read-only diagnostics: does this machine have the problem, and is the fix active?
# Does not change anything. Some journal lines may need sudo.

echo "== Hardware =="
cat /sys/class/dmi/id/product_name 2>/dev/null
echo "BIOS: $(cat /sys/class/dmi/id/bios_version 2>/dev/null)"
echo "Kernel: $(uname -r)"
dev=$(lspci -Dn 2>/dev/null | awk '/10ec:b852/ {print $1; exit}')
if [[ -n $dev ]]; then
    echo "RTL8852BE found at $dev"
else
    echo "RTL8852BE (10ec:b852) NOT found - this fix is probably not for you."
fi

echo
echo "== Sleep mode =="
cat /sys/power/mem_sleep

echo
echo "== Fix status =="
for p in /sys/module/rtw89_pci/parameters/disable_aspm_l1 \
         /sys/module/rtw89_pci/parameters/disable_aspm_l1ss \
         /sys/module/rtw89_pci/parameters/disable_clkreq \
         /sys/module/rtw89_core/parameters/disable_ps_mode; do
    [[ -r $p ]] && echo "$(basename "$p"): $(cat "$p")   (want Y)"
done
[[ -n $dev ]] && echo "d3cold_allowed: $(cat /sys/bus/pci/devices/$dev/d3cold_allowed)   (want 0)"

echo
echo "== Signs of the problem in the previous boot =="
journalctl -b -1 -k --no-pager 2>/dev/null \
    | grep -E 'PM: suspend (entry|exit)|rtw89.*not ready|giving up|Hardware became unavailable|retraining non-functional' \
    | tail -8
echo
echo "If the previous boot ends with 'PM: suspend entry' and no 'PM: suspend exit',"
echo "or you see 'rtw89 ... not ready 65535ms after resume; giving up' - you have this bug."
