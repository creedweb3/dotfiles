# dotfiles

A tinted, translucent Hyprland rice for Arch Linux. Every colour comes from
the wallpaper: `wall <image>` (or SUPER+W) sets it and re-themes Hyprland,
the Quickshell bar, pop-ups and notifications, kitty, rofi, btop, cava, fastfetch,
Spotify (spicetify) and Discord (Vesktop), yazi, GTK and Qt apps, the cursor,
and the boot and login screens. JetBrains Mono is the
font everywhere.

Colours: `wall` picks the palette with `palette-pick` (the same picker the demo
and `boot-theme` use), writes it to `~/.cache/rice/palette.json` for Quickshell,
and feeds it to every wallust template through `wallust cs`. Red, green, yellow
and magenta keep their meaning for errors and success, lightened until they are
readable.

## From a blank PC

Everything from an empty disk to the finished rice, in five steps. Already on
Arch? Skip to [Install](#install).

> [!WARNING]
> Installing Arch erases the disk you pick in step 3. Back up anything on it first.

### 1. Make the USB

1. Download the ISO from [archlinux.org/download](https://archlinux.org/download/).
2. Write it to a USB stick (8 GB or more) with [Ventoy](https://www.ventoy.net),
   [Rufus](https://rufus.ie) or [balenaEtcher](https://etcher.balena.io).
3. Boot from the stick (the boot menu key is usually F12, F11, F8 or Esc).
   Turn off **Secure Boot** in the firmware settings if the stick does not start.

### 2. Get online

A network cable needs nothing: skip to the ping. For Wi-Fi, use `iwctl` in the
live system:

```sh
iwctl device list                                  # your Wi-Fi device, usually wlan0
iwctl station wlan0 scan
iwctl station wlan0 get-networks                   # the networks in range
iwctl --passphrase "your-password" station wlan0 connect "Network Name"
```

Check the connection:

```sh
ping -c 3 archlinux.org
```

Three replies mean you are online. `Temporary failure in name resolution` means
not yet: wait a few seconds and ping again, or check the password.

### 3. Install Arch with archinstall

Update the installer first, then start it:

```sh
pacman -Sy archinstall
archinstall
```

Go through the menu with the arrow keys and Enter. These are the choices the
rice expects; anything not listed can stay as it is.

| Menu entry | Pick | Why |
|---|---|---|
| Archinstall language | English | the installer's own menus only |
| Locales | **keyboard layout: `us`** (`@` on Shift+2; `uk` puts `"` there); language `en_US.UTF-8` | the rice uses `us` in Hyprland too; a different layout here makes your password hard to type at the login screen |
| Mirrors and repositories | mirror region: your country; optional repositories: `multilib` | faster downloads; `multilib` only for Steam |
| Disk configuration | Use a best-effort default partition layout → your disk → **`ext4`**, separate `/home` partition: **no** | simple and proven; erases that disk, so check its name (NVMe SSDs show as `/dev/nvme0n1`, SATA disks as `/dev/sda`). Disk encryption is in here too (optional, good on a laptop; the password prompt shows on the themed splash) |
| Swap | zram (default) | compressed swap in RAM, nothing to size |
| Bootloader | **Grub**; UKI (unified kernel images): **off**; removable: either | the rice themes the GRUB menu; UKI is for systemd-boot and with GRUB can leave the menu without the normal initramfs it boots. Removable also puts GRUB at the fallback path, which helps if the firmware forgets boot entries |
| Kernels | `linux` (default) | |
| Additional firmware | default | |
| Hostname | any name | your PC's name on the network |
| Authentication | user account: add yourself, **superuser: yes**; root password: leave empty | the rice installer uses sudo |
| Profile | **Minimal** | the rice installs Hyprland, the login screen and the rest |
| Applications | audio: **Pipewire**; Bluetooth: any | the rice sets up Bluetooth itself |
| Network configuration | **Use NetworkManager** | the bar, Settings and login screen use it |
| Pacman | parallel downloads: 5 or more | faster downloads |
| Additional packages | `git`; with an **NVIDIA** card also `nvidia-open-dkms nvidia-utils linux-headers` | `git` downloads the rice; the `-dkms` driver builds for any kernel and needs the headers. AMD and Intel need nothing extra |
| Timezone | yours | |
| Automatic time sync (NTP) | on (default) | |

Then pick **Install**. When it finishes, answer **no** to chrooting in, then:

```sh
reboot
```

Remove the USB stick while the PC restarts.

<details>
<summary>Why ext4, and when to pick btrfs</summary>

ext4 is the simplest, most proven choice and needs no thought after the
install. One partition (no separate `/home`) means no space is stuck on the
wrong side; back up your files before a reinstall. Pick `btrfs` instead if you
want snapshots to undo a bad update (with `snapper` and `grub-btrfs`, set up
later) and transparent compression.

</details>

<details>
<summary>NVIDIA graphics card</summary>

The driver packages are in the **Additional packages** row above. Hyprland on NVIDIA
may need a few more settings; see the
[Hyprland NVIDIA page](https://wiki.hyprland.org/Nvidia/). AMD and Intel need
nothing extra.

</details>

### 4. First boot: get online again

Log in with your user at the text prompt. Wi-Fi is now handled by
NetworkManager:

```sh
nmcli device wifi list                                       # the networks in range
nmcli device wifi connect "Network Name" password "your-password"
ping -c 3 archlinux.org
```

It reconnects by itself from now on.

### 5. Install the rice

```sh
git clone https://github.com/creedweb3/dotfiles ~/dotfiles && cd ~/dotfiles
./install.sh
```

Pick your apps and a starting preset, confirm, and wait for every step to
show a ✓ (about 10 to 30 minutes, mostly downloads). Then:

```sh
reboot
```

You get the themed boot menu, the splash, then the login screen. Log in, and
you are in Hyprland. Press **SUPER+W** to pick a wallpaper and **SUPER+/** to see
every shortcut.

> [!TIP]
> Something failed? The installer prints the last lines and the full log path
> (`~/.cache/rice-install.log`). Fix the cause, then run `./install.sh` again:
> it is safe to repeat.

## Install

Arch Linux and Arch-based distros (EndeavourOS, CachyOS, ...). It needs
Hyprland 0.57+ and Quickshell. Read `install.sh` before running it: it uses sudo,
runs a full system upgrade (`pacman -Syu`), and builds AUR packages (yay, the
core AUR packages and any AUR apps you pick) without showing their PKGBUILDs.

    git clone https://github.com/creedweb3/dotfiles ~/dotfiles && cd ~/dotfiles
    ./install.sh

In a terminal it checks the system, offers the optional apps and a starting
preset in menus, shows a summary to confirm, then installs with a progress line
per step. Each run keeps its full output in `~/.cache/rice-install/<date>.log`
(`~/.cache/rice-install.log` points at the newest). The menus use
[gum](https://github.com/charmbracelet/gum), installed first if missing.
Existing configs are moved to `~/.config/rice-backup-<date>` first.

| Option | Does |
|---|---|
| `--apps=id,id` | pick optional apps by id, e.g. `--apps=brave,steam,vlc` |
| `--all-apps` | pick every optional app |
| `--personal` | restore your own setup saved in `personal/` (see below) |
| `--yes` | no menus or questions (for scripts and reinstalls) |
| `--demo` | walk through the screens without installing or changing anything |
| `wallpaper` | start from this image instead of a preset wallpaper |

Package lists live in `packages/`:

- `core.pacman` - the rice's packages from the official repos (pacman)
- `core.aur` - the few from the AUR (yay, set up if missing)
- `apps.conf` - the optional apps: id, source (`pacman` or `aur`), package,
  category, name. Add a line to offer another app.

Optional apps: Brave, Vesktop (Discord), Spotify, Spicetify, Tidal, VS Code,
Claude, Claude Code, Steam (needs the multilib repo), qBittorrent, VLC and 7-Zip.
None are installed unless picked. They install one at a time: if one fails
(an AUR build, a signing key, a download), the others still install and the
summary at the end says which to retry and how.

SUPER+B and the browser special workspace start Brave. Without it, change
`browser` in `hypr/hyprland.lua` (and `web:` in `~/.config/rice/deck.conf`)
to the browser you use.

Other distros are not supported by the script; `packages/` lists the
dependencies to find there.

### Reinstalling your own machine

`scripts/rice-snapshot` saves this machine's personal state into `personal/`:
Settings choices, window / power / night light / display / shortcut changes,
the wallpaper and its preset, which optional apps are installed, openTHX EQ
profiles and app modes, and this PC's audio rules. Nothing secret (no tokens,
passwords or network names). Run it, commit `personal/`, then on the new install:

    git clone https://github.com/creedweb3/dotfiles ~/dotfiles && cd ~/dotfiles
    ./install.sh --personal

That installs the saved apps, starts from the saved wallpaper and preset, and
puts the settings back. openTHX is installed separately (its own repo): after
installing and opening it once, the install summary gives the one line that
restores its EQ profiles and app modes.

## Keys

| Keys | Action |
|---|---|
| SUPER+/ | every shortcut; type to search, enter runs one |
| SUPER+T | terminal (kitty; Settings > Default apps) |
| tap SUPER | launcher: apps, `>` rice commands, `=` calculator, `:` emoji, `;` clipboard, `@` power |
| SUPER+E / B | yazi (files) / browser |
| SUPER+S | settings |
| SUPER+X | quick panel |
| SUPER+W | pick a wallpaper (arrows preview, enter applies) and re-theme |
| SUPER+Q | close window |
| SUPER+F / SUPER+ALT+Space | fullscreen / float |
| SUPER+V | clipboard history |
| SUPER+1..9, 0 / SUPER+ALT+1..9, 0 / SUPER+SHIFT+1..9, 0 | workspaces / move window and follow / move window, stay here |
| SUPER+M / C | music / chat special workspace |
| SUPER+SHIFT+B / SUPER+Esc | browser / system monitor (the rice's sysmon) special workspace; started the first time |
| SUPER+U | mute the microphone |
| SUPER+L | lock |
| SUPER+SHIFT+S | screenshot a region to the clipboard |
| SUPER+SHIFT+C | colour picker |

These are the defaults. To change one, open Settings > Shortcuts, click it and
press the new keys (esc cancels; with no modifier held, SUPER is added). A key
that is already taken is refused. Changes go to `~/.config/hypr/rice-keys.lua`
and apply at once (`hyprctl reload`); the SUPER+/ sheet shows them too. "reset
shortcuts" puts them all back. While it records, Hyprland is in an empty submap
so the old shortcut does not run; if Quickshell dies mid-recording, press
CTRL+ALT+Escape (or run `hyprctl dispatch 'hl.dsp.submap("reset")'`). Workspace numbers, arrows, mouse
and media keys can't be changed there. Symbol keys assume a US layout.

Apps that ask for admin rights show the rice's own password prompt (Quickshell
is the polkit agent).

## Quick panel

SUPER+X, or click the bar's centre. Tabs: Dashboard, Media, System, Deck and Theme.

- **Deck**: twelve buttons (screenshot, record, colour picker, terminal, files, browser,
  mute mic, game mode, clipboard, emoji, calculator, stay awake). Each runs its line from
  `~/.config/rice/deck.conf`; install.sh copies `rice/deck.conf` there once, then never
  touches it. Toggles light up from a `key?:` check line (exit 0 = on). Game mode turns
  off animations and blur until pressed again or logout; stay awake stops hypridle.
- **Theme**: the current wallpaper with previous / next arrows, the palette, the presets
  as tiles, and the panel dim and graph strength sliders. The rest is in Settings.

## Notifications and bar pop-ups

Quickshell is the notification daemon (no mako; if mako is installed, remove it with
`sudo pacman -Rns mako`, or it can grab notifications before Quickshell starts). Pop-ups stack under the bar on the
right, newest on top, at most three plus "+N more"; the line along the bottom is the
time left and pauses while you point at one. Critical ones stay until dismissed.
Settings > Panels > notifications picks a wallpaper tint or neutral.

Click the clock for the notification centre: the date, a month calendar with week
numbers, focus mode (no pop-ups, critical ones still show) and the history with
dismiss and clear all. The clock counts what came in since you last opened it.
`qs -c rice ipc call notifs toggleDnd` and `... notifs clear` do the same from scripts.

The bar's sound, Bluetooth and Wi-Fi icons open small pop-ups on click (volume and
output, openTHX on / off; devices; networks), each with "more settings". Right click
still mutes or turns off; scroll on sound changes the volume. While a special
workspace shows (SUPER+M / C), the workspace numbers turn into its icons.

## Settings

SUPER+S opens settings: theme, bar, windows, panels, lock screen, graphs,
shortcuts, sound, Wi-Fi, wired, VPN, Bluetooth, monitors, night light, power
and default apps. Look options are saved in `~/.config/rice/prefs.json`.
Display, night light, power and lock options are saved in
`~/.config/hypr/rice-monitors.lua`, `rice-night.conf`, `rice-idle.conf` and
`rice-lock.conf`; hyprland.lua, hyprsunset, hypridle and hyprlock read them.
Monitor changes revert after 15 s unless kept.

Each look option shows ✓ when it is at its default. Otherwise ↺ puts it back and
☆ makes the current value your default (saved in `~/.config/rice/defaults.json`).
"reset ‹page›" under a page and "reset all" in the side menu go back to your
defaults; "factory reset" forgets them and goes back to the rice's own look.

The power button (Settings > Power) can open the power menu, shut down, sleep or
do nothing. Hyprland handles it, so logind must leave the key alone. Run this
once (it needs sudo, so install.sh does not do it):

    sudo mkdir -p /etc/systemd/logind.conf.d
    printf '[Login]\nHandlePowerKey=ignore\n' | sudo tee /etc/systemd/logind.conf.d/rice-power-key.conf
    sudo systemctl kill -s HUP systemd-logind

Sound > Input > noise suppression writes an rnnoise filter to
`~/.config/pipewire/pipewire.conf.d/99-rice-rnnoise.conf`, restarts PipeWire and
makes "Noise suppressed mic" the input.

Brightness of external monitors (DDC/CI) needs the `i2c-dev` module and your
user in the `i2c` group; install.sh does not change that.

## Lock screen

SUPER+L, the idle timer and sleep lock with hyprlock (`hypr/hyprlock.conf`):
the wallpaper blurred behind the preset's symbol, the weekday, a big 12-hour
clock, the date and a square password field; around it a greeting (top left),
network, volume and the sound device (top right), now playing with the cover in
the music style (vinyl, disc or poster) and clickable ⏮ ⏯ ⏭ (bottom left), and a
system card with uptime, cpu, memory, temperature and disk (bottom right). The hint
under the field turns into a warning when caps lock is on. The live parts come
from `scripts/rice-lockinfo`.

Settings > Lock screen switches each part on or off and picks the day and date
style; "lock now" tries it. If hyprlock ever crashes, the screen stays locked.
Switch to a text console (Ctrl+Alt+F2), log in and run:

    hyprctl --instance 0 eval 'hl.config({ misc = { allow_session_lock_restore = true } })'
    hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'

then unlock and turn the option off again (or log out and back in). It stays
off normally because, while on, any program could replace a running lock.

## Boot screens

    sudo boot-theme

Draws the GRUB menu, the Plymouth splash and the disk-password screen from the
current wallpaper (blurred backdrop, the preset symbol in the accent) and
installs them. You rarely need to run it: they follow the wallpaper by themselves. install.sh enables
`rice-boot-sync.path`, a root systemd unit that reruns boot-theme a few seconds
after the wallpaper or preset changes (only when the result differs, so logging in
does nothing; the splash's initramfs rebuild runs at low priority in the
background). Root never opens your files: the images are drawn as your user and
root checks them (plain PNGs of the expected sizes, `#rrggbb` colours) before
writing the themes. Watch it with `journalctl -u rice-boot-sync`. In `/etc/default/grub` it sets `GRUB_THEME`, `GRUB_GFXMODE` and
the quiet kernel options (`quiet splash loglevel=3 rd.udev.log_level=3
systemd.show_status=auto vt.global_cursor_default=0`), keeping the original as
`grub.rice-backup`. It also removes the "Loading Linux" / "Loading initial
ramdisk" lines from `/etc/grub.d/10_linux` (original kept as
`10_linux.rice-backup`), so the screen goes straight from the menu to the splash
with no text in between. A grub upgrade brings those lines back; run boot-theme
again. Both quiet steps wait until the splash is set up (`plymouth` installed
and its mkinitcpio hook added), so the screen is never blank between the menu
and the login. install.sh does both: it installs `plymouth` and adds the hook
right after `systemd` or `udev` in `/etc/mkinitcpio.conf` (the original kept as
`mkinitcpio.conf.rice-backup`). If HOOKS is set in `/etc/mkinitcpio.conf.d/`
instead, it leaves it and tells you to add the hook there.

It also installs the SDDM login screen (`/usr/share/sddm/themes/rice`, selected
in `/etc/sddm.conf.d/rice.conf`), laid out as the hyprlock lock screen: the
blurred wallpaper, symbol, weekday, clock, date and password field in the
middle, a greeting with the user top left (click to switch user), the Wi-Fi
network top right, the session bottom left (Hyprland by default, click to switch)
and sleep / restart / shut down bottom right. SDDM cannot read your home folder,
so boot-theme copies in the backdrop, the symbol and the colours. The network name comes from a NetworkManager
dispatcher script (`/etc/NetworkManager/dispatcher.d/90-rice-greeter`, installed by
install.sh), which keeps it in `/run/rice/net` for the login screen. install.sh enables SDDM, so it is the login screen from the next boot; if
another login manager is already enabled, it leaves it and tells you how to
switch.

Extras: `tty-clock -c -C 4 -b` for the big clock, `cava` for the visualiser,
`btop` for a monitor in a text console or over SSH (themed like the sysmon). In Vesktop, enable the "wallust" theme once in
Settings > Themes.

## Layout

- `hypr/hyprland.lua` - compositor, gaps, blur, opacity, keys (Hyprland 0.57+ reads only Lua)
- `hypr/hyprlock.conf`, `hypr/hypridle.conf` - lock screen and idle timeouts
- `quickshell/` - bar, quick panel, OSD, shortcuts sheet, launcher, wallpaper picker,
  settings and password prompt; linked to `~/.config/quickshell/rice`, run as `qs -c rice`
- `wallust/` - palette settings and one template per app
- `kitty/`, `rofi/`, `fastfetch/` - app configs (colours come from wallust)
- `fontconfig/` - JetBrains Mono as the default sans, serif and monospace font
- `scripts/wall` - wallpaper + re-theme command
- `scripts/palette-pick` - the palette from a wallpaper
- `scripts/cursor-theme` - the "dart" cursor (XCursor and hyprcursor), links in the accent
- `scripts/boot-theme` - GRUB, Plymouth and SDDM themes from the wallpaper (run with sudo)
- `sddm/` - the login screen theme
- `rice/deck.conf` - default commands for the quick panel's deck buttons
- `packages/` - what install.sh installs: core packages and the optional apps

## License

Code: GPL-3.0 (`LICENSE`). Wallpapers and preset symbols belong to their
artists and rights holders; sources are in `CREDITS.md`.
