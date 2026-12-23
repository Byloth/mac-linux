#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Self-test of the fixes on the RUNNING system: checks for most patches of the kernel series (the numbers next to
# each check), for the patched packages and for the services. To run after booting a new kernel, before trusting it.
#   sudo ./mac-selftest.sh                all passive checks (about 40 s: includes 20 s of idle measurement)
#   sudo ./mac-selftest.sh --suspend      also one suspend/resume cycle of 25 s (the screen goes off)
#   sudo ./mac-selftest.sh --audio        also plays three quiet tones through the speaker chain and measures the
#                                         routes (only where the test tones are installed next to this script)
#   ./mac-selftest.sh --only snd,hib      only the checks of some groups (see --list); combines with the others
#   ./mac-selftest.sh --list              the groups and what they cover
#   ./mac-selftest.sh                     without sudo: the checks that need root are reported as SKIP
# Nothing is changed. Result: PASS/FAIL/SKIP per check, a log in ~/.local/state/mac-selftest/, exit status 1 on
# any FAIL, 2 if nothing was checked. Leave the machine idle while it runs, nothing plugged into Thunderbolt or
# the display sockets.
# The checks are written for the MacBookPro11,5; on another model expect failures that only mean "not this model".
export LC_ALL=C
GROUPS_HELP="log kernel   the kernel log and which kernel runs
gfx          panel, graphics switch, discrete GPU, backlight, framebuffer compression
tb           Thunderbolt controller power
smc bat      SMC, battery
hib          hibernation
wifi bt      Wi-Fi, Bluetooth
snd          sound: codec, speakers, microphone
cam          camera driver
pkg tuned    patched packages, package C-states, power profiles
ext          our GNOME Shell extensions
efivars ftrace  smaller kernel fixes
sleep        the suspend cycle (with --suspend)"
SUSPEND=0; AUDIO=0; ONLY=
while [ $# -gt 0 ]; do case "$1" in
  --suspend) SUSPEND=1 ;; --audio) AUDIO=1 ;; --only) ONLY=",$2,"; shift ;;
  --list) echo "$GROUPS_HELP"; exit 0 ;;
  *) sed -n 2,15p "$0"; exit 1 ;;
esac; shift; done
for g in ${ONLY//,/ }; do printf '%s\n' "$GROUPS_HELP" | sed 's/  .*//' | grep -qw -- "$g" || { echo "no such group: $g (see --list)"; exit 2; }; done
H=$(dirname "$(readlink -f "$0")"); K=$(uname -r)
U=${SUDO_USER:-$(id -un)}; UID_U=$(id -u "$U"); ROOT=$([ "$(id -u)" = 0 ] && echo 1 || echo 0)
want() { [ -z "$ONLY" ] || case "$ONLY" in *",${1%%-*},"*) return 0 ;; *) return 1 ;; esac; }
P=/sys/bus/pci/devices; DBG=/sys/kernel/debug; fails=0; skips=0; n=0
asuser() { if [ $ROOT = 1 ]; then sudo -u "$U" XDG_RUNTIME_DIR=/run/user/$UID_U DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$UID_U/bus "$@"; else "$@"; fi; }
# the log is written as the user, never by root inside a directory the user controls
LD=$(getent passwd "$U" | cut -d: -f6)/.local/state/mac-selftest; asuser mkdir -p "$LD"; O=$LD/selftest-$K-$(date +%Y%m%d-%H%M%S).txt
exec 3> >(asuser tee "$O" >/dev/null); LOGPID=$!
log() { printf '%s\n' "$1"; printf '%s\n' "$1" >&3; }
res() { # status id "what" "detail"
  want "$2" || return 0
  case "$1" in FAIL) fails=$((fails+1)); n=$((n+1)) ;; SKIP) skips=$((skips+1)) ;; *) n=$((n+1)) ;; esac
  log "$(printf '%-4s %-22s %-58s %s' "$1" "$2" "$3" "$4")"; }
