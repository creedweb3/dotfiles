# Changelog

Every release of the rice, newest first. Each one is also a
[GitHub Release](https://github.com/creedweb3/dotfiles/releases) with the same notes.

Versions follow [Semantic Versioning](https://semver.org): **MAJOR** when updating needs you to
do something by hand, **MINOR** for new features, **PATCH** for fixes. The installed version is
in Settings > About. To update, `git pull` in your clone (see [Updating](README.md#updating)).

## [Unreleased]

## [1.16.0] - 2027-01-01

### Added

- A projector or TV plugged in shows the whole desktop, a copy of the main screen, instead of
  opening as a separate empty screen. The main screen is a laptop's built-in one, else a DisplayPort
  screen, else an HDMI one. Settings > Display > Monitor > place has a new "mirror" choice (the
  default); left, right, above or below give that screen its own space again.
- Video stays smooth on a mirrored screen: while one is on, the main screen moves to a rate that is
  a whole multiple of the mirror's (144 Hz -> 120 Hz for a 60 Hz projector) and goes back after
  unplugging (`scripts/rice-mirror-hz`).

## [1.15.3] - 2026-12-30

### Fixed

- The launcher lists only apps people use. Hidden: blueman's "Bluetooth Adapters" (easy to open by
  mistake, a bare dialog with no close button), Qt's developer tools, webcam test tools, lstopo,
  rofi, Qt6 Settings, and Advanced Network Configuration and KDE Partition Manager (the shell opens
  these two from Settings > Wi-Fi/VPN and from a drive). A search still finds them, under "hidden",
  and ctrl h (or "hidden" in the key hints) lists them all.
- Quickshell's own plain "Config reloaded" box no longer pops up after a shell file changes (a failed
  reload still shows its error).

## [1.15.2] - 2026-12-26

### Fixed

- Dragging a tab out of Brave works as on KDE: the tab's window rides on the pointer, and dropping
  it on any Brave window's tab strip puts it back there. Before, a tab moved a little past the top
  of the vertical tab list split off into a new window that tiled away from the pointer, could not
  be dropped back, and the drag could freeze Brave until a click or Esc. Hyprland lacks the protocol
  browsers use for this (xdg-toplevel-drag); the rice adds it as a Hyprland plugin
  (`hypr/plugins/toplevel-drag`), built at login for the Hyprland you run.

## [1.15.1] - 2026-12-25

### Changed

- `rice-snapshot` saves openTHX's EQ profiles only, no longer which mode each app plays in
  (spatial, stereo...): an install restores your EQ, and each app's mode stays as set on that PC.

## [1.15.0] - 2026-12-25

### Added

- Archives open in Ark: double-click a .zip, .7z, .rar, .tar.gz or .iso to see and extract it, and
  Dolphin's right-click menu has "Extract here" and "Compress". 7-Zip (now installed with the rice,
  no longer in the optional apps menu) and unrar are what Ark reads .7z and .rar with. Pick another
  archive app in Settings > Default apps > archives.

### Fixed

- `rice-snapshot` now saves your default apps for text files and archives too.

## [1.14.0] - 2026-12-21

### Added

- Text files open in VS Code: double-clicking a .txt, .json, .yaml, .md, .log or script file did
  nothing, because no text editor was installed. VS Code is now installed with the rice and set for
  all of them; pick another editor in Settings > Default apps > text files. It is no longer in the optional
  apps menu.

### Changed

- Settings > Default apps > text files now sets every common text format (JSON, YAML, XML, TOML,
  CSV, Markdown, logs, scripts), not only plain .txt.

## [1.13.1] - 2026-12-19

### Fixed

- The bar's Wi-Fi signal bars could keep their default after the shell reloaded ("Unable to assign
  [undefined] to int" in its log): read while NetworkManager's network was still being set up, the
  strength wasn't there yet. They are now always 0 to 3.

## [1.13.0] - 2026-12-19

### Added

- Free up memory: the broom button in the quick panel's memory card and memory view clears idle
  leftovers (below; files in /tmp untouched for 6 hours, test browsers left running 10 minutes),
  then compresses what apps aren't using into zram at once (hidden apps whole, the coldest quarter
  of the rest, less from what is on screen or playing), and says beside it how much RAM came back,
  or that the compressed swap is full and what fills it. `rice-trim --now` does the same.
