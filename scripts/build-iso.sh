#!/usr/bin/env bash
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
releng_profile="${ARCHISO_PROFILE:-/usr/share/archiso/configs/releng}"
output_dir="${OUTPUT_DIR:-$repo_root/out}"
work_dir="${WORK_DIR:-$repo_root/work}"

fail() {
    printf 'Open OS build error: %s\n' "$*" >&2
    exit 1
}

[[ "${EUID}" -eq 0 ]] || fail "run this script as root (for example: sudo bash $0)"
command -v mkarchiso >/dev/null 2>&1 || fail "mkarchiso is missing; install archiso on Arch Linux"
[[ -d "$releng_profile" ]] || fail "Archiso releng profile not found at: $releng_profile"
[[ -f "$releng_profile/profiledef.sh" && -f "$releng_profile/packages.x86_64" && -f "$releng_profile/pacman.conf" ]] ||
    fail "releng profile is missing required files: $releng_profile"

mkdir -p -- "$output_dir" "$work_dir"
profile_dir="$(mktemp -d "${TMPDIR:-/tmp}/open-os-profile.XXXXXX")"
trap 'rm -rf -- "$profile_dir"' EXIT

cp -a -- "$releng_profile/." "$profile_dir/"
# Archiso's releng boot modes and required file permissions evolve with Arch.
# Preserve the installed upstream profile; override only Open OS's identity.
printf '\n' >> "$profile_dir/profiledef.sh"
grep -E '^iso_(name|label|publisher|application|version)=' \
    "$repo_root/profile/profiledef.sh" >> "$profile_dir/profiledef.sh"
install -D -m 0644 -- "$repo_root/assets/open-os-logo.svg" \
    "$profile_dir/airootfs/usr/share/pixmaps/open-os-logo.svg"
install -D -m 0644 -- "$repo_root/assets/open-os-logo.svg" \
    "$profile_dir/airootfs/usr/share/backgrounds/open-os/open-os-logo.svg"
for font_file in "$repo_root/assets/anurati-regular.ttf" "$repo_root/assets/anurati-regular.otf"; do
    if [[ -f "$font_file" ]]; then
        install -D -m 0644 -- "$font_file" \
            "$profile_dir/airootfs/usr/share/fonts/open-os/$(basename -- "$font_file")"
    fi
done
install -D -m 0644 -- "$repo_root/assets/open-os-wallpaper.svg" \
    "$profile_dir/airootfs/usr/share/backgrounds/open-os/open-os-wallpaper.svg"
install -D -m 0644 -- "$repo_root/profile/xfce4-desktop.xml" \
    "$profile_dir/airootfs/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"
install -D -m 0644 -- "$repo_root/profile/open-os-clock.conf" \
    "$profile_dir/airootfs/etc/conky/open-os-clock.conf"
install -D -m 0644 -- "$repo_root/profile/open-os-clock.desktop" \
    "$profile_dir/airootfs/etc/xdg/autostart/open-os-clock.desktop"

while IFS= read -r package || [[ -n "$package" ]]; do
    [[ -z "$package" || "$package" == \#* ]] && continue
    grep -Fqx -- "$package" "$profile_dir/packages.x86_64" ||
        printf '%s\n' "$package" >> "$profile_dir/packages.x86_64"
done < "$repo_root/packages.x86_64"

if ! grep -Eq '^[[:space:]]*\[multilib\][[:space:]]*$' "$profile_dir/pacman.conf"; then
    cat >> "$profile_dir/pacman.conf" <<'EOF'

[multilib]
Include = /etc/pacman.d/mirrorlist
EOF
fi

mkarchiso -v -w "$work_dir" -o "$output_dir" "$profile_dir"