check() { # id "what" command...   (PASS if the command succeeds; its last output line is the detail)
  # the command's own exit status decides: taken before the output is cut to its last line (a status read
  # after "$(cmd | tail -1)" is tail's, i.e. always 0: with that, no check could ever fail)
  local id=$1 what=$2 out rc; want "$id" || return 0; shift 2; out=$("$@" 2>&1); rc=$?; out=$(printf '%s\n' "$out" | tail -1)
  if [ $rc = 0 ]; then res PASS "$id" "$what" "$out"; else res FAIL "$id" "$what" "$out"; fi; }
rootcheck() { if [ $ROOT = 1 ]; then check "$@"; else res SKIP "$1" "$2" "needs root"; fi; }
klog() { journalctl -k -b --no-pager -o cat 2>/dev/null; }
noklog() { # PATTERN...: succeeds only if the kernel log can be read and no line matches (grep options allowed)
  local l; l=$(klog); [ -n "$l" ] || { echo "the kernel log cannot be read"; return 1; }
  if printf '%s\n' "$l" | grep -m1 -E "$@"; then return 1; fi
  printf '%s\n' "$l" | head -1 | grep -q '^Linux version' || echo "(the start of the log has been rotated away)"; }
log "### $(date '+%F %T') kernel $K  mutter $(rpm -q --qf '%{VERSION}-%{RELEASE}' mutter)  gnome-shell $(rpm -q --qf '%{VERSION}-%{RELEASE}' gnome-shell)  power: $(cat /sys/class/power_supply/BAT0/status)"

# --- kernel log ---------------------------------------------------------------------------------------------------
check log-clean "no WARNING / BUG / Oops in the kernel log" noklog "WARNING: |BUG: |Oops|Call Trace|cut here"
check kernel-ours "running one of our kernels (.macN, formerly .mbpN)" bash -c "echo $K | grep -qE '\.(mac|mbp)[0-9]' && echo $K"
check kernel-iommu "SSD not behind VT-d address translation (it corrupts data here)" bash -c "g=$P/0000:02:00.0/iommu_group; [ -e \$g ] || { echo 'IOMMU translation off'; exit 0; }; t=\$(cat \$g/type); echo \"iommu group type \$t\"; [ \"\$t\" = identity ]"

# --- graphics: 0001 0002 0003 0004 0006 0012 0015 0016 0024 0025 0026 0028 ------------------------------------------
EDP=$(ls -d /sys/class/drm/card*-eDP-1 2>/dev/null | head -1)
check gfx-panel-igpu "internal panel driven by the Intel GPU (gmux, 0006/0012)" bash -c "[ \"\$(cat $EDP/status)\" = connected ] && readlink -f $EDP/device/device | grep -q 0000:00:02.0 && echo \$(basename $EDP) on i915"
check gfx-dgpu-off "discrete GPU runtime suspended (0003/0015)" bash -c "s=\$(cat $P/0000:01:00.0/power/runtime_status); echo \$s; [ \$s = suspended ]"
check gfx-backlight "gmux backlight with the perceptual scale (0006)" bash -c 'b=/sys/class/backlight/gmux_backlight; echo "$(cat $b/brightness)/$(cat $b/max_brightness), perceptual=$(cat /sys/module/apple_gmux/parameters/perceptual)"; [ -e $b/brightness ] && [ -e /sys/module/apple_gmux/parameters/perceptual ]'
rootcheck gfx-fbc "framebuffer compression active (0028 + mutter 8 bpc)" bash -c "s=\$(head -1 $DBG/dri/0000:00:02.0/i915_fbc_status); echo \"\$s\"; [ \"\$s\" = 'FBC enabled' ]"
rootcheck gfx-fb-8bpc "desktop framebuffer is 8 bpc (mutter patch)" bash -c "f=\$(grep -m1 -A1 'type=PRI' $DBG/dri/0000:00:02.0/i915_display_info | tail -1 | grep -o '\\(XR\\|XB\\|AR\\|AB\\)[0-9][0-9]'); echo \$f; echo \$f | grep -q '24\$'"
rootcheck gfx-edp-lanes "eDP link on four lanes (0016)" bash -c "l=\$(grep -m1 -oE 'lane_count=[1-9]' $DBG/dri/0000:00:02.0/i915_display_info | grep -o '[0-9]\$'); echo \"lane_count \${l:-not found}\"; [ \"\$l\" = 4 ]"
rootcheck gfx-switcheroo "vga_switcheroo: IGD in use, DIS off or dynamic-off (0003)" bash -c "s=\$(tr '\n' ' ' < $DBG/vgaswitcheroo/switch); echo \"\$s\"; echo \"\$s\" | grep -q 'IGD:+' && echo \"\$s\" | grep -Eq 'DIS: *:(DynOff|Off)'"