- rice-trim also clears idle leftovers as it runs: your files in /tmp (kept in RAM) of 1 MB or more
  that nobody touched for a day and no program has open, and test browsers (headless and
  remote-controlled, as Playwright or a test script starts them) whose program is gone, after
  30 idle minutes. Here, 4 GB of test videos and a test Firefox had sat in RAM for days.
- Files in /tmp (kept in RAM) that nobody touched for 3 days are cleared at the daily clean-up;
  systemd's default waits 10 days. Run `install.sh --yes` to add it.

### Fixed

- rice-trim no longer compresses memory that doesn't compress (videos and other already
  compressed files in /tmp, media buffers): it measures each round in zram and leaves such an app
  alone for an hour. 3.6 GB of zram here held such pages at full size, saving nothing.
  `rice-trim --status` now shows how much of zram didn't compress and what /tmp holds.
- The terminal, files and browser opened with SUPER+T, SUPER+E and SUPER+B now start in a cgroup of
  their own, as the launcher's apps do, so rice-trim can compress what they don't use. A Brave opened
  with SUPER+B kept 1.2 GB of tabs out of its reach.
- An update that changed the idle and lock timers stopped hypridle and didn't start it again
  (the old `hyprctl dispatch exec` form, which the Lua config no longer takes), so the screen
  didn't lock by itself until the next login.

## [1.12.0] - 2026-12-18

### Added

- Discord's panels are spaced like the windows: gaps_out from the edge of Discord's window,
  2 x gaps_in between panels and a border_size outline, in screen pixels at any Discord zoom.
  They follow Settings > Windows as it changes (`rice-discord-spacing`, run by `wall` and the
  shell). The empty 32px title bar above the panels is gone.

### Changed

- Themecord (rice) has square corners like the windows; avatars and server icons stay round.

### Fixed

- Discord still showed other people's colours on a quiet palette: role colours on names and
  replies, gradient and styled names, role mentions, plain-colour profile banners and Nitro
  profile themes. They now take the desktop's accent (and change with it), and nameplates are
  shown in grey.

- The bar and the media pop-ups showed a VLC video nobody was watching instead of the music
  playing. A VLC that freezes while quitting closes its window but keeps running and keeps
  saying "Playing" its last video, its clock stuck at the end. A player still "Playing" past the
  end of its track is now skipped within 10 s, and a frozen VLC with no window left is shut down.

## [1.11.3] - 2026-12-13

### Fixed

- Sysmon and the quick panel's System tab: network speeds read "0.0 MB/s" for ordinary traffic,
  and the graphs stretched a few KB/s of background noise to full height, as tall as a real
  download. Rates below 1 MB/s are now shown in KB/s (`23 KB/s`, `49.3 MB/s`), and the network
  and disk graphs scale to at least 1 MB/s. The sysmon's disk read / write line does the same.

## [1.11.2] - 2026-12-08

### Fixed

