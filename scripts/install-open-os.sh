#!/usr/bin/env bash
set -Eeuo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

fail() {
    printf 'Open OS setup error: %s\n' "$*" >&2
    exit 1
}

[[ "${EUID}" -eq 0 ]] || fail "run this script as root (for example: sudo bash $0)"
command -v pacman >/dev/null 2>&1 || fail "pacman is required; run this on the installed Arch system"

pacman_conf=/etc/pacman.conf
if ! awk '
    /^\[multilib\][[:space:]]*$/ { in_multilib=1; found_section=1; next }
    /^\[[^]]+\][[:space:]]*$/ { in_multilib=0 }
    in_multilib && /^[[:space:]]*(Include|Server)[[:space:]]*=/ { found_source=1 }
    END { exit !(found_section && found_source) }
' "$pacman_conf"; then
    if grep -Eq '^[[:space:]]*\[multilib\][[:space:]]*$' "$pacman_conf"; then
        sed -i '/^[[:space:]]*\[multilib\][[:space:]]*$/a Include = /etc/pacman.d/mirrorlist' "$pacman_conf"
    else
        cat >> "$pacman_conf" <<'EOF'

[multilib]
Include = /etc/pacman.d/mirrorlist
EOF
    fi
fi

mapfile -t packages < <(
    sed -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' -e '/^archinstall$/d' \
        "$repo_root/packages.x86_64"
)
pacman -Syu --needed --noconfirm "${packages[@]}"

install -D -m 0644 -- "$repo_root/assets/open-os-logo.svg" \
    /usr/share/pixmaps/open-os-logo.svg
install -D -m 0644 -- "$repo_root/assets/open-os-logo.svg" \
    /usr/share/backgrounds/open-os/open-os-logo.svg
for font_file in "$repo_root/assets/anurati-regular.ttf" "$repo_root/assets/anurati-regular.otf"; do
    if [[ -f "$font_file" ]]; then
        install -D -m 0644 -- "$font_file" \
            "/usr/share/fonts/open-os/$(basename -- "$font_file")"
    fi
done
if [[ -d /usr/share/fonts/open-os ]]; then
    fc-cache -f /usr/share/fonts/open-os
fi
install -D -m 0644 -- "$repo_root/assets/open-os-wallpaper.svg" \
    /usr/share/backgrounds/open-os/open-os-wallpaper.svg
install -D -m 0644 -- "$repo_root/profile/xfce4-desktop.xml" \
    /etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml
install -D -m 0644 -- "$repo_root/profile/open-os-clock.conf" \
    /etc/conky/open-os-clock.conf
install -D -m 0644 -- "$repo_root/profile/open-os-clock.desktop" \
    /etc/xdg/autostart/open-os-clock.desktop

mkdir -p /etc/lightdm/lightdm.conf.d
cat > /etc/lightdm/lightdm.conf.d/10-open-os.conf <<'EOF'
[Seat:*]
greeter-session=lightdm-gtk-greeter
EOF

greeter_conf=/etc/lightdm/lightdm-gtk-greeter.conf
greeter_conf_tmp="$(mktemp)"
trap 'rm -f -- "$greeter_conf_tmp"' EXIT
if [[ -f "$greeter_conf" ]]; then
    awk -v logo="/usr/share/pixmaps/open-os-logo.svg" '
        /^\[greeter\][[:space:]]*$/ {
            if (in_greeter && !logo_written) print "logo=" logo
            in_greeter = 1
            greeter_found = 1
            print
            next
        }
        /^\[[^]]+\][[:space:]]*$/ {
            if (in_greeter && !logo_written) print "logo=" logo
            in_greeter = 0
        }
        in_greeter && /^[[:space:]]*logo[[:space:]]*=/ {
            print "logo=" logo
            logo_written = 1
            next
        }
        { print }
        END {
            if (in_greeter && !logo_written) print "logo=" logo
            if (!greeter_found) print "\n[greeter]\nlogo=" logo
        }
    ' "$greeter_conf" > "$greeter_conf_tmp"
else
    printf '[greeter]\nlogo=/usr/share/pixmaps/open-os-logo.svg\n' > "$greeter_conf_tmp"
fi
install -m 0644 -- "$greeter_conf_tmp" "$greeter_conf"

systemctl enable NetworkManager.service lightdm.service bluetooth.service

flatpak remote-add --system --if-not-exists flathub \
    https://flathub.org/repo/flathub.flatpakrepo
flatpak install --system --assumeyes flathub \
    com.spotify.Client \
    com.discordapp.Discord \
    org.mozilla.firefox \
    com.heroicgameslauncher.hgl \
    org.vinegarhq.Sober \
    org.vinegarhq.Vinegar
