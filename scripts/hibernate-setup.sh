#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Hibernation on Fedora, step by step: https://byloth.github.io/mac-linux/problems/hibernation-wifi-resume
# Each sub-command does ONE thing and says what it changed. Only "boot" and "boot-undo" touch the boot (the
# initramfs of the running kernel and /etc/fstab); nothing touches GRUB or the kernel parameters.
# On a MacBookPro11,5 a hibernated system only resumes with kernel patch 0032 (the Wi-Fi driver): see the page.
# For "suspend, then hibernate later" see services/standby.
#   sudo ./hibernate-setup.sh swapfile    create /swapfile (16 GiB, on the ext4 root) and turn it on for THIS boot
#                                         only, at a lower priority than the zram swap (so it stays unused in
#                                         normal operation); nothing in /etc/fstab
#   sudo ./hibernate-setup.sh remove      turn it off and delete it
#   sudo ./hibernate-setup.sh boot        BOOT CHANGE: initramfs of the RUNNING kernel
#                                         rebuilt with the resume support (the old one is kept as *.pre-hibernate),
#                                         dracut told to include it for future kernels, /swapfile in /etc/fstab
#                                         (nofail). The other installed kernels and GRUB are not touched.
#   sudo ./hibernate-setup.sh mode M      M = shutdown (plain power-off after the image is written), platform (the
#                                         firmware's S4), default (systemd's choice): /etc/systemd/sleep.conf.d
#   sudo ./hibernate-setup.sh boot-undo   put the saved initramfs back, remove the dracut file and the fstab line
#   sudo ./hibernate-setup.sh boot-diff   what differs between the saved initramfs and the new one (read-only)
#        ./hibernate-setup.sh status      swap devices, where the image would go, what logind answers
F=/swapfile; SIZE=16G
offset() { filefrag -v "$F" 2>/dev/null | awk '$1=="0:" {gsub(/\./,"",$4); print $4; exit}'; }
restore() { cp -a "$B" "$I.tmp" && mv "$I.tmp" "$I"; }    # the saved initramfs back, never half-written
status() {
  swapon --show=NAME,TYPE,SIZE,USED,PRIO
  [ -e $F ] && echo "swap file: $(ls -lh $F | awk '{print $5}')  device $(findmnt -no SOURCE,UUID / | tr '\n' ' ') first block (resume_offset): $( [ "$(id -u)" = 0 ] && offset || echo '(root only)')"
  echo "kernel: resume=$(cat /sys/power/resume) resume_offset=$(cat /sys/power/resume_offset 2>/dev/null) disk=$(cat /sys/power/disk) image_size=$(( $(cat /sys/power/image_size) >> 20 )) MiB"
  echo "logind CanHibernate: $(busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate 2>&1)"
  free -m | sed -n 1,2p
}
case "${1:-}" in
status) status ;;
swapfile)
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  [ -e $F ] && { echo "$F exists already"; swapon --show | grep -q "^$F " || swapon -p 0 $F; status; exit 0; }
  [ "$(df --output=avail -BG / | tail -1 | tr -dc 0-9)" -gt 60 ] || { echo "less than 60 GiB free on /: not creating"; exit 1; }
  set -e
  mkswap --file --size $SIZE --label hibernate $F     # creates the file (mode 0600, fully allocated) and formats it
  swapon -p 0 $F
  status ;;
