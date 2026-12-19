# Open OS

**Project site:** <https://ieatfarts965-design.github.io/open-os/>

Open OS is a lean, gaming-oriented Arch Linux live image. It uses
[archiso](https://gitlab.archlinux.org/archlinux/archiso) and Arch's rolling
packages rather than maintaining a custom kernel or distribution. The target
install keeps a lightweight XFCE desktop and focuses on Steam/Proton, Mesa and
Vulkan drivers for AMD/Intel, GameMode, Gamescope, and MangoHud. It leaves out
additional launchers and standalone Wine tools by default; install those only
if you need them.

This is an early OS foundation, not a polished console interface or a
self-installing image. The ISO boots the standard Arch live environment. Use
`archinstall` to install Arch to a disk and connect to the internet. On the
installed system, clone this repository and run:

```sh
sudo pacman -S --needed git
git clone https://github.com/ieatfarts965-design/open-os.git
cd open-os
sudo bash scripts/install-open-os.sh
```

The repository contains the build configuration, not a prebuilt ISO. Build one
using the steps below before installing Open OS.

That installs the Open OS desktop and gaming packages, enables networking,
Bluetooth, and the login manager, then installs the requested desktop apps.
It enables multilib for Steam/32-bit libraries and performs a full Arch
package upgrade before installing. It downloads the Flatpak applications after
installation, so an internet connection is required; those app runtimes are
not bundled in the ISO. The grayscale Open OS logo is installed and shown by
the LightDM login greeter, and the Open OS wallpaper is configured as XFCE's
default desktop background. A lightweight desktop clock shows the 24-hour
time, weekday, and date in Anurati when a desktop-installable font is present;
otherwise fontconfig falls back to DejaVu Sans, installed with the OS. Browser
previews use the optional local Anurati WOFF2 when present and fall back to
sans-serif otherwise. The free Anurati font on the
[official author page](https://www.behance.net/gallery/33704618/ANURATI-Free-Font)
is for personal use; font binaries are Git-ignored and not shipped. The WOFF2 is
for browser previews only. To use Anurati in the desktop clock, provide a
licensed TTF or OTF named `assets/anurati-regular.ttf` or
`assets/anurati-regular.otf` before running the installer or building an ISO.
The installer and ISO builder install that local file when present. Do not
redistribute an image containing Anurati unless your license permits it.
Review the Arch Linux installation guide and back up important data before
installing.

## Build the ISO

Build on an x86_64 Arch Linux machine or VM with internet access. Install
`archiso` and `git`, then clone this repository. A build needs root privileges
and several gigabytes of free disk space for the temporary work directory and
ISO; 20 GB free and 8 GB RAM are reasonable starting points. The resulting ISO
will be in `out/`.

```sh
sudo pacman -S --needed archiso git zip unzip
git clone https://github.com/ieatfarts965-design/open-os.git
cd open-os
sudo bash scripts/build-iso.sh
```

The build script copies Arch's installed `releng` profile, overlays the Open
OS profile, enables the multilib repository, and adds the packages in
`packages.x86_64`. It then invokes `mkarchiso`. Override paths if desired:

```sh
sudo env OUTPUT_DIR=/path/to/output WORK_DIR=/path/to/work bash scripts/build-iso.sh
```

To package the ISO in a ZIP for sharing, run:

```sh
cd out
zip -0 -j ../Open-OS.zip ./*.iso
unzip -l ../Open-OS.zip
```

The ISO is already compressed, so ZIP's store mode (`-0`) keeps packaging quick
and does not meaningfully increase the file size. Do not commit the ISO or ZIP
to the source repository; publish it as a release download or use a file host
that supports its size. GitHub release assets have a 2 GB per-file limit, so a
larger ZIP must be split or hosted elsewhere.

To install from a ZIP, extract the `.iso` first, write that ISO to a USB drive
with a tool such as [Rufus](https://rufus.ie/), [Etcher](https://etcher.balena.io/),
or [Ventoy](https://www.ventoy.net/), and boot the USB on a test machine.
Writing an image erases the selected drive; verify it carefully. The image
starts the Arch live environment; it is not an unattended installer. Use
`archinstall` from the live session to install Arch, then follow the setup
steps above to configure Open OS.

The current self-contained live ISO is expected to be several gigabytes. A
rough 3–5 GB compressed-size estimate is **not measured**; the image has not
been built in this Windows workspace, and the actual size will vary with Arch
package updates. The Flathub applications are downloaded later and are not
included in that estimate. An 8 GB USB drive is the minimum; 16 GB is more
practical. A 300 MB image cannot contain a bootable Linux environment and this
gaming stack; that limit would require a network installer that downloads
packages during setup. `build-iso.sh` does not produce a 300 MB installer.

## Hardware and software

- The image targets x86_64 PCs and uses Arch Linux's standard live boot flow.
- AMD and Intel graphics use Mesa and the corresponding Vulkan ICDs.
- NVIDIA proprietary drivers are not bundled: they are kernel-version
  sensitive and have licensing implications. Install the matching driver on
  the target system if needed.
- Steam and some 32-bit games require the multilib repository, which the build
  script enables in the image profile.
- Spotify, Discord, Firefox, Heroic Games Launcher, Sober, and Vinegar are
  installed from Flathub by `install-open-os.sh`. Heroic is a third-party
  client for Epic's store, not Epic's official launcher. Roblox is not
  officially supported on Linux: Sober (player) and Vinegar (Studio) are
  community projects and may stop working after Roblox updates.
- The OS cannot guarantee higher FPS; results depend primarily on hardware,
  drivers, thermals, and game settings. GameMode and Gamescope are available
  for opt-in use, and MangoHud provides an FPS/performance overlay.
- Steam, Spotify, and Discord are proprietary and have their own terms. Open
  OS does not include game content. Lutris, Winetricks, and standalone Wine
  are intentionally not installed by default.

The ISO has not been tested across hardware. Before installing, back up
important data and verify the live image boots and detects your hardware.

## Project layout

- `assets/open-os-logo.svg` — grayscale symbol artwork with an Open OS
  wordmark rendered as text, optionally styled by a local Anurati font.
- `assets/anurati-regular.woff2` — optional local-only browser preview font;
  ignored by Git and not included in the OS image.
- `assets/open-os-wallpaper.svg` — grayscale desktop wallpaper used as the
  default XFCE background; open `assets/open-os-wallpaper.html` for a
  fullscreen preview with a live 24-hour clock, weekday, and date.
- `assets/open-os-startup.svg` — looping animated startup splash art; open
  `assets/open-os-startup.html` for a fullscreen browser preview. It is not
  wired into the boot chain yet.
- `profile/profiledef.sh` — Open OS ISO identity and image settings.
- `profile/xfce4-desktop.xml` — system XFCE wallpaper default.
- `profile/open-os-clock.conf` and `profile/open-os-clock.desktop` — live
  24-hour clock, weekday, and date overlay.
- `packages.x86_64` — live-image package selection.
- `scripts/build-iso.sh` — assembles the profile and runs `mkarchiso`.
- `scripts/install-open-os.sh` — installs the target desktop, gaming stack,
  and Flathub applications after Arch installation.

## License

Open OS build configuration is MIT-licensed; see `LICENSE`. Included
distribution packages and game clients retain their own licenses.
