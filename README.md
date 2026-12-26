# dotfiles

A tinted, translucent Hyprland rice for Arch Linux, where every colour comes from
the wallpaper. Pick a wallpaper with **SUPER+W** (or `wall <image>`) and everything
re-themes to match:

- **Desktop:** Hyprland, the Quickshell bar, quick panel, pop-ups, notifications,
  launcher, settings and system monitor
- **Apps:** kitty, rofi, btop, cava, fastfetch, Dolphin, Gwenview, Ark, Partition Manager,
  Spotify (Spicetify), Discord (Vesktop), GTK and Qt apps, and the cursor
- **Ready to use:** Brave, VLC with every codec, Gwenview for photos (HEIC, AVIF,
  JPEG XL, camera RAW…), and pendrives that mount the moment they are plugged in
- **Boot to desktop:** the GRUB menu, the Plymouth splash, the login screen (SDDM)
  and the lock screen (hyprlock)

JetBrains Mono is the font everywhere.

**Contents:** [From a blank PC](#from-a-blank-pc) ·
[The installer](#the-installer) · [Keys](#keys) · [Quick panel](#quick-panel) ·
[Notifications and bar pop-ups](#notifications-and-bar-pop-ups) ·
[Settings](#settings) · [Lock screen](#lock-screen) ·
[Boot and login screens](#boot-and-login-screens) · [Extras](#extras) ·
[Layout](#layout) · [Releasing](#releasing) · [License](#license)

## From a blank PC

Everything from an empty disk to the finished rice, in five steps. Already on
Arch? Skip to [The installer](#the-installer).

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
| Swap | zram (default) | compressed swap in RAM, nothing to size (the rice sets it up either way) |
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

The driver packages are in the **Additional packages** row above. Hyprland on
NVIDIA may need a few more settings; see the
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

## The installer

For Arch Linux and Arch-based distros (EndeavourOS, CachyOS, ...), with
Hyprland 0.57+ and Quickshell.

```sh
git clone https://github.com/creedweb3/dotfiles ~/dotfiles && cd ~/dotfiles
./install.sh
```

> [!NOTE]
> Read `install.sh` before running it. It uses sudo, runs a full system
> upgrade (`pacman -Syu`), and builds AUR packages (yay, the core AUR packages
> and any AUR apps you pick) without showing their PKGBUILDs.

It checks the system, offers the optional apps and a starting preset in menus,
shows a summary to confirm, then works through eight steps. The running step
shows a live line with a spinner, the time so far and what it is doing now;
finished steps stay as a ✓ with their time. The menus use
[gum](https://github.com/charmbracelet/gum), installed first if missing.

What it sets up:

- **Packages:** everything in `packages/` (pacman, then the AUR through yay,
  which it installs if missing), the video decoding driver for your GPU (NVIDIA
  or Intel; AMD's comes with mesa), and the optional apps you picked.
- **Configs:** linked from this repo into `~/.config`. Existing ones are moved
  to `~/.config/rice-backup-<date>` first.
- **Boot and login screens:** Plymouth with its mkinitcpio hook, the SDDM login
  screen (enabled from the next boot), and the unit that keeps them matched to
  the wallpaper. See [Boot and login screens](#boot-and-login-screens).
- **Services:** Bluetooth, power profiles, NetworkManager's dispatcher (for the
  login screen's network name), and pendrive automount (udiskie).
- **Memory:** swap in compressed RAM (zram, `memory/zram-generator.conf`) and
  earlyoom (`memory/earlyoom.conf`): when RAM and swap both run out, it ends the
  process using the most (usually one browser tab) instead of the desktop
  freezing. Its log: `journalctl -u earlyoom`. Apps kept loaded in the
  background (Brave, music, chat) are compressed into zram after 2 minutes out
  of sight (`rice-trim`; `rice-trim --status` shows what it did), so they stay
  instant to open but take about a third of the RAM. Huge pages only go to
  programs that ask for them (`memory/thp.conf`), so none sit half used.
  Memory that doesn't compress is left where it is. Idle leftovers go too: your
  files in /tmp (kept in RAM) untouched for a day, and test browsers left
  running after their program ended. The broom button in the quick panel's
  memory card (free up memory, `rice-trim --now`) does all of it at once. For
  everyone's files, /tmp is cleared once untouched for 3 days (`memory/tmp.conf`).
- **Default apps:** folders open in Dolphin, photos in Gwenview, videos and
  music files in VLC, archives in Ark, text files in VS Code and links in
  Brave, each for every format it reads (Settings > Default apps and File types
  change them).
- **First theme:** the starting wallpaper and its colours.

Each run keeps its full output in `~/.cache/rice-install/<date>.log`
(`~/.cache/rice-install.log` points at the newest).

| Option | Does |
|---|---|
| `--apps=id,id` | pick optional apps by id, e.g. `--apps=steam,qbittorrent` |
| `--all-apps` | pick every optional app |
| `--personal` | restore your own setup saved in `personal/` (see below) |
| `--yes` | no menus or questions (for scripts and reinstalls) |
| `--demo` | walk through the screens without installing or changing anything |
| `wallpaper` | start from this image instead of a preset wallpaper |

### Packages and optional apps

Package lists live in `packages/`:

- `core.pacman`: the rice's packages from the official repos
- `core.aur`: the few from the AUR
- `apps.conf`: the optional apps (id, source `pacman` or `aur`, package,
  category, name). All of them install with yay; the source is a label. Add a
  line to offer another app.

Installed for everyone: Brave (the browser), VLC with all its plugins, the
GStreamer codecs, DVD and Blu-ray libraries and hardware decoding, and Gwenview
with every image format (HEIC, AVIF, JPEG XL, camera RAW, PSD, EXR…).

Optional apps: Vesktop (Discord), Spotify, Spicetify, Tidal, Claude, Claude
Code, Steam (needs the multilib repo), qBittorrent and Proton
Authenticator.
None are installed unless picked. They install one at a time: if one fails
(an AUR build, a signing key, a download), the others still install and the
summary at the end says which to retry and how.

SUPER+B and the browser special workspace start Brave. To use another browser,
change `browser` in `hypr/hyprland.lua` (and `web:` in `~/.config/rice/deck.conf`).

Other distros are not supported by the script; `packages/` lists the
dependencies to find there.

### Reinstalling your own machine

`scripts/rice-snapshot` (or CTRL+SUPER+S) saves this machine's personal state
into `personal/`: Settings choices, window / power / night light / display /
shortcut changes, the wallpaper and its preset, which optional apps are
installed, openTHX EQ profiles, this PC's audio rules, the
sound devices hidden or switched off in Settings > Sound, VLC's picture
settings and profiles, and the default apps for folders, photos, videos, music
files, archives, text files and links, and your own defaults from Settings' "make default".
Nothing secret (no tokens, passwords or network names). `rice-snapshot --check`
saves nothing and says what changed here since the last save. Run it, commit
`personal/`, then on the new install:

```sh
git clone https://github.com/creedweb3/dotfiles ~/dotfiles && cd ~/dotfiles
./install.sh --personal
```

That installs the saved apps, starts from the saved wallpaper and preset, and
puts the settings back. If `personal/bluetooth/` is there (kept by hand, not by
the snapshot) it also gives Linux its own Bluetooth address, for a PC that
dual-boots Windows: headphones and speakers then keep a separate pairing for
each system, and pairing in one no longer breaks the other. If `personal/brave-mega/`
is there (also kept by hand) it installs a backup of the Brave profiles to
`~/MEGA/Brave Profiles`: every 3 hours, at logout and on SUPER+SHIFT+M (bound
in `personal/hypr/rice-personal.lua`); with no `~/MEGA` folder it does nothing.
If `personal/brave/` is there, Brave opens on the profile named in
`personal/brave/default-profile` (its menu entry, links from other apps,
plain `brave` and SUPER+B), with no profile picker, and each profile gets its own launcher entry
("Brave - Creed", "Brave - Deep", ...; after adding, renaming or deleting a
profile, run `personal/brave/brave-profile-entries` again). Restore the profiles first; if they are not
there yet, the install summary says to run `personal/brave/brave-default-profile`
afterwards. Its `policies/` folder is copied to `/etc/brave/policies`, so every profile, new
ones included, starts with Google as the search engine and has News, Rewards, VPN and Together
switched off (no new-tab cards for them), with no restart; delete a file there to undo it. If `personal/qbittorrent/` is there (kept by hand) and qBittorrent is
installed, it gets the pitch-black Rice Mono theme (from
[qbittorrent-theme](https://github.com/creedweb3/qbittorrent-theme), pinned to a
release), a launcher that gives it the portal's file picker with live drives, a
fully opaque window (`personal/hypr/rice-personal.lua`) and settings for the fastest
downloads with no seeding: no speed, connection or queue limits, a torrent stops the
moment it finishes, and every torrent gets a fresh list of working public trackers.
Its port (21480) is opened in ufw, along with UDP from the router so qBittorrent can
open the port on the router itself through UPnP; if qBittorrent was open,
the install summary says to quit it and run `personal/qbittorrent/qbittorrent-rice`.
openTHX is installed separately (its own repo): after
installing and opening it once, the install summary gives the one line that
restores its EQ profiles (each app's mode stays as set on that PC).

### Updating

Pull, and the running desktop follows by itself:

```sh
cd ~/dotfiles && git pull
```

The configs and the rice's commands (`wall`, `rice-shell`, ...) are links into
the repo, so a pull changes them at once. git then runs `scripts/rice-refresh`
(the hooks in `.githooks/`, which install.sh turns on): Hyprland reloads, the
bar restarts and the colours are made again from the current wallpaper, each
only when its files changed. A branch switch does the same. Parts owned by root
(boot screens, login screen, PAM) need sudo, so when those or the package lists
change it prints what to run instead (`./install.sh --yes`, or the `pacman` /
`yay` line for new packages). Every pull also links the whole rice again from
[links.conf](links.conf), the same list install.sh links from: every config and
command, new ones included, and any link that went missing is put back (a file
of yours in a link's place is moved to `~/.cache/rice/backup/` first). Pendrive
automount (once udiskie is installed) and default apps where you have not
chosen one are set up as the pull arrives; links to files that left the rice
(yazi's) are removed. Every file in the repo is in links.conf, linked or
skipped with the reason: CI and the release script refuse to go ahead
otherwise, so an update never misses something an install sets up.

Each release has a version (Settings > About shows yours) and notes in
[CHANGELOG.md](CHANGELOG.md), also on the
[releases page](https://github.com/creedweb3/dotfiles/releases). When a pull
moves you to a new version, a notification says which. `main` is the latest
code; to stay on releases only, check out a version tag (`git checkout v1.0.0`)
and move to the next with `git fetch --tags && git checkout v1.1.0`.

Quickshell has to be built for the exact Qt that is installed, and Arch
sometimes ships a Qt update before its rebuilt Quickshell (the bar then warns it
may crash). install.sh rebuilds it when they differ, and a pacman hook checks
again after every Qt or Quickshell update and says to run `rice-qs-rebuild`
when they differ.

## Keys

| Keys | Action |
|---|---|
| SUPER+/ | every shortcut; type to search, enter runs one |
| tap SUPER | launcher: apps, `>` rice commands, `=` calculator, `:` emoji, `;` clipboard, `@` power |
| SUPER+T | terminal (kitty; Settings > Default apps) |
| SUPER+E / B | Dolphin (files) / browser |
| SUPER+S | settings |
| SUPER+X | quick panel |
| SUPER+W | pick a wallpaper (arrows preview, enter applies) and re-theme |
| SUPER+Q | close window |
| SUPER+F / SUPER+ALT+Space | fullscreen / float |
| SUPER+V / SUPER+. | clipboard history / emoji |
| SUPER+1..9, 0 / SUPER+ALT+1..9, 0 / SUPER+SHIFT+1..9, 0 | workspaces / move window and follow / move window, stay here |
| SUPER+M / C | music / chat special workspace |
| SUPER+SHIFT+B / SUPER+Esc | browser / system monitor special workspace; started the first time |
| SUPER+U | mute the microphone |
| SUPER+L / SUPER+SHIFT+L | lock / sleep |
| SUPER+SHIFT+S / Print | screenshot a region / the whole screen |
| SUPER+SHIFT+C | colour picker |

<details>
<summary>More keys</summary>

| Keys | Action |
|---|---|
| SUPER+arrows / SUPER+SHIFT+arrows | focus / move window in that direction |
| SUPER+- / = (SHIFT for height) | shrink / grow the window |
| SUPER+J | switch the split direction |
| SUPER+ALT+F / SUPER+P | maximise / pin a floating window on every workspace |
| CTRL+SUPER+\ / SUPER+ALT+\ | centre the window / picture-in-picture |
| ALT+Tab / SHIFT+ALT+Tab | cycle windows on the workspace |
| CTRL+SUPER+left / right | previous / next workspace |
| CTRL+SUPER+Space / = / - | play-pause / next / previous track |
| CTRL+ALT+V | audio mixer (pavucontrol) |
| CTRL+ALT+R / SUPER+SHIFT+ALT+R | record the screen / a region |
| CTRL+ALT+C | clear notifications |
| CTRL+ALT+Delete | power menu |
| SUPER+A | openTHX pop-up (only when openTHX is installed) |
| CTRL+SUPER+ALT+R / CTRL+SUPER+SHIFT+R | restart the shell / reload Hyprland |
| SUPER+SHIFT+E | log out of Hyprland |

</details>

These are the defaults. To change one, open Settings > Shortcuts, click it and
press the new keys (Esc cancels; with no modifier held, SUPER is added). A key
that is already taken is refused. Changes go to `~/.config/hypr/rice-keys.lua`
and apply at once (`hyprctl reload`); the SUPER+/ sheet shows them too. "reset
shortcuts" puts them all back. Workspace numbers, arrows, mouse and media keys
can't be changed there. Symbol keys assume a US layout.

While it records, Hyprland is in an empty submap so the old shortcut does not
run. If Quickshell dies mid-recording, press CTRL+ALT+Escape (or run
`hyprctl dispatch 'hl.dsp.submap("reset")'`).

Apps that ask for admin rights show the rice's own password prompt (Quickshell
is the polkit agent).

Sharing the screen (Discord Go Live, a browser, OBS) opens the rice's picker
(`rice-sharepick`, set in `hypr/xdph.conf`): live thumbnails of each monitor,
window and workspace, or a region you draw. Enter shares, Esc cancels; keep
"remember this choice" ticked so Discord asks only once per Go Live.

## Quick panel

SUPER+X, or click the bar's centre. Tabs: Dashboard, Media, System, Deck and Theme.

- **Music:** the bar's music box (click: mini player; middle click: play /
  pause) and the Media tab show whatever plays, from any app; a video without a
  title shows its file name. With nothing playing they show the default music
  app's last track (Settings > Default apps > music), and play resumes it, even
  with the app closed: it starts hidden on SUPER+M's workspace ("Starting
  TIDAL…") and carries on. Shuffle and repeat are dim when off and have a dot
  when on; repeat goes off, all, one ("1"). The Media tab's source row picks
  the player when several are open. `qs -c rice ipc call music playPause` does
  the same as the play button, for a key.

- **Deck:** twelve buttons (screenshot, record, colour picker, terminal, files,
  browser, mute mic, game mode, clipboard, emoji, calculator, stay awake). Each
  runs its line from `~/.config/rice/deck.conf`; install.sh copies
  `rice/deck.conf` there once, then never touches it. Toggles light up from a
  `key?:` check line (exit 0 = on). Game mode turns off animations and blur
  until pressed again or logout; stay awake stops hypridle.
- **Theme:** the current wallpaper with previous / next arrows, the palette, the
  presets as tiles, and the panel dim and graph strength sliders. The rest is in
  Settings.

## Notifications and bar pop-ups

Quickshell is the notification daemon. If mako is installed, remove it
(`sudo pacman -Rns mako`): it can grab notifications before Quickshell starts.

- **Pop-ups** stack in the bottom left corner, newest at the bottom, at most
  three plus "+N more", all the same size (longer text ends in "…"; the centre
  has all of it). The line along the bottom is the time left and pauses while
  you point at one. Critical ones stay until dismissed. Settings > Panels >
  notifications picks a wallpaper tint or neutral.
- **A new song** shows when you hear it: its title, artist, cover, seek bar
  and notification change together, in the bar and every pop-up, at the moment
  its sound starts. A player names its next song a little before or after it
  plays, so the shell listens to the player's own sound (`scripts/rice-heard`,
  only while music plays). Skipping fast, only the song that ends up playing
  shows.
- **Music notifications** (a new track) wait until you stop skipping, then
  only the last one shows, in place of the previous track's, in the pop-ups and
  the centre.
- **Notification centre:** click the clock. It has the date, a month calendar
  with week numbers, focus mode (no pop-ups; critical ones still show) and the
  history, each with its whole message, with dismiss and clear all. The clock counts what came in since you
  last opened it. `qs -c rice ipc call notifs toggleDnd` and
  `... notifs clear` do the same from scripts.
- **Bar pop-ups:** the sound, Bluetooth and Wi-Fi icons open small pop-ups on
  click (volume and output, openTHX on / off; devices; networks), each with
  "more settings". Right click still mutes or turns off; scroll on sound
  changes the volume.

While a special workspace shows (SUPER+M / C), the workspace numbers turn into
its icons.

## Settings

SUPER+S opens settings: theme, bar, windows, panels, lock screen, graphs,
shortcuts, sound, Wi-Fi, wired, VPN, Bluetooth, monitors, night light, power,
default apps and file types.

- **Default apps and File types** are two pages, so the two are not mixed up.
  Default apps is the apps you use: browser (links), file manager (folders),
  terminal (SUPER+T), music (TIDAL or Spotify: SUPER+M, the bar's music box)
  and chat. File types is which app opens each kind of file: images, videos,
  music files (.mp3, .flac…) and text, each listing only the installed apps
  that can open it.

- **Where they are saved:** look options in `~/.config/rice/prefs.json`;
  display, night light, power and lock options in
  `~/.config/hypr/rice-monitors.lua`, `rice-night.conf`, `rice-idle.conf` and
  `rice-lock.conf`, which hyprland.lua, hyprsunset, hypridle and hyprlock read.
  Monitor changes revert after 15 s unless kept.
- **Defaults:** each look option shows ✓ when it is at its default. Otherwise
  ↺ puts it back and ☆ makes the current value your default (saved in
  `~/.config/rice/defaults.json`). "reset ‹page›" under a page and "reset all"
  in the side menu go back to your defaults; "factory reset" forgets them and
  goes back to the rice's own look.
- **Noise suppression** (Sound > Input) runs an rnnoise filter as its own user
  service (`rice-noise on|off`, `rice-rnnoise.service`) and makes "Noise
  suppressed mic" the input. PipeWire is never restarted, so Bluetooth
  headphones keep their music profile.
- **Hide and off** (Sound > Output and Input): point at a device to hide it from
  the lists, or to switch a sound card (jack, HDMI, USB) off entirely. Both are
  undone from the "hidden and off" box; kept in `~/.config/rice/audio.json`.

Two settings need a one-time system change that install.sh does not make:

- **Power button** (Settings > Power: power menu, shut down, sleep or nothing).
  Hyprland handles the key, so logind must leave it alone:

  ```sh
  sudo mkdir -p /etc/systemd/logind.conf.d
  printf '[Login]\nHandlePowerKey=ignore\n' | sudo tee /etc/systemd/logind.conf.d/rice-power-key.conf
  sudo systemctl kill -s HUP systemd-logind
  ```

- **External monitor brightness** (DDC/CI) needs the `i2c-dev` module and your
  user in the `i2c` group.

## Lock screen

SUPER+L, the idle timer and sleep lock with hyprlock (`hypr/hyprlock.conf`):

- **Middle:** the wallpaper blurred behind the preset's symbol, the weekday, a
  big 12-hour clock, the date and a square password field. The hint under the
  field turns into a warning when caps lock is on.
- **Corners:** a greeting (top left); network, volume and the sound device (top
  right); now playing with the cover in the music style (vinyl, disc or poster)
  and clickable ⏮ ⏯ ⏭ (bottom left); a system card with uptime, cpu, memory,
  temperature and disk (bottom right). The live parts come from
  `scripts/rice-lockinfo`.

Settings > Lock screen switches each part on or off and picks the day and date
style; "lock now" tries it.

A wrong password is rejected at once: install.sh replaces hyprlock's PAM file
with `pam/hyprlock`, which skips the usual ~2 s wait (the login screen gets the
same, see [What it changes on the system](#what-it-changes-on-the-system)).
Three wrong passwords in a row still lock the account for 10 minutes;
`faillock --reset` from a text console clears that.

If hyprlock ever crashes, the screen stays locked. Switch to a text console
(Ctrl+Alt+F2), log in and run:

```sh
hyprctl --instance 0 eval 'hl.config({ misc = { allow_session_lock_restore = true } })'
hyprctl --instance 0 dispatch 'hl.dsp.exec_cmd("hyprlock")'
```

then unlock and turn the option off again (or log out and back in). It stays
off normally because, while on, any program could replace a running lock.

## Boot and login screens

The GRUB menu, the Plymouth splash (with the disk password prompt, if the disk
is encrypted) and the SDDM login screen are drawn from the current wallpaper:
its blurred backdrop, the preset symbol and the palette. **There is nothing to
run:** install.sh sets them up, and they follow every wallpaper or preset change
by themselves.

### How they stay in sync

install.sh enables `rice-boot-sync.path`, a root systemd unit that reruns
`boot-theme` a few seconds after the wallpaper or symbol changes.

- **Only when needed:** nothing is rewritten when the result is unchanged (a
  login restoring the same wallpaper costs nothing), and there is at most one
  install a minute.
- **Low priority:** the splash's initramfs rebuild runs in the background.
- **Safe:** root never opens your files. The images are drawn as your user, and
  root checks them (plain PNGs of the expected sizes, `#rrggbb` colours) before
  writing the themes.
- **Watch it:** `journalctl -u rice-boot-sync`.

To redraw at once, for example after a grub upgrade, run `sudo boot-theme`.

### What it changes on the system

- **GRUB:** in `/etc/default/grub` it sets `GRUB_THEME`, `GRUB_GFXMODE` and the
  quiet kernel options (`quiet splash loglevel=3 rd.udev.log_level=3
  systemd.show_status=auto vt.global_cursor_default=0`), keeping the original as
  `grub.rice-backup`. It also removes the "Loading Linux" / "Loading initial
  ramdisk" lines from `/etc/grub.d/10_linux` (original kept as
  `10_linux.rice-backup`), so the screen goes straight from the menu to the
  splash. A grub upgrade brings those lines back until the next sync.
- **Plymouth:** install.sh installs `plymouth` and adds its hook right after
  `systemd` or `udev` in `/etc/mkinitcpio.conf` (original kept as
  `mkinitcpio.conf.rice-backup`). If HOOKS is set in `/etc/mkinitcpio.conf.d/`
  instead, it leaves it and tells you to add the hook there. The quiet GRUB
  steps wait until the hook is in place, so the screen is never blank between
  the menu and the login.
- **Passwords on the lock and login screens:** install.sh installs `pam/hyprlock`
  and `pam/sddm` as `/etc/pam.d/hyprlock` and `/etc/pam.d/sddm` (originals kept
  as `hyprlock.rice-backup` and `sddm.rice-backup`). They are the stock chains
  with `nodelay`, so a wrong password is rejected at once instead of after
  ~2 s; sudo and polkit keep the delay. If an update to `/etc/pam.d/system-auth`
  matters to you, compare it with `pam/sddm`, which copies its auth lines.
- **systemd-boot** instead of GRUB: the login screen and the splash theme are
  installed, but the boot menu stays plain, and the splash only shows once you
  add `quiet splash` to the boot entry's options yourself.

### The login screen

SDDM shows a twin of the lock screen (`/usr/share/sddm/themes/rice`, selected in
`/etc/sddm.conf.d/rice.conf`):

- **Middle:** the blurred wallpaper, symbol, weekday, clock, date and password
  field.
- **Corners:** a greeting with the user (top left, click to switch user), the
  Wi-Fi network (top right), the session (bottom left; Hyprland by default,
  click to switch), and sleep / restart / shut down icons (bottom right).

SDDM cannot read your home folder, so boot-theme copies in the backdrop, the
symbol and the colours. The network name comes from a NetworkManager dispatcher
script (`/etc/NetworkManager/dispatcher.d/90-rice-greeter`), which keeps it in
`/run/rice/net`.

install.sh enables SDDM, so it is the login screen from the next boot. If
another login manager is already enabled, it leaves it and tells you how to
switch.

## Files, drives and media

- **Dolphin** (SUPER+E) shows every drive in its sidebar. Pendrives, SD cards
  and external disks mount the moment they are plugged in (udiskie, with a
  notification) and leave when unplugged; internal disks are never touched.
- **Open / Save dialogs** in apps that ask the system for one (browsers,
  Electron and GTK apps) are KDE's, the same as Dolphin's: a Devices list in the
  sidebar follows pendrives and disks as they come and go, and mounts one with a
  click.
- **Formatting and partitions:** right-click a drive in Dolphin's sidebar →
  *Reformat or Edit with Partition Manager*, or any file or folder → *Drive* →
  *Manage or format this drive*. Partition Manager only changes a disk when you
  press Apply, and asks for your password first.
- **Videos** open in VLC, with every plugin, the GStreamer codecs, DVD and
  Blu-ray libraries, and hardware decoding on NVIDIA (NVDEC / VDPAU / VA-API),
  Intel and AMD. Encrypted Blu-rays also need a key file (`KEYDB.cfg`) of your own.
- **Photos** open in Gwenview: JPEG, PNG, WebP, GIF, SVG, TIFF, HEIC, AVIF,
  JPEG XL, camera RAW (Canon, Nikon, Sony, Fuji, DNG, ...), PSD, EXR, Krita and
  GIMP files. Dolphin shows thumbnails for all of them, and for videos and PDFs.
- Dolphin, Gwenview and Partition Manager follow the wallpaper's colours like
  the rest (on their next start).

## Extras

- `tty-clock -c -C 4 -b` for the big clock, `cava` for the visualiser.
- `btop` for a monitor in a text console or over SSH, themed like the sysmon.
- In Vesktop, pick one Discord theme in Settings > Themes (install.sh turns on
  the first); both follow the wallpaper:
  - "system24 (rice)": refact0r's tui-style system24 (labelled boxes).
  - "Themecord (rice)": danihek's Themecord, Discord tinted all over, round
    server icons.

  Both are pinned copies with every internet load taken out
  (`scripts/rice-discord-themes`; run it with `--latest` to update them).

## Layout

- `hypr/hyprland.lua`: compositor, gaps, blur, opacity, keys (Hyprland 0.57+
  reads only Lua)
- `hypr/hyprlock.conf`, `hypr/hypridle.conf`: lock screen and idle timeouts
- `hypr/xdph.conf`, `scripts/rice-sharepick`, `quickshell/sharepick.qml` (+
  `sharepick/`): screen sharing; the portal runs the picker, a Quickshell of its
  own (`qs -p`), and reads the choice it prints
- `hypr/hyprland-portals.conf`: which portal answers what; file pickers come
  from KDE's portal (`xdg-desktop-portal-kde`)
- `quickshell/`: bar, quick panel, OSD, shortcuts sheet, launcher, wallpaper
  picker, settings, system monitor (`sysmon/`) and password prompt; linked to
  `~/.config/quickshell/rice`, run as `qs -c rice`
- `wallust/`: palette settings and one template per app
- `presets/`: each preset's wallpapers and symbol
- `kitty/`, `rofi/`, `fastfetch/`, `btop/`, ...: app configs (colours come
  from wallust)
- `fontconfig/`: JetBrains Mono as the default sans, serif and monospace font
- `scripts/wall`: the wallpaper + re-theme command
- `scripts/palette-pick`: the palette from a wallpaper (`wall` and `boot-theme`
  use it). Red, green, yellow and magenta keep their meaning for errors and
  success, lightened until readable.
- `scripts/cursor-theme`: the "dart" cursor (XCursor and hyprcursor), links in
  the accent
- `scripts/boot-theme`: GRUB, Plymouth and SDDM themes from the wallpaper
- `scripts/rice-refresh`: brings the running desktop up to date after a pull or
  branch switch (run by `.githooks/`)
- `links.conf`, `scripts/rice-links`: where every file of the rice goes; install.sh
  and every update link from it (`rice-links apply`), CI and releases check it
  covers the repo (`rice-links check`)
- `scripts/rice-contrast`: checks that the apps themed from the wallpaper stay
  readable. Every template's text / background pairs are measured (WCAG 4.5:1
  for text, 3:1 for UI) on the current palette, every preset wallpaper and a
  sweep of every hue palette-pick can produce. Discord's two themes (system24
  and Themecord) are worked out through midnight's mapping, then laid over
  Discord's, Vesktop's and Vencord's own CSS to list the parts a theme made
  unreadable (white text on a light accent, say) and the colours it leaves at
  Discord's blue. `rice-contrast --live` checks what Discord shows right now;
  it needs Vesktop started by you with `--remote-debugging-port=9222` and never
  restarts it
- `scripts/rice-discord-themes`: puts pinned copies of system24 (+ midnight)
  and Themecord into `wallust/templates/system24.css` and `themecord.css`,
  between the rice's header and palette block, with every remote font, image
  and import taken out (it refuses to write one if anything remote is left)
- `scripts/rice-mime`: makes an app the default for every format of a kind
  (install.sh and Settings > Default apps / File types use it)
- `scripts/rice-drive`, `dolphin/servicemenus/`: Dolphin's right-click Drive menu
- `udiskie/`: pendrive automount (config and user service)
- `hypr/plugins/`, `scripts/rice-hypr-plugins`: Hyprland plugins, built at
  login against the running Hyprland (rebuilt by themselves after a Hyprland
  update) and loaded before Brave starts. `toplevel-drag` adds the Wayland
  protocol browsers drag tabs with: a tab pulled out of Brave rides on the
  pointer and drops back into any window's tab strip, as on KDE, instead of
  splitting off into a window that tiled away (and could get stuck).
  `rice-hypr-plugins status` says what is built and loaded
- `scripts/rice-barwatch`: the bar's safety net, started at login. The shell
  writes a heartbeat twice a second; the watchdog reads it every second (no
  programs started, ~no CPU). A crashed shell is back in about 2 s; one with no
  response for 2 s, or stalling for over 1 s 3 times in 2 minutes, is replaced
  (the heaviest normal action pauses it 44 ms); so is one that lags (8 hitches
  of 0.25 s in a minute), and one busy with nothing happening for 5 minutes.
  Never while the whole PC is loaded. A shell that keeps failing is not given
  up on: after 3 restarts in 15 minutes the next tries come 1, 2, 4, then every
  8 minutes apart, and at once when one of its files changes. The watchdog
  starts itself again if it stops, and nothing it asks of another program can
  hold it up. Every stall, restart and a minute-by-minute history:
  `~/.cache/rice/barwatch/`
- `scripts/rice-heard`: tells the shell when the music player's sound starts
  and stops (it taps the player's own stream, never the microphone), so a new
  song is shown as it is heard
- `scripts/rice-qs-rebuild`: rebuilds Quickshell for the installed Qt;
  `pacman/rice-quickshell.hook` checks it after Qt updates
- `sddm/`: the login screen theme
- `systemd/`: the unit that keeps the boot screens in sync
- `networkmanager/`: the login screen's network name
- `rice/deck.conf`: default commands for the quick panel's deck buttons
- `packages/`: what install.sh installs, core packages and the optional apps
- `.github/workflows/lint.yml`: shellcheck, ruff and qmllint on every push
- `VERSION`, `CHANGELOG.md`: the release and its notes; `scripts/rice-release`
  cuts one and `.github/workflows/release.yml` publishes it (see Releasing)

## Releasing

For the maintainer. Versions are [Semantic Versioning](https://semver.org):
MAJOR when updating needs users to do something by hand, MINOR for new
features, PATCH for fixes. `VERSION` holds the current one.

Write commits as `feat: ...`, `fix: ...`, `perf: ...` (a `!` after the type,
`feat!: ...`, marks one that needs action on updating). Notes worth more than a
commit subject can go under `## [Unreleased]` in `CHANGELOG.md` as you go.
Then, on a clean `main`:

```sh
scripts/rice-release --dry-run   # the next version and its notes
scripts/rice-release             # or: patch | minor | major | X.Y.Z
```

It picks the version from the commits (breaking: major, a feat: minor, else
patch), takes the Unreleased notes or drafts them from the commits, opens them
in `$EDITOR`, then sets `VERSION`, commits `release: vX.Y.Z`, tags it and,
after you confirm, pushes both. The tag makes the GitHub Release page with the
same notes (`.github/workflows/release.yml`, which refuses a tag that `VERSION`
or `CHANGELOG.md` don't match).

### Before a push: rice-check

The repo is public, `personal/` included, and whatever is pushed stays in its
history. `rice-check` (run by the pre-push hook in `.githooks/`, by
`rice-release` with `--strict`, and in CI with `--ci`) looks at both parts,
`--global` (what everyone gets) and `--personal` (`personal/`), or both by
default:

- **Left behind:** changes not committed, files not added, commits not pushed,
  stashes; settings changed on this machine but not saved in `personal/`; a
  config an app replaced its link with a copy of (edits there never reach the
  repo).
- **In the wrong place:** a `/home/<you>/` path or this PC's hardware in a
  global file, a `personal:` commit that changes global files (the release
  leaves it out of the notes), a commit mixing both, a file in `personal/`
  nothing restores.
- **Leaked:** private keys, tokens and API keys, passwords, credential files,
  e-mail addresses, MAC addresses, public IP addresses, and this machine's own
  names, read here and never written down: host name, Wi-Fi networks,
  Bluetooth devices, network cards, your git e-mail and real name, and the
  words in `~/.config/rice/private-words` (a street, a phone number, ...).
  In every file, in the commits about to be pushed (a secret added and
  removed again is still in them) and, with `--history`, in every commit.

Values are shown masked. A leak stops the push; something left behind is only
shown, except at a release. Exceptions for public values go in
`.rice-check-allow`; for this machine's own names, in
`~/.config/rice/check-allow` (never committed).

## License

Code: GPL-3.0 (`LICENSE`). Wallpapers and preset symbols belong to their
artists and rights holders; sources are in `CREDITS.md`.