remove)
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  swapoff $F 2>/dev/null; rm -fv $F; status ;;
boot)
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  K=$(uname -r); I=/boot/initramfs-$K.img; B=$I.pre-hibernate; D=/etc/dracut.conf.d/90-mac-hibernate.conf
  OTHER=$(ls /boot/vmlinuz-*.x86_64 | grep -v -- "-$K\$" | grep -v "$K" | sed 's|/boot/vmlinuz-||' | tr '\n' ' ')
  echo "running kernel: $K     default entry: $(grubby --default-kernel)"
  echo "other installed kernels (untouched, usable from the GRUB menu if this one stops booting): ${OTHER:-NONE}"
  [ -n "$OTHER" ] || { echo "no other kernel to fall back on: not changing anything"; exit 1; }
  swapon --show | grep -q "^$F " || { echo "$F is not on: run '$0 swapfile' first"; exit 1; }
  set -e
  # under a temporary name first: a copy cut short (/boot full, interrupted) must never pass for the backup
  if [ ! -e "$B" ]; then cp -a "$I" "$B.tmp" || { rm -f "$B.tmp"; echo "cannot save the initramfs: not changing anything"; exit 1; }; mv "$B.tmp" "$B"; fi
  echo "saved: $B"
  printf '# hibernation: systemd-hibernate-resume in the initramfs (mac-linux, scripts/hibernate-setup.sh)\nadd_dracutmodules+=" resume "\n' > $D
  # dracut replaces the image only once the new one is complete; without this the dracut file would stay behind, and
  # services/standby takes it as the sign that the initramfs can resume
  dracut --force "$I" "$K" || { echo "dracut failed: the initramfs was not changed"; rm -fv "$D"; exit 1; }
  N=$(lsinitrd "$I" | grep -c "systemd-hibernate-resume" || true)
  echo "new initramfs: $(ls -l "$I" | awk '{print $5}') bytes (was $(ls -l "$B" | awk '{print $5}')), hibernate-resume files in it: $N"
  [ "$N" -gt 0 ] || { echo "the resume support is NOT in the new initramfs: restoring the old one"; restore; rm -f $D; exit 1; }
  # the swap file at every boot, below the zram swap; nofail: a problem with it can never stop the boot
  { if command -v semanage >/dev/null; then semanage fcontext -a -t swapfile_t "$F" 2>/dev/null || semanage fcontext -m -t swapfile_t "$F"; restorecon -v "$F"
    else chcon -t swapfile_t "$F"; fi; } || echo "NOTE: the SELinux label swapfile_t could not be set on $F (harmless where SELinux is not in use)"
  grep -q "^$F " /etc/fstab || { cp -a /etc/fstab /etc/fstab.pre-hibernate; [ -z "$(tail -c1 /etc/fstab)" ] || echo >> /etc/fstab; echo "$F none swap defaults,pri=0,nofail 0 0" >> /etc/fstab; }
  systemctl daemon-reload
  echo "fstab: $(grep "^$F " /etc/fstab)    label: $(ls -Z $F | cut -d' ' -f1)"
  echo "done. Nothing changes until the next boot; undo with: sudo $0 boot-undo" ;;
mode)   # how the machine is powered off once the image is written: shutdown | platform | default
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  C=/etc/systemd/sleep.conf.d/10-mac-hibernate.conf
  case "${2:-}" in
  shutdown|platform) mkdir -p /etc/systemd/sleep.conf.d
     printf '# hibernation (mac-linux, scripts/hibernate-setup.sh)\n[Sleep]\nHibernateMode=%s\n' "$2" > $C ;;
  default) rm -fv $C ;;
  *) echo "usage: $0 mode shutdown|platform|default"; exit 1 ;;
  esac
  echo "HibernateMode: $(systemd-analyze cat-config systemd/sleep.conf | grep '^HibernateMode' | tail -1 || true) (none = systemd's default: platform, then shutdown)" ;;
boot-diff)   # what differs between the saved initramfs and the new one (file lists; read-only)
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  K=$(uname -r); I=/boot/initramfs-$K.img; B=$I.pre-hibernate
  l() { lsinitrd "$1" | awk '$1 ~ /^[-dl]/ {print $NF}' | sort -u; }
  T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; l "$B" > "$T/old"; l "$I" > "$T/new"
  echo "files: old $(wc -l < "$T/old"), new $(wc -l < "$T/new")"
  echo "--- only in the OLD one: $(comm -23 "$T/old" "$T/new" | wc -l)"; comm -23 "$T/old" "$T/new" | head -40
  echo "--- only in the NEW one: $(comm -13 "$T/old" "$T/new" | wc -l)"; comm -13 "$T/old" "$T/new" | head -40
  echo "--- kernel modules: old $(grep -c '\.ko' "$T/old"), new $(grep -c '\.ko' "$T/new")" ;;
boot-undo)
  [ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
  K=$(uname -r); I=/boot/initramfs-$K.img; B=$I.pre-hibernate
  if [ -e "$B" ]; then restore && echo "restored: $I (the copy $B can be deleted)"
  else echo "no saved initramfs for the running kernel $K: its initramfs is left as it is"; fi
  for b in /boot/initramfs-*.pre-hibernate; do [ ! -e "$b" ] || [ "$b" = "$B" ] || echo "also there, of another kernel (delete it if that kernel is gone): $b"; done
  rm -fv /etc/dracut.conf.d/90-mac-hibernate.conf; sed -i "\|^$F |d" /etc/fstab; systemctl daemon-reload; status ;;
*) sed -n 2,20p "$0"; exit 1 ;;
esac