- Screenshots show what was on screen when you pressed the key. An area shot (SUPER+SHIFT+S, the
  deck's button, the launcher) lost anything that closes when it loses focus, such as a browser's
  extension popup, a menu or a tooltip, because the area picker took focus first. The screen is
  now captured at the key press and frozen while you pick (`rice-shot`). Both area and
  whole-screen shots include the mouse cursor.

## [1.11.1] - 2026-12-07

### Fixed

- Quick panel, System tab: the swap value ran over its "swap" label in the Memory card. A value
  too wide for its row now shows a shorter form on the same line (`2.0 / 8.0 · 0.6 in RAM`; the
  full one is in the memory view), so the cards keep their size. The footer's kernel text and
  long card titles (a long Wi-Fi name) are shortened with … instead of running into their
  neighbours or past the card's edge.

## [1.11.0] - 2026-12-07

### Added

- Clipboard (launcher `;`): reorder pins. With a pin picked, `ctrl ↑↓` (or `ctrl ←→`) moves it
  one place among that side's pins, and the order is kept. The pinned band says so while a pin
  is picked.

### Fixed

- Clipboard: unpinning did nothing. The pin stayed, but its saved copy was deleted, so pasting it
  could fail. Unpinning (the pin button or `ctrl p`) now works, and the entry goes back to the
  history, put back into cliphist if it had been dropped from there. A text pin that lost its
  saved copy is pasted, and unpinned, from the text it keeps.
- Clipboard: a pinned entry shows a solid pin; on other entries the pin hint is an outline. The
  key hint says "unpin" on a pin.
- Clipboard: the text and image columns no longer change width. A key-hint line longer than the
  launcher widened its whole layout past the card's edge (in the side look it always did), and
  the split followed each side's contents. The hints now stop at the card's edge, the split is
  fixed, and the divider is one crisp screen pixel at any scale.

## [1.10.0] - 2026-12-07

### Added

- `rice-check` before every push, release and CI run: nothing left behind (changes not committed
  or pushed, personal settings not saved, a config an app replaced its link with), nothing in the
  wrong place (a `personal:` commit changing global files, this PC's paths or hardware in a global
  file), and nothing leaked, in the global part or in `personal/` (both are public): keys,
  tokens, passwords, credential files, e-mail, MAC and public IP addresses, and this machine's
  own host name, Wi-Fi networks and Bluetooth devices, which it reads locally and never writes
  down. Values are shown masked. See "Before a push" in the README.
- `rice-snapshot --check` says what changed on this machine since `personal/` was last saved,
  without saving; the snapshot also keeps your own defaults from Settings' "make default", and
  `./install.sh --personal` puts them back.

### Fixed

- Bluetooth could stay off for good, the panel saying "no bluetooth adapter found": blueman's
  PowerManager and KillSwitch plugins switched it off (an rfkill block) whenever blueman started
  before the adapter was ready, and systemd-rfkill put that block back on every boot. Both
  plugins are off now (install.sh, and the update for older installs, keeping blueman's other
  plugin choices), and "on" in the Bluetooth panel or the bar lifts a block first.
- `--personal`: Linux's own Bluetooth address (dual boot) is set even when the adapter is
  blocked at that moment.
- The lock screen mockups in `docs/` showed a real Wi-Fi network's name; it is a placeholder now.

## [1.9.0] - 2026-12-05

### Added

- Running out of memory no longer freezes the desktop: earlyoom ends the process using the most
  memory (usually one browser tab) once RAM and swap are both almost full, long before the kernel
  would. The swap in compressed RAM (zram) is now set up by the rice instead of relying on the
  Arch installer's choice. Run `./install.sh --yes` once to set up the system parts (earlyoom,
  zram, its tuning and huge pages, below; the update reminds you), then log in again.
- Apps kept loaded in the background (Brave, the music app, chat) take about a third of the RAM:
  after 2 minutes out of sight, `rice-trim` compresses their idle memory into zram (on this PC,
  1.3 GB into 0.37 GB). They still open at once: shown again, chat settled in the same ~190 ms
  fade compressed (bringing back up to 0.24 GB) as not. Nothing is compressed while an app is on
  screen, playing music or in a call. Every other app (the shell, a browser in use, anything you
  have open) has its cold memory compressed a little at a time, and is left alone for 10 minutes
  as soon as it starts reading that memory back, so what you use stays in RAM. `rice-trim
  --status` shows what it did. The swap in RAM grows to 8 GiB (from the next boot) and is tuned to
  take idle program memory before dropping cached files, so hard-drive launches stay fast. Apps
  started by the launcher, the shell and the preloads now run in a cgroup of their own, which this
  needs: the update starts rice-trim, and logging in again puts every app where it can reach it.
- Huge pages (2 MB blocks of memory) only go to programs that ask for them, as on Ubuntu and
  Debian: with Arch's "always", 920 MB sat in them after a day, held whole even where a program
  used part of a block.