# --- power: 0028 0029 0030 -----------------------------------------------------------------------------------------
check tb-quirk "Thunderbolt power quirk attached (0029)" bash -c 'journalctl -k -b --no-pager -o cat | grep -m1 "Apple firmware can power the Thunderbolt controller down"'
check tb-off "Thunderbolt controller powered down when idle (0029/0030)" bash -c "for i in \$(seq 1 35); do s=\$(cat $P/0000:06:00.0/power_state 2>/dev/null); [ \"\$s\" = D3cold ] && break; sleep 1; done; echo \"06:00.0 \$s, NHI \$(cat $P/0000:08:00.0/power/runtime_status)\"; [ \"\$s\" = D3cold ]"
rootcheck pkg-c6 "package reaches C6 with the panel on (>= 50 % of 20 s idle)" bash -c "sleep 3; r=\$(turbostat --quiet --interval 20 --num_iterations 1 --Summary --show Busy%,Pkg%pc2,Pkg%pc3,Pkg%pc6,PkgWatt 2>&1 | tail -1); echo \"busy/pc2/pc3/pc6/W: \$r\"; echo \"\$r\" | awk '{exit !(NF == 5 && \$4+0 >= 50)}'"

# the Wi-Fi interface: the one brcmfmac drives, whatever its name
WIF=$(for d in /sys/class/net/*; do [ "$(basename "$(readlink -f "$d/device/driver")")" = brcmfmac ] && basename "$d" && break; done)

# --- sleep: 0005 0009 0010 0027 -------------------------------------------------------------------------------------
check hib-swap "swap file for the hibernation image on, logind can hibernate" bash -c 'swapon --show=NAME --noheadings | grep -qx /swapfile && busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate | grep -q yes && echo "/swapfile, CanHibernate yes"'
check hib-wifi "Wi-Fi driver survives a resume from hibernation (0032)" bash -c 'grep -q " brcmf_pcie_pm_freeze" /proc/kallsyms && echo "brcmf_pcie_pm_freeze present"'
check hib-policy "suspend goes through the standby policy (mac-sleep), dracut set up to resume" bash -c 'systemctl cat systemd-suspend.service 2>/dev/null | grep -q "^ExecStart=/usr/local/libexec/mac-sleep" && [ -x /usr/local/libexec/mac-sleep ] && [ -e /etc/dracut.conf.d/90-mac-hibernate.conf ] && echo installed'
rootcheck hib-initramfs "the running kernel's initramfs can resume" bash -c "lsinitrd /boot/initramfs-$K.img 2>/dev/null | grep -m1 -o 'systemd-hibernate-resume\$'"
check smc-lwe "applesmc clears the latched wake events (0027)" bash -c '[ -e /sys/devices/platform/applesmc.768 ] && grep -q " applesmc_ec_clear_wake_events" /proc/kallsyms && echo "applesmc.768, applesmc_ec_clear_wake_events present"'
check efivars "efivarfs mounted and readable (0010)" bash -c 'n=$(ls /sys/firmware/efi/efivars | wc -l); echo "$n variables"; [ $n -gt 20 ]'
check efivars-kept "no EFI variable dropped and made again at a resume (0010)" noklog "efivarfs: removing variable gpu-power-prefs"
if [ $SUSPEND = 1 ] && [ $ROOT = 1 ] && want sleep-cycle; then
  before=$(date +%s); rtcwake -m mem -s 25 >/dev/null 2>&1; slept=$(( $(date +%s) - before ))
  res "$([ $slept -ge 20 ] && [ $slept -le 60 ] && echo PASS || echo FAIL)" sleep-cycle "suspend to RAM and resume by the RTC (0005/0009)" "back after $slept s"
  sleep 12
  check sleep-wifi "Wi-Fi back after resume (0007/0020/0021)" bash -c "for i in \$(seq 1 20); do s=\$(nmcli -t -f DEVICE,STATE device | grep '^$WIF:'); echo \"\$s\" | grep -q ':connected' && break; sleep 1; done; echo \"\$s\"; echo \"\$s\" | grep -q ':connected'"
  check sleep-bt "Bluetooth controller back after resume (0008/0011/0022)" bash -c '[ -e /sys/class/bluetooth/hci0 ] && echo hci0'
  check sleep-dgpu "discrete GPU suspended again after resume" bash -c "sleep 8; s=\$(cat $P/0000:01:00.0/power/runtime_status); echo \$s; [ \$s = suspended ]"
  check sleep-log "no WARNING / BUG after resume" noklog "WARNING: |BUG: |Oops|Call Trace|cut here"
else
  res SKIP sleep-cycle "suspend to RAM and resume (0005/0009/0027)" "run with sudo and --suspend"
fi

# --- battery: 0017 0018 0019 ---------------------------------------------------------------------------------------
check bat-limit "charge limit available (0017-0019)" bash -c 'f=/sys/class/power_supply/BAT0/charge_control_end_threshold; v=$(cat $f); echo "$v %"; [ "$v" -ge 50 ] && [ "$v" -le 100 ]'

# --- wireless: 0007 0008 0011 0020 0021 0022 ------------------------------------------------------------------------
check wifi-up "Wi-Fi interface up and connected (0007/0020/0021)" bash -c "s=\$(nmcli -t -f DEVICE,STATE device | grep '^$WIF:'); echo \"\$s\"; echo \"\$s\" | grep -q ':connected'"
check wifi-log "no brcmfmac firmware crash or timeout in the log" noklog -i "brcmf.*(firmware has halted|timed out|timeout (on response|occurred)|failed with error)"
check bt-up "Bluetooth controller present with its firmware (0008/0011/0022)" bash -c '[ -e /sys/class/bluetooth/hci0 ] && journalctl -k -b --no-pager -o cat | grep -m1 -o "hci0: BCM.*build [0-9]*"'

# --- audio: 0013 0014 + user services -------------------------------------------------------------------------------
check snd-split "woofers have their own PCM (0013/0014: pcm2p, split_speakers)" bash -c '[ -e /proc/asound/card1/pcm2p ] && echo "split_speakers=$(cat /sys/module/snd_hda_codec_cs420x/parameters/split_speakers)" && [ "$(cat /sys/module/snd_hda_codec_cs420x/parameters/split_speakers)" = Y ]'
check snd-controls "codec controls of the MacBookPro11 fixup present (0014)" bash -c 'amixer -c PCH scontrols | grep -q "Bass Speaker" && j=$(amixer -c PCH cget iface=CARD,name="Headphone Jack") && echo "Bass Speaker, Headphone Jack ${j##*: }"'
check snd-speakers "speaker chain running, default output (mac-speakers)" asuser bash -c 'systemctl --user is-active -q mac-speakers.service && d=$(pactl get-default-sink) && echo "$d" && pactl list short sinks | grep -q "^[0-9]*\smac_speakers\s" && case "$d" in auto_null|alsa_output.pci-0000_00_1b.0*) false ;; esac'
check snd-mic "microphone chain running (mac-mic)" asuser bash -c 'systemctl --user is-active -q mac-mic.service && pactl list short sources | grep -q "\smac_mic\s" && d=$(pactl get-default-source) && echo "default input $d" && case "$d" in auto_null*|alsa_input.pci-0000_00_1b.0*) false ;; esac'
if [ $AUDIO = 1 ] && want snd-routes && [ ! -e "$H/files/audio-tests/route-measure.sh" ]; then
  res SKIP snd-routes "speaker routes measured with test tones" "the test tones are not installed next to this script"
elif [ $AUDIO = 1 ] && want snd-routes; then
  check snd-routes "speaker route: tweeter band on PCM 0, woofer band on PCM 2" asuser bash -c "v=\$(pactl get-sink-volume mac_speakers | grep -o '[0-9]*%' | head -1); pactl set-sink-volume mac_speakers 15%; r=\$('$H/files/audio-tests/route-measure.sh' test); pactl set-sink-volume mac_speakers \$v; echo \"\$r\" | cut -c1-110; echo \"\$r\" | python3 -c 'import sys,re; v=[int(x) for x in re.findall(r\"Hz (-?[0-9]+)\", sys.stdin.read())]; sys.exit(0 if len(v)==6 and v[0]<-80 and v[2]>-45 and v[3]>-35 and v[5]<-50 else 1)'"
else
  res SKIP snd-routes "speaker routes measured with test tones" "run with --audio"
fi

# --- camera, ftrace, user packages -----------------------------------------------------------------------------------
check cam-driver "camera driver built for this kernel and loaded" bash -c 'v=$(cat /sys/module/facetimehd/version) || exit 1; for d in /sys/class/video4linux/video*; do [ "$(basename "$(readlink -f "$d/device/driver")")" = facetimehd ] && [ -e "/dev/$(basename "$d")" ] && echo "facetimehd $v, $(basename "$d")" && exit 0; done; echo "facetimehd $v loaded, no video device"; exit 1'
rootcheck ftrace "function tracer available (0023)" bash -c 'cat /sys/kernel/tracing/available_tracers && grep -qw function /sys/kernel/tracing/available_tracers'
check pkg-ours "our builds of mutter, gnome-shell, tuned, gnome-control-center installed" bash -c 'r=$(rpm -q --qf "%{NAME}-%{RELEASE} " mutter gnome-shell tuned gnome-control-center); echo "$r"; [ $(echo "$r" | grep -oE "\.(mac|mbp)[0-9]+" | wc -l) = 4 ]'
if [ "$(loginctl show-session "$(loginctl show-user "$U" -p Display --value 2>/dev/null)" -p LockedHint --value 2>/dev/null)" = yes ]; then
  res SKIP ext-active "our GNOME Shell extensions loaded (not out of date, no error)" "the screen is locked: the Shell unloads some of them there"
else
  check ext-active "our GNOME Shell extensions loaded (not out of date, no error)" asuser bash -c 'n=0; for e in $(gnome-extensions list | grep "@mac-linux$"); do n=$((n+1)); s=$(LC_ALL=C gnome-extensions info "$e" | sed -n "s/^ *State: //p"); [ "$s" = ACTIVE ] || bad="$bad ${e%@*}: ${s:-unknown}"; done; echo "$n installed${bad:+, not active:$bad}"; [ $n -gt 0 ] && [ -z "$bad" ]'
fi
check tuned-ppd "no false 'performance degraded' from tuned-ppd" bash -c 'd=$(busctl --system get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles PerformanceDegraded 2>/dev/null); echo "${d:-not available}"; [ "$d" = "s \"\"" ]'

log "--- $n checks, $fails failed, $skips skipped"
exec 3>&-; wait "$LOGPID"; echo "saved $O"; [ $n -gt 0 ] || exit 2; [ $fails = 0 ]