- The system monitor and the quick panel show what the swap in RAM really costs ("· 0.5 GiB of
  RAM, compressed") next to how much it holds.

### Changed

- The bar's watchdog counts the shell's memory compressed in zram too, in its history and in its
  1500 MB limit, so compressing the shell can't hide a leak from it.

### Fixed

- Chat jumped when it came back after SUPER+Q: for about 120 ms Discord drew everything squeezed
  into the left half of its window. Closing only hides Vesktop to the tray, and a hidden window
  shown again first lays out at Vesktop's minimum width (940 px, half the tile). SUPER+Q on the chat
  window now hides the chat workspace instead, as SUPER+C does, so it comes back whole and at once.
  Pop-outs and every other window close as before.
- The spacing watcher (`rice-gapcheck --watch`) kept a full-screen screenshot in `/tmp` for every
  failed check and never removed them (here: 298 files, 288 MB of RAM, as `/tmp` lives in RAM).
  It now keeps only the last one per check, as `/tmp/gapcheck-<name>-last.png`.

## [1.8.2] - 2026-12-04

### Fixed

- `--personal`: a link opened from another app (a chat app, a terminal) did not open in your
  default Brave profile but in a new, empty one. A profile's folder has a space in its name
  ("Profile 1"), the flag was written with quotes into Brave's menu entry, and `xdg-open`, which
  opens links on Hyprland, splits that line on spaces and ignores quotes: Brave was told to use
  a profile called `"Profile` and made it. The menu entry now runs a small launcher
  (`~/.local/bin/brave-default`) with no space or quote in it, and the flag is also in
  `~/.config/brave-flags.conf`, so an app that runs `brave <link>` itself lands in your default
  profile too. The entries per profile ("Brave - Deep", ...) still open their own, and the
  special workspace's browser (SUPER+SHIFT+B) keeps its own profile. To get the fix, run
  `personal/brave/brave-default-profile` once (or `./install.sh --personal`); the profile Brave
  made by mistake can be removed from its profile menu.

## [1.8.1] - 2026-12-04

### Fixed

- With openTHX on, a new song showed in the bar and the pop-ups 0.1 to 0.2 s before it was
  heard: `rice-heard` listened to the player's own stream, and openTHX holds a sound that long
  before it leaves the PC. It now also listens at the output device the sound ends up at
  (found by following the player's links), and says a song is heard when it comes out there.
  Where the device cannot tell (none linked, muted, or another app's sound already on it), the
  player's stream decides, as before.

## [1.8.0] - 2026-12-04

### Added

- A new song shows when you hear it. A music player names its next song before or after that
  song plays (TIDAL on a skip: up to 1.4 s before; at the end of a song: up to 0.6 s after), so
  the bar and the pop-ups changed ahead of the music or behind it. The shell now listens to the
  player's own sound (`scripts/rice-heard`: a small program of its own that runs only while
  music plays, and taps the player's stream, never the microphone) and shows a named song the
  moment its sound starts. Skipping fast, only the song that ends up playing shows. The delay
  of the output is added (what PipeWire reports for it: about 0.2 s for a Bluetooth speaker), so
  the change comes when you hear the song, not when it leaves the PC. Without the helper, or
  with nothing to listen to, a song shows when its cover is in, as before.
- New ipc: `panel player` opens (or closes) the mini player under the music box, as a click on
  the box does.

### Fixed

- The selected place in KDE file pickers (and Dolphin's sidebar) is readable when the window isn't
  focused. KDE draws that row in plain text colour, and on a grey wallpaper the selection fill
  was the same colour as the text. An unfocused selection is now a dim fill. `rice-contrast`
  checks this pair too: it missed it before.
- Discord's right-click menus, tooltips and pop-ups are nearly solid again (10% see-through). Both
  themes only filled them in when their own blur was on, which the rice turns off (Hyprland
  blurs instead), so the list behind showed through.
- Qt and KDE apps' text is bigger (12 pt, was 10). Existing installs get it on the next
  `install.sh`, or by setting it in qt6ct.
- File pickers have room to breathe: they open as a large floating window in the middle of the
  screen (60% x 70%), the Places sidebar keeps its icons at 32 px instead of shrinking them to
  fit (the disk bars ran over the names), and the sidebar is wide enough for its longest names.
- At a new song everything changes in one moment, in the bar, every pop-up and the music
  notification: title, artist, cover, the seek bar's length and position, and the notification.
  The bar no longer changes twice (TIDAL sends the artist up to a second before the title:
  "old title - new artist", then the song), the disc no longer goes blank while the cover
  loads, and the cover is in sooner (fetched in 0.2 s; it took 0.5 s).
- TIDAL's notification pairing the old title with the new artists is no longer shown, nor the
  same song's notification twice.
- The mini player and the Media tab keep their seek bar through a song change, so they no longer
  shrink and grow; a new title in the bar scrolls from its first letter, and a moment's pause
  between songs no longer snaps the title back.
- The mini player stays under the music box, exactly as wide and in line with it: it was placed
  once, as it opened, so when the box then moved (the clock beside it widens by its unread badge
  when a notification comes; the outer gap moves the whole bar) it was left wider than the box
  or out of line with it; and it sat 1px to the right of the box at 125%.
- The music box no longer jumps left and back at every song: the clock's unread badge went away
  for a moment as the music app replaced its notification, narrowing the clock beside it.
- The vinyl's texture is drawn when the panel first opens (it was asked for before its worker
  had started).
- The bar's watchdog (`rice-barwatch`) no longer gives up on a shell that keeps crashing: after
  3 restarts in 15 minutes it left the bar gone until you restarted it by hand (and forgot one
  was wanted at all). Now the next tries come 1, 2, 4, then every 8 minutes apart, and at once
  when one of the shell's files changes. It also can no longer be held up by another program
  (a frozen music app left it waiting for minutes; a notification about a frozen shell waited
  on that shell), starts itself again if it stops on an error, starts a shell that never came
  up at login or runs without a heartbeat, and quits with its session, so the next login's
  watchdog is not kept out.

## [1.7.0] - 2026-12-04

### Added

- `install.sh --personal` gives qBittorrent (`personal/qbittorrent/`) settings for the fastest
  downloads with no seeding: no speed, connection or queue limits, a torrent stops the moment it
  finishes, every torrent also gets a fresh list of working public trackers, and peers are found
  sooner. With ufw on, it opens qBittorrent's port (21480) and lets in the router's UPnP replies,
  so qBittorrent opens the port on the router by itself and peers can connect in.

### Fixed

- The media disc and vinyl no longer stop turning whenever the shell is busy for a moment: they
  turn on the render thread now.
- The bar's watchdog (`rice-barwatch`) also restarts a shell that lags: 8 hitches of 0.25 s or
  more within a minute, stuck 3 s in all. Before, only stalls of 1 s or more counted, so a
  stuttering launcher was left alone. Each minute's hitches go in its history. A heartbeat read
  while it was being written no longer counts old stalls again.

## [1.6.1] - 2026-12-04

### Fixed

- After updating to 1.6.0 and installing `xdg-desktop-portal-kde`, file pickers stayed GTK's
  until you logged out, since the portal picks its backends only when it starts. The update now
  prints the restart line with the `pacman` one, and `./install.sh --yes` and the next pull restart
  a portal that started before KDE's arrived.

## [1.6.0] - 2026-12-04

### Added

- New Discord themes, in the wallpaper's colours: "system24 (rice)", refact0r's tui-style
  system24 with its labelled boxes (now the default), and "Themecord (rice)", danihek's Themecord
  that tints all of Discord, with round server icons. They replace the old "wallust" Discord theme;
  the update switches you to system24 (or tells you how, if Discord was open). Both are pinned
  copies with every internet load taken out (fonts, images, the theme fetching itself), so nothing
  changes under you, and Discord's own Nitro colour themes no longer tint them.
  `rice-discord-themes --latest` updates them, and refuses if anything remote is left.
- `rice-contrast` finds hard-to-read colours in the apps themed from the wallpaper before you
  run into them. It measures each template's text against its background on the current palette,
  every preset wallpaper and every hue a wallpaper can give. For Discord's themes (system24 and
  Themecord) it also reads Discord's own styles and lists the spots a theme made unreadable, like
  white text on a light accent.
  `rice-contrast --live` checks what Discord shows on screen; you start Vesktop for it yourself.
- Screen sharing (Discord Go Live, a browser, OBS) opens the rice's own picker in place of the
  stock list of names. It shows a live thumbnail of each monitor, window and workspace, plus a
  region you draw. Click to pick, double click or Enter to share, Esc to cancel. "Remember this
  choice" starts ticked, so Discord's second ask for the same Go Live doesn't open it again.
- The launcher's clipboard (`;`, SUPER+V) is split into text on the left and images on the
  right. Enter pastes into the window you were in (CTRL+SHIFT+V in terminals), SHIFT+Enter only
  copies. CTRL+P or the pin button pins an entry to a band on top, kept apart from the history so
  clearing never loses it. Del deletes an entry; "clear all" (or SHIFT+Del) asks once, then wipes
  the history. Links copied from Firefox show, paste and pin as the plain link.
- Open / Save dialogs (browsers, Electron and GTK apps) are now KDE's, like Dolphin's: a Devices
  list in the sidebar shows pendrives and disks the moment they are plugged in and mounts one with
  a click. It needs the new `xdg-desktop-portal-kde` package; the update prints the `pacman` line.
- `install.sh --personal` sets up `personal/qbittorrent/` when it is there: the Rice Mono theme,
  a launcher with the drive-aware file picker, and a fully opaque window.

### Fixed

- Discord no longer looks washed out, as if under a faint white sheet, over a bright wallpaper:
  chat apps (Discord, Telegram) are now fully opaque instead of 95%.
- KDE apps (Dolphin): red, yellow and green text in a selected row was hard to read on the
  accent fill. It is now dark, like the rest of the selected row's text.
- The cursor was hard to find over white web pages and documents, since it is see-through white
  with no border. Every cursor shape now has a thin dark edge. It still looks the same on dark
  backgrounds and keeps the same size and hotspot.
- A launcher shortcut (SUPER+V, SUPER+., CTRL+ALT+Delete) pressed while its mode is showing closes
  the launcher again, as the launcher toggle does. "clear all" only shows with something to clear.
- The clock's notification badge kept counting up: music track notifications replacing each other,
  and ones closed by their app, still added to it, so it could show 6 with 1 in the centre. It now
  counts only the unread notifications still in the centre.
- The bar's music box briefly showed the old title with the new artist when TIDAL changed track.
  It now waits until both have arrived.
- The bar's stats hub disc has the same glass fill as the CPU and memory boxes.

## [1.5.2] - 2026-12-03

### Fixed

- Discord and Telegram were more see-through than other windows (their 0.96 opacity was multiplied
  by the global window opacity, about 0.87), so a bright wallpaper or window behind washed them
  out. They now sit at a fixed 0.97.

## [1.5.1] - 2026-12-03

### Fixed

- Discord (Vesktop): the selected resolution, frame rate and content type in the Go Live dialog
  were white text on a light background with some wallpapers; they now use the theme's dark text.
- `install.sh --personal`: Bluetooth no longer disappears when its own address is set while the
  adapter is blocked (rfkill). The adapter is unblocked for the change and blocked again after.

## [1.5.0] - 2026-12-03

### Added

- `install.sh --personal` adds a launcher entry per Brave profile ("Brave - Creed", "Brave - Deep",
  ...) from `personal/brave/brave-profile-entries`. Run it again after adding, renaming or deleting
  a profile.

## [1.4.1] - 2026-12-03

### Fixed

- Apps that keep secrets in the system keyring (Proton Authenticator's "Storage key issue",
  Brave's saved passwords) had none to use: `gnome-keyring` is now installed, and the login
  screen unlocks it with your password.

## [1.4.0] - 2026-12-03

### Added

- `~/.config/hypr/rice-personal.lua`: your own extra binds, loaded by `hypr/hyprland.lua` when it
  exists (a file returning `function(hl, rice)`); `install.sh --personal` copies
  `personal/hypr/rice-personal.lua` there.
- `install.sh --personal` installs `personal/brave-mega/` when it is there: a backup of the Brave
  profiles to `~/MEGA/Brave Profiles` every 3 hours, at logout and on SUPER+SHIFT+M. With no
  `~/MEGA` folder it does nothing.
- `install.sh --personal` makes Brave open on the profile named in `personal/brave/default-profile`
  (its menu entry, links from other apps and SUPER+B) and turns off the profile picker.

## [1.3.1] - 2026-12-03

### Removed

- `scripts/palette-guard` and `wireplumber/51-disable-unused-audio.conf`: left from the first
  version and used by nothing (the second switched off one PC's sound cards by hardware address;
  Settings > Sound does that now, saved in `personal/`).

## [1.3.0] - 2026-12-03

### Changed

- The update after a pull links the whole rice, not a hand-picked few: every config and command
  is in one list, `links.conf`, which install.sh and the update both apply (`rice-links apply`),
  so an update links exactly what a fresh install does and puts back any link that went missing
  (a file of yours in a link's place is moved to `~/.cache/rice/backup/` first). Every file in
  the repo has to be in that list, linked or skipped with the reason: CI and `rice-release`
  check it (`rice-links check`), so a new file can no longer be left out.

## [1.2.1] - 2026-12-03

### Fixed

- Updating to 1.2.0 with `git pull` left the volume and mute keys doing nothing: they run the new
  `rice-vol`, which only install.sh linked into `~/.local/bin`. Updates link it too now.

## [1.2.0] - 2026-12-03

### Added

- The bar recovers by itself (`rice-barwatch`, started at login and by updating). The shell
  writes a heartbeat twice a second and measures its own stalls; the watchdog checks it every
  second. A shell that crashed is back in about 2 seconds, one that cannot respond for 2 seconds
  is replaced (changing the wallpaper, opening Settings or the launcher pause it 44 ms at most),
  and so is one that keeps stalling (over a second, 3 times in 2 minutes: what made the launcher
  lag by seconds) or is busy with nothing happening for 5 minutes. A notification
  says why. Nothing counts while the whole PC is loaded (a game, a build), music, open pop-ups
  and the system monitor are allowed their CPU, and a shell that keeps failing is left alone
  after 3 restarts in 15 minutes. Every stall is logged and a stuck shell's log is kept, in
  `~/.cache/rice/barwatch/`, so the cause can be found.
- The shell starts once the monitors are set up, so its animations follow the screen's refresh
  rate (Qt reads it once; too early, it ran at 60 fps on a 144 Hz screen until a restart).

### Faster

- The bar while music plays: about 3% of a CPU core instead of 12%, looking the same. The
  music box's scrolling title and equaliser move on one timer, one screen pixel at a time
  (they redrew the bar 144 times a second for changes that show ~37 times), and stop while the
  bar is hidden. The quick panel's spinning disc and album art turn only while the panel is on
  screen, its closing animation included (closed, it kept redrawing the whole panel layer).

### Changed

- With nothing playing, the bar's music box, the mini player and the quick panel show the
  default music app's last track (Settings > Default apps > music), with its cover: not whichever
  app happened to be open, like an empty browser tab ("Brave is open") or a paused video. Only the
  music app's tracks are remembered. Play resumes it, even with the app closed: it starts hidden
  on its music workspace ("Starting TIDAL…" meanwhile) and carries on with that track (about 3 s
  for TIDAL). Middle click on the music box does the same, and `qs -c rice ipc call music
  playPause` for a key. While anything plays (music, a video, a browser tab) that is what shows.

- Settings: Default apps and File types are separate pages. Default apps is the apps you use
  (browser, file manager, terminal, music, chat); File types is which app opens images, videos,
  music files and text, with their extensions shown and only the apps that can open them listed
  (they were picked by desktop category, which offered Spotify for videos and missed VLC for
  audio). Music files are new: they open in VLC (install.sh, `--personal` and updates set it when
  nothing is chosen; `rice-mime audio`). The VLC look entries (F / G / My look) are for videos
  only.
- Settings > Default apps > music offers the streaming apps only (Spotify, TIDAL): mpd was
  listed too, but nothing installed it, so picking it left SUPER+M and the launcher's >music
  opening nothing (or another app). Music files are a separate choice (the files / audio
  defaults). A saved "mpd" falls back to TIDAL.

### Fixed

- Volume with openTHX: apps play straight into the openTHX engine, so the openTHX device's
  volume did nothing (0% still played). The bar, the sound pop-up, the OSD, the volume keys and
  the lock screen now set the volume and mute of the device the engine plays into (headphones,
  speakers), through the new `rice-vol`. Volume keys and scrolling on the sound box step 2%
  (was 5% / 1%).
- Media without a title (a video in VLC) said "nothing playing" while it played, and the bar's
  music box kept showing the last song. It is now named by its file name, without the release
  tags: "Show (2005) - S02E20 - Name (1080p BluRay x265).mkv" reads "Show (2005) - S02E20 -
  Name". `playerctld`, which repeats another player, is no longer listed (VLC showed twice in
  the source row).
- Music notifications no longer flood when skipping through tracks: each waits until the
  tracks settle (0.6 s without a new one), only the last shows, and it takes the place of the
  music app's previous one, as a toast and in the notification centre. Other notifications are
  shown as before.
- Notification toasts are all one size (a title-only one was half the height of one with
  buttons, so the stack jumped about): room for the title and two lines, or one line and the
  buttons; longer text ends in "…" and is in full in the notification centre.
- Shuffle and repeat show whether they are on in every palette (the on colour was the accent,
  the same as the text in a monochrome theme): off is dim, on has a dot under it, and repeat
  goes off -> all -> one (a small "1"), as the music app's own button does.
- The quick panel's disc stopped for a moment as the panel began to close (the panel counted as
  gone for an instant before its closing animation started), and at every new track: the vinyl
  record's texture took 20-50 ms to work out on the thread that turns the disc. It is now worked
  out in a background thread (panel/VinylTexture.js), leaving ~3 ms to copy it in.

## [1.1.0] - 2026-12-02

### Added

- `rice-snapshot` and `./install.sh --personal` keep VLC's picture settings (the changes from
  its defaults), the `vlc-profile` command with its "VLC · ..." Open With entries, and the
  default apps for folders, photos, videos and links.
- `./install.sh --personal` installs `personal/bluetooth/` when it is there: on a PC that
  dual-boots Windows, Linux gets its own Bluetooth address, so headphones and speakers keep a
  pairing for each system instead of one breaking the other.

### Fixed

- Sound from programs that only speak ALSA (some games, Wine, emulators) goes through PipeWire
  like everything else (`pipewire-alsa`), instead of fighting it for the sound card. Updating
  lists it under the new packages to install.

## [1.0.0] - 2026-12-01

The first versioned release: everything since the first public release on 17 November, made
ready to install from a blank PC and to keep up to date with a `git pull`.

### The rice

- Every colour from the wallpaper (SUPER+W or `wall <image>`): Hyprland, the Quickshell bar,
  quick panel, pop-ups, notifications, launcher, settings and system monitor; kitty, rofi,
  btop, cava, fastfetch, Dolphin, Gwenview, Partition Manager, Spotify (Spicetify), Discord
  (Vesktop), GTK and Qt apps, the cursor; the GRUB menu, Plymouth splash, login screen (SDDM)
  and lock screen (hyprlock).
- Ready to use from the first boot: Dolphin for files (SUPER+E), Brave (SUPER+B), VLC with
  every codec, Gwenview for photos, and pendrives that mount as they are plugged in.
- Presets (Naruto, Bleach, One Piece): wallpapers with a matching symbol on the bar, lock,
  login and boot screens. A preset's wallpaper brings its symbol.
- A guided installer (`install.sh`): optional apps, a starting preset, live progress, old
  configs backed up. `--personal` reinstalls your own machine from a snapshot
  (`rice-snapshot`, CTRL+SUPER+S).

### Added since the first public release

- Boot screens and the login screen follow the wallpaper; the login screen matches the lock
  screen. Plymouth splash, SDDM set up by the installer.
- hyprlock lock screen: clock, system card, network and sound, now playing, and the
  last-played track when nothing plays.
- Quickshell system monitor on SUPER+Esc (btop themed as a fallback).
- Settings: sound devices can be hidden or switched off, noise suppression without restarts,
  bar auto-hide, panel open motion, hover animations.
- openTHX integration: its own bar box and pop-up, output picker.
- Live theming: btop, cava, running Qt apps and GTK 3 apps re-colour the moment the
  wallpaper changes, with no restart; Dolphin, Gwenview and Partition Manager on their next
  start (a "Wallust" KDE colour scheme, and Partition Manager's bar in palette colours).
- Dolphin is the file manager (SUPER+E, the launcher's folder actions, the quick panel), in
  place of yazi: every drive in its sidebar, thumbnails for videos, photos, RAW and PDFs, and
  a full "Open with" list outside Plasma.
- Drives: pendrives, SD cards and external disks mount the moment they are plugged in and
  leave when unplugged, with a notification; internal disks are never touched (udiskie).
  Formatting and partitions in KDE Partition Manager, from Dolphin's sidebar or its
  right-click Drive menu; nothing changes until Apply.
- Media for everyone: VLC with all its plugins, the GStreamer codecs, DVD and Blu-ray
  libraries and hardware decoding (the VA-API driver for an NVIDIA or Intel GPU is picked
  for the PC); Gwenview with HEIC, AVIF, JPEG XL, camera RAW, PSD, EXR and more.
- Brave and VLC are installed by default, no longer optional apps (`--brave` still works
  and does nothing).
- Default apps: folders open in Dolphin, photos in Gwenview, videos in VLC and links in
  Brave, each for every format it reads (`rice-mime`); Settings > Default apps now changes
  all of a kind's formats at once.
- The bar keeps itself balanced: the music box mirrors the right side, shows the last-played
  track when nothing plays, and pop-ups line up with the bar's groups.
- Updating: a `git pull` applies itself. Commands are links into the repo, git hooks reload
  Hyprland, restart the bar and remake the colours for what changed, and anything needing
  sudo is spelled out (new pacman and AUR packages included). Parts added since an install
  (new commands, the Drive menu, automount, unset default apps) are set up as the pull
  arrives, and links to files that left the rice are removed.
- Quickshell is kept built for the installed Qt: the installer rebuilds it when Arch ships a
  Qt update first, and a pacman hook checks after every update (`rice-qs-rebuild`).
- The rice's commands are on bash's PATH.

### Fixed

- Bar: exact gaps and borders under any gap / border setting; the music box's icon no longer
  vanishes after a player quits; the cpu / mem boxes follow palette changes; the centre
  symbol fits inside its ring.
- An idle bar draws nothing (it used to redraw every frame); the pixel build that opens
  panels is drawn by a shader, with tiny squares.
- Lock and login: instant failure on a wrong password; the lock appears in one piece.
- Pop-ups close without flicker; notifications use the card's full width.
- Installer: visible sudo prompt and an ASCII spinner on the Linux console; packaged PAM
  files kept before replacing them; leftovers from older installs removed.
