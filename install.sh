#!/bin/bash
# Install the rice on Arch Linux: packages, configs (symlinked, old ones
# backed up), the `wall` command and a first theme from a wallpaper.
# Usage: ./install.sh [--apps=id,id,...] [--all-apps] [--personal] [--yes] [--demo] [wallpaper-image]
#   --apps     optional apps by id (see packages/apps.conf); in a terminal they are also offered in a menu
#              (--vesktop and --spicetify still work as short forms; --brave is accepted and does
#              nothing, Brave is installed by default now)
#   --yes      no menus or questions: install what the flags say
#   --demo     walk through the installer screens without installing or changing anything
#   --personal restore the setup saved in personal/ by scripts/rice-snapshot: its apps, wallpaper and
#              preset, Settings choices, window / power / night light / shortcut changes, openTHX EQ
#              profiles, this PC's audio rules and hidden / switched-off sound devices,
#              VLC's picture settings and profiles, and the default apps (for reinstalling your own machine)
# In a terminal the menus and progress use gum (installed first if missing);
# without a terminal, or with --yes, it prints plain lines.
set -euo pipefail
cd "$(dirname "$0")"
here=$(pwd)
version=$(cat VERSION 2>/dev/null || echo "?")   # the rice's version (CHANGELOG.md)

# ---------------------------------------------------------------- package lists (packages/)
list() { sed 's/#.*//; s/[[:space:]]*$//' "$1" | grep -v '^$'; }   # names in a list file, no comments
trim() { local s=$1; s=${s#"${s%%[![:space:]]*}"}; printf '%s' "${s%"${s##*[![:space:]]}"}"; }
mapfile -t pkgs < <(list packages/core.pacman)
mapfile -t aur_core < <(list packages/core.aur)
# Hardware video decoding (VA-API) for this PC's GPU: the driver depends on who made it. AMD's is
# part of mesa; VLC also decodes through VDPAU (libvdpau, in core.pacman).
gpu_vendors=$(for d in /sys/bus/pci/devices/*; do case $(cat "$d/class" 2>/dev/null) in 0x03*) cat "$d/vendor" ;; esac; done)
grep -q 0x10de <<< "$gpu_vendors" && pkgs+=(libva-nvidia-driver)   # NVIDIA
grep -q 0x8086 <<< "$gpu_vendors" && pkgs+=(intel-media-driver)    # Intel
# apps.conf: one app per row as parallel arrays (index = row)
app_id=() app_src=() app_pkg=() app_cat=() app_name=() app_about=()
while IFS='|' read -r c1 c2 c3 c4 c5 c6; do
    app_id+=("$(trim "$c1")"); app_src+=("$(trim "$c2")"); app_pkg+=("$(trim "$c3")")
    app_cat+=("$(trim "$c4")"); app_name+=("$(trim "$c5")"); app_about+=("$(trim "$c6")")
    case "${app_src[-1]}" in pacman|aur) ;; *) echo "packages/apps.conf: ${app_id[-1]}: source must be pacman or aur" >&2; exit 1 ;; esac
done < <(list packages/apps.conf)
app_index() {  # app_index <id>: its row, or fail
    local i; for i in "${!app_id[@]}"; do [ "${app_id[i]}" = "$1" ] && { echo "$i"; return 0; }; done
    return 1
}

extra=()   # chosen app ids
personal=0
img=""
yes=0
demo=0
for arg in "$@"; do
    case "$arg" in
        --brave)     ;;   # Brave is a default app now (packages/core.aur)
        --vesktop|--spicetify) extra+=("${arg#--}") ;;
        --apps=*)
            IFS=, read -ra ids <<< "${arg#--apps=}"
            for id in "${ids[@]}"; do
                case $id in vscode|7zip) continue ;; esac   # default apps now (packages/core.*)
                app_index "$id" >/dev/null || { echo "unknown app: $id (see packages/apps.conf)" >&2; exit 1; }
                extra+=("$id")
            done ;;
        --all-apps)  extra=("${app_id[@]}") ;;
        --yes)       yes=1 ;;
        --demo)      demo=1 ;;
        --personal)  personal=1 ;;
        -*)          echo "unknown option: $arg" >&2; exit 1 ;;
        *)           img="$arg" ;;
    esac
done

# --personal: the saved apps, wallpaper and preset (personal/, written by scripts/rice-snapshot)
if [ "$personal" = 1 ]; then
    [ -d personal ] || { echo "--personal: no personal/ folder (run scripts/rice-snapshot on the old install)" >&2; exit 1; }
    if [ -s personal/apps ]; then
        IFS=, read -ra ids < personal/apps
        for id in "${ids[@]}"; do app_index "$id" >/dev/null && extra+=("$id"); done
    fi
    if [ -s personal/wallpaper ] && [ -z "$img" ]; then
        wfile=$(sed -n 's/^file=//p' personal/wallpaper); preset=$(sed -n 's/^preset=//p' personal/wallpaper)
        [ -n "$wfile" ] && img="$HOME/Pictures/wallpapers/$wfile"
    fi
fi

# targets install.sh replaces; existing real files there are moved to the backup
targets=(hypr/hyprland.lua hypr/hyprlock.conf hypr/hypridle.conf quickshell/rice kitty/kitty.conf
         rofi/config.rasi fastfetch/logo.txt wallust fontconfig/fonts.conf
         gtk-3.0/gtk.css gtk-4.0/gtk.css qt6ct/qt6ct.conf
         cava/config fastfetch/config.jsonc btop/btop.conf)
backup="$HOME/.config/rice-backup-$(date +%Y%m%d-%H%M%S)"
# every run keeps its own log (a failed install stays readable after the next run); rice-install.log
# always points at the newest
log="$HOME/.cache/rice-install/$(date +%Y%m%d-%H%M%S).log"
notes="$HOME/.cache/rice-install.notes"
preset=""

# ---------------------------------------------------------------- ui
fancy=0
[ -t 0 ] && [ -t 1 ] && [ "$yes" = 0 ] && fancy=1
accent="15"   # black and white: bright white for highlights, faint for the rest
# the Linux console (TERM=linux, before Hyprland exists) has no ✓ ✗ or braille glyphs: plain ASCII there
if [ -t 1 ] && [ "${TERM:-}" = linux ]; then ok=$'\e[1mok\e[0m'; bad=$'\e[1mFAIL\e[0m'; warn=$'\e[1m!\e[0m'; dim=$'\e[2m'; off=$'\e[0m'
elif [ -t 1 ]; then ok=$'\e[1m✓\e[0m'; bad=$'\e[1m✗\e[0m'; warn=$'\e[1m!\e[0m'; dim=$'\e[2m'; off=$'\e[0m'
else ok="ok"; bad="FAIL"; warn="!"; dim=""; off=""; fi

say()  { printf '  %s %s\n' "$1" "$2"; }
note() { echo "$*" >> "$notes"; }
die()  { say "$bad" "$*"; exit 1; }
mmss() { printf '%d:%02d' $(($1 / 60)) $(($1 % 60)); }

banner() {
    if [ "$fancy" = 1 ]; then
        gum style --border rounded --border-foreground "$accent" --padding "0 3" --margin "1 2" \
            "$(gum style --foreground "$accent" --bold "▲  rice installer  v$version")" \
            "$(gum style --faint 'Hyprland · Quickshell · wallust')"
    else
        echo; echo "  rice installer v$version: Hyprland, Quickshell, wallust"; echo
    fi
}

# ---------------------------------------------------------------- checks
preflight() {
    if command -v pacman >/dev/null; then say "$ok" "Arch Linux detected"
    elif [ "$demo" = 1 ]; then say "$warn" "not Arch Linux (fine for the demo)"
    else die "this installer needs Arch Linux (pacman not found)"; fi

    if [ "$demo" = 0 ] && [ "$(id -u)" = 0 ]; then die "run as your user, not root (sudo is asked for when needed)"; fi

    if curl -sI --max-time 5 https://archlinux.org >/dev/null 2>&1; then say "$ok" "internet connection"
    else [ "$demo" = 1 ] && say "$warn" "no internet (fine for the demo)" || die "no internet connection"; fi

    if [ "$demo" = 0 ]; then
        command -v sudo >/dev/null || die "sudo not found"
        say "$ok" "sudo available"
    fi

    local found=() t
    for t in "${targets[@]}"; do
        [ -e "$HOME/.config/$t" ] && [ ! -L "$HOME/.config/$t" ] && found+=("${t%%/*}")
    done
    if [ ${#found[@]} -gt 0 ]; then
        say "$warn" "existing configs found: $(printf '%s\n' "${found[@]}" | sort -u | paste -sd, | sed 's/,/, /g')  ${dim}(will be backed up)${off}"
    fi
    echo
}

need_gum() {
    [ "$fancy" = 1 ] || return 0
    command -v gum >/dev/null && return 0
    [ "$demo" = 1 ] && die "the demo needs gum: sudo pacman -S gum"
    say "$warn" "installing gum for the installer menus"
    sudo pacman -S --needed --noconfirm gum >/dev/null || die "could not install gum"
}

# ---------------------------------------------------------------- menus
# shared look: indented like the rest of the output, our own one-line hint instead of gum's footer
menu=(--header "" --no-show-help --padding "0 2" --cursor "› " --cursor.foreground "$accent")
menu_title() {  # menu_title <title> <hint>
    printf '  \e[1m%s\e[0m\n  %s%s%s\n' "$1" "$dim" "$2" "$off"
}
pick_apps() {
    [ "$fancy" = 1 ] || return 0
    local items=() sel="" i choice
    for i in "${!app_id[@]}"; do   # name · category · about, in apps.conf order
        items+=("$(printf '%-13s %-9s %s' "${app_name[i]}" "${app_cat[i]}" "${app_about[i]}")")
        case " ${extra[*]-} " in *" ${app_id[i]} "*) sel+="${items[i]}," ;; esac
    done
    menu_title "Optional apps" "x toggle · ↑ ↓ move · enter confirm"
    choice=$(gum choose "${menu[@]}" --no-limit --height "${#items[@]}" --selected.foreground "$accent" \
        --cursor-prefix "○ " --unselected-prefix "○ " --selected-prefix "● " \
        --selected "${sel%,}" "${items[@]}") || exit 130
    extra=()
    for i in "${!app_id[@]}"; do   # gum prints the chosen rows as shown
        grep -Fxq -- "${items[i]}" <<< "$choice" && extra+=("${app_id[i]}")
    done
    return 0
}

# steam lives in multilib; without it pacman would fail the apps step, so drop it with a note
check_multilib() {
    case " ${extra[*]-} " in *" steam "*) ;; *) return 0 ;; esac
    grep -q '^\[multilib\]' /etc/pacman.conf 2>/dev/null && return 0
    local keep=() id
    for id in "${extra[@]}"; do [ "$id" = steam ] || keep+=("$id"); done
    extra=(${keep[@]+"${keep[@]}"})
    say "$warn" "Steam skipped: enable [multilib] in /etc/pacman.conf, then: sudo pacman -S steam"
    echo
}

pick_preset() {
    [ "$fancy" = 1 ] && [ -z "$img" ] || return 0
    local rows=() d n
    for d in presets/*/; do
        d=${d%/}; n=$(find "$d/wallpapers" -type f | wc -l)
        rows+=("$(printf '%-10s %s wallpapers' "${d#presets/}" "$n")")
    done
    echo
    menu_title "Starting preset" "↑ ↓ move · enter pick"
    preset=$(gum choose "${menu[@]}" "${rows[@]}") || exit 130
    preset=${preset%% *}
}

confirm() {
    local chosen="none" id names=()
    for id in "${extra[@]+"${extra[@]}"}"; do names+=("${app_name[$(app_index "$id")]}"); done
    [ ${#names[@]} -gt 0 ] && chosen=$(printf '%s\n' "${names[@]}" | paste -sd, | sed 's/,/, /g')
    local start="${img:-${preset:-first preset wallpaper}}"
    local summary
    summary=$(printf '%-12s %s\n' \
        packages "${#pkgs[@]} from pacman, ${#aur_core[@]} from AUR" \
        apps "$chosen" \
        theme "$start" \
        backup "${backup/#$HOME/\~}")
    if [ "$fancy" = 1 ]; then
        echo
        gum style --border normal --border-foreground "$accent" --padding "0 2" --margin "0 2" \
            "$(gum style --bold 'Ready to install')" "" "$summary"
        gum confirm --padding "0 2" --no-show-help --prompt.foreground "$accent" --selected.background "$accent" --selected.foreground 0 "Continue?" || { echo "  cancelled"; exit 0; }
    else
        echo "$summary" | sed 's/^/  /'
    fi
    echo
}

# ---------------------------------------------------------------- steps
step_packages() {
    # -Syu: a fresh sync database and a full upgrade (a sync without upgrade risks a partial upgrade)
    sudo pacman -Syu --needed --noconfirm "${pkgs[@]}"
}

step_aur() {
    if ! command -v yay >/dev/null; then
        sudo pacman -S --needed --noconfirm git base-devel
        local tmp; tmp=$(mktemp -d); git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay"
        # Build only, then install with the same sudo the other steps use: makepkg -i asked for the
        # password itself, behind the spinner where it could not be seen, and timed out.
        (cd "$tmp/yay" && makepkg --noconfirm)
        # --packagelist names the built file (a yay-bin-debug package may sit beside it: skip that)
        sudo pacman -U --noconfirm "$(cd "$tmp/yay" && makepkg --packagelist | grep -v -- '-debug-')"
        rm -rf "$tmp"
    fi
    yay -S "${yay_flags[@]}" "${aur_core[@]}"
}

# yay without questions: no build-file diffs or clean-build prompts, build deps removed afterwards
yay_flags=(--needed --noconfirm --answerdiff None --answerclean None --answeredit None --removemake)

# Optional apps, all with yay: it installs from the official repos and the AUR alike,
# the same tool used to update the system afterwards. The source column in apps.conf is a label only.
step_extras() {
    local id i apps=()
    for id in "${extra[@]+"${extra[@]}"}"; do
        i=$(app_index "$id")
        apps+=("${app_pkg[i]}")
    done
    # One app at a time: a single app that fails (an AUR build, a signing key, a download) used to
    # stop every optional app and the whole install. Now it is noted, the others carry on, and the
    # summary at the end lists what to retry.
    local pkg failed=()
    for pkg in "${apps[@]+"${apps[@]}"}"; do
        echo "== app: $pkg"
        yay -S "${yay_flags[@]}" "$pkg" || failed+=("$pkg|yay -S $pkg")
    done
    local f
    for f in "${failed[@]+"${failed[@]}"}"; do
        note "app not installed: ${f%%|*} (see $log; retry with: ${f#*|})"
    done
    return 0
}

step_configs() {
    # Hyprland 0.57+ reads only hyprland.lua; hyprlock and hypridle still use .conf.
    # Every config and command of the rice, linked from links.conf, the one list the update after a
    # pull (rice-refresh) applies too. Linked, not copied: a change in the repo (a pull) applies at
    # once. Your own files in their place are moved to the backup.
    scripts/rice-links apply --backup "$backup" || note "some links were not made (see $log)"
    # the rice's Hyprland plugins (hypr/plugins/), built now so the next login loads them at once
    scripts/rice-hypr-plugins build >>"$log" 2>&1 || note "a Hyprland plugin did not build (see ~/.cache/rice/plugins/build.log)"
    # pendrives and external drives mount as they are plugged in (udiskie; enabled in step_services).
    # The unit is copied, not linked: systemd will not enable a unit that is a link out of its folders.
    install -Dm644 udiskie/udiskie.service "$HOME/.config/systemd/user/udiskie.service"
    # wallust writes these from the wallpaper; move any hand-made ones out of the way first.
    local f dst
    # cava and fastfetch configs are wallust outputs too; btop.conf is edited below.
    # gtk-3.0/gtk.css is no longer written (GTK 3 colours are in the "rice" theme), but an old one
    # would override the theme with stale colours, so it goes too.
    for f in gtk-3.0/gtk.css gtk-4.0/gtk.css cava/config fastfetch/config.jsonc; do
        dst="$HOME/.config/$f"
        if [ -e "$dst" ] && [ ! -L "$dst" ]; then mkdir -p "$backup/$(dirname "$f")"; mv "$dst" "$backup/$f"; fi
    done
    mkdir -p "$HOME/.config/"{gtk-3.0,gtk-4.0,qt6ct/colors} "$HOME/.local/share/themes/rice/"{gtk-3.0,gtk-4.0}
    # After a pull, merge or branch switch, git runs scripts/rice-refresh (.githooks/): Hyprland
    # reloads, the bar restarts and the colours are made again for whatever changed.
    git -C "$here" config core.hooksPath .githooks 2>/dev/null || true
    fc-cache -f >/dev/null
}

step_theming() {
    echo "== Qt and GTK look"
    # Qt 6 apps: Fusion style, the wallust palette, JetBrains Mono.
    local qt="$HOME/.config/qt6ct/qt6ct.conf"
    if [ -e "$qt" ] && [ ! -L "$qt" ]; then mkdir -p "$backup/qt6ct"; mv "$qt" "$backup/qt6ct/"; fi
    cat > "$qt" <<EOT
[Appearance]
custom_palette=true
color_scheme_path=$HOME/.config/qt6ct/colors/wallust.conf
icon_theme=Papirus-Dark
standard_dialogs=default
style=Fusion

[Fonts]
fixed="JetBrainsMono Nerd Font,12,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
general="JetBrainsMono Nerd Font,12,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
EOT
    # File pickers (KDE's, through the portal): Places icons at a fixed 32 px (rows follow the icon
    # size; left to resize, they shrank to fit a small dialog and the disk bars ran over the names),
    # and a sidebar wide enough for "Modified Yesterday".
    if command -v kwriteconfig6 >/dev/null; then
        kwriteconfig6 --file xdg-desktop-portal-kderc --group "KFileDialog Settings" --key "Places Icons Auto-resize" false
        kwriteconfig6 --file xdg-desktop-portal-kderc --group "KFileDialog Settings" --key "Places Icons Static Size" 32
        kwriteconfig6 --file xdg-desktop-portal-kderc --group "KFileDialog Settings" --key "Speedbar Width" 250
    fi

    # GTK apps: adw-gtk3 (so GTK 3 matches libadwaita), dark, JetBrains Mono, Papirus icons.
    # "rice" is adw-gtk3-dark with the wallpaper colours, written by wallust
    # (wallust/templates/gtk3-theme.css).
    local gtk_failed=0
    gs() { gsettings set org.gnome.desktop.interface "$1" "$2" 2>/dev/null || gtk_failed=1; }
    gs gtk-theme 'rice'
    gs color-scheme 'prefer-dark'
    gs icon-theme 'Papirus-Dark'
    gs font-name 'JetBrainsMono Nerd Font 10'
    gs document-font-name 'JetBrainsMono Nerd Font 10'
    gs monospace-font-name 'JetBrainsMono Nerd Font 10'
    [ "$gtk_failed" = 0 ] || note "GTK settings were not saved: run install.sh again from inside Hyprland"
    # blueman stays the pairing agent and tray, but leaves Bluetooth on/off to the shell's panel. Its
    # PowerManager turns Bluetooth "off" whenever it starts and sees no powered adapter (a moment
    # after boot or resume), and KillSwitch makes that an rfkill block, which systemd-rfkill saves
    # and puts back on every boot: Bluetooth then stays off for good. Both are switched off, the
    # rest of blueman's plugin choices kept (rice-refresh does the same for older installs).
    local bm
    bm=$(gsettings get org.blueman.general plugin-list 2>/dev/null) &&
        bm=$(python3 -I -c 'import ast,sys;s=sys.argv[1].removeprefix("@as ");l=[x for x in ast.literal_eval(s) if x.lstrip("!") not in ("KillSwitch","PowerManager")];print(l+["!KillSwitch","!PowerManager"])' "$bm") &&
        gsettings set org.blueman.general plugin-list "$bm" 2>/dev/null ||
        note "blueman settings were not saved: run install.sh again from inside Hyprland"
    mkdir -p "$HOME/.config/btop"
    if [ -f "$HOME/.config/btop/btop.conf" ] && [ ! -L "$HOME/.config/btop/btop.conf" ]; then
        mkdir -p "$backup/btop"; cp "$HOME/.config/btop/btop.conf" "$backup/btop/"
    fi
    echo "== btop settings"
    # the rice's btop settings (btop/rice.conf): each key replaced or added, the rest kept
    local key line
    touch "$HOME/.config/btop/btop.conf"
    while IFS= read -r line; do
        key=${line%% =*}
        if grep -q "^$key =" "$HOME/.config/btop/btop.conf"; then
            KEY="$key" LINE="$line" python3 -c 'import os,re,sys;p=sys.argv[1];k=os.environ["KEY"];l=os.environ["LINE"];s=open(p).read();open(p,"w").write(re.sub("(?m)^"+re.escape(k)+r" =.*$",lambda m:l,s))' "$HOME/.config/btop/btop.conf"
        else
            echo "$line" >> "$HOME/.config/btop/btop.conf"
        fi
    done < <(grep -E '^[a-z_]+ = ' btop/rice.conf)
    echo "== rice commands"
    # The commands (~/.local/bin) were linked with the configs (links.conf, in step_configs); they
    # find the repo through the link.
    # put them on bash's PATH (Arch's default ~/.bashrc leaves ~/.local/bin out), once, above
    # ~/.bashrc's interactive-only part so scripts find them too
    if [ -f "$HOME/.bashrc" ] && ! grep -q "rice's commands" "$HOME/.bashrc"; then
        { echo "# the rice's commands (wall, rice-shell, rice-gapcheck, ...): dotfiles/install.sh puts them here"
          echo 'case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
          echo
          cat "$HOME/.bashrc"; } > "$HOME/.bashrc.rice" && mv "$HOME/.bashrc.rice" "$HOME/.bashrc"
    fi
    # noise suppression used to be a filter in pipewire.conf.d that restarted PipeWire on every toggle;
    # one left on by an earlier version moves to rice-noise's user service (removed from the running
    # PipeWire, no restart)
    if [ -e "$HOME/.config/pipewire/pipewire.conf.d/99-rice-rnnoise.conf" ]; then
        "$HOME/.local/bin/rice-noise" on ||
            note "noise suppression: could not move it to the new service; turn it off and on in Settings > Sound > Input"
    fi
    echo "== boot and login screens"
    # boot-theme runs as root (sudo boot-theme), so it lives where sudo finds it; it loads palette-pick beside it.
    sudo install -Dm755 -t /usr/local/bin scripts/boot-theme scripts/palette-pick
    # Quickshell must be built for the Qt that is installed, and Arch sometimes ships a Qt update first
    # (the bar then warns it may crash): rebuild it now if so, and check again after every Qt or
    # Quickshell update (pacman hook) so a later update can't leave it behind unnoticed.
    sudo install -Dm755 -t /usr/local/bin scripts/rice-qs-rebuild
    sudo install -Dm644 -t /etc/pacman.d/hooks pacman/rice-quickshell.hook
    if ! /usr/local/bin/rice-qs-rebuild --check >/dev/null; then
        /usr/local/bin/rice-qs-rebuild ||
            note "Quickshell is built for an older Qt and could not be rebuilt (see $log): run rice-qs-rebuild"
    fi
    sudo install -Dm644 -t /usr/local/share/rice/sddm sddm/Main.qml sddm/metadata.desktop sddm/theme.conf
    # left behind by earlier versions (the manga login screen), on a machine updated from one
    rm -f "$HOME/.local/bin/manga-frames"
    sudo rm -rf /usr/local/share/rice/presets
    sudo rm -f /usr/local/share/rice/sddm/{Manga.js,InkPanel.qml,ink.frag}
    # the login screen's network name: NetworkManager runs this as root and it writes /run/rice/net
    # (dispatcher scripts must be root-owned and not writable by others, or NetworkManager skips them)
    sudo install -Dm755 -o root -g root networkmanager/90-rice-greeter /etc/NetworkManager/dispatcher.d/90-rice-greeter
    # the lock and login screens' PAM chains: the packaged ones wait ~2 s before rejecting a wrong password.
    # The packaged file is kept as <name>.rice-backup the first time (not one this script installed earlier).
    local p
    for p in hyprlock sddm; do
        if [ -f "/etc/pam.d/$p" ] && ! grep -q "installed to /etc/pam.d/$p by install.sh" "/etc/pam.d/$p"; then
            sudo cp -n "/etc/pam.d/$p" "/etc/pam.d/$p.rice-backup"
        fi
        sudo install -Dm644 -o root -g root "pam/$p" "/etc/pam.d/$p"
    done
    # the splash needs plymouth in the initramfs: its mkinitcpio hook goes right after systemd or udev,
    # so before any encrypt hook (the disk password then shows on the splash). boot-theme rebuilds the
    # initramfs when it themes the splash, and hides the boot text once this hook is there.
    if ! grep -qsE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf; then
        if grep -qsE '^HOOKS=' /etc/mkinitcpio.conf.d/*.conf; then
            note "splash: HOOKS is set in /etc/mkinitcpio.conf.d/; add plymouth there, after systemd or udev"
        elif grep -qE '^HOOKS=\(.*\b(systemd|udev)\b' /etc/mkinitcpio.conf; then
            sudo cp -n /etc/mkinitcpio.conf /etc/mkinitcpio.conf.rice-backup
            sudo sed -i -E '/^HOOKS=/ s/\b(systemd|udev)\b/& plymouth/' /etc/mkinitcpio.conf
        else
            note "splash: no systemd or udev hook in /etc/mkinitcpio.conf; add plymouth to HOOKS by hand"
        fi
    fi
    # NVIDIA: the driver goes in the initramfs too (early KMS). Plymouth skips the firmware's simpledrm
    # screen, so without it the splash has nothing to draw on until the driver loads from the root disk,
    # about when the splash is told to quit. `kms` comes out so the initramfs carries no nouveau
    # (Arch wiki: NVIDIA, Early loading).
    if pacman -Qq nvidia-utils &>/dev/null &&
        ! grep -qsE '^MODULES=.*\bnvidia_drm\b' /etc/mkinitcpio.conf /etc/mkinitcpio.conf.d/*.conf; then
        if grep -qsE '^(MODULES|HOOKS)=' /etc/mkinitcpio.conf.d/*.conf; then
            note "splash: mkinitcpio is set in /etc/mkinitcpio.conf.d/; add nvidia nvidia_modeset nvidia_uvm nvidia_drm to MODULES there and remove kms from HOOKS"
        elif grep -qE '^MODULES=\(' /etc/mkinitcpio.conf; then
            sudo cp -n /etc/mkinitcpio.conf /etc/mkinitcpio.conf.rice-backup
            sudo sed -i -E -e '/^MODULES=\(/ { s/\)/ nvidia nvidia_modeset nvidia_uvm nvidia_drm)/; s/\( /(/ }' \
                -e '/^HOOKS=/ s/ kms\b//' /etc/mkinitcpio.conf
        else
            note "splash: no MODULES line in /etc/mkinitcpio.conf; add nvidia nvidia_modeset nvidia_uvm nvidia_drm to it by hand"
        fi
    fi
    # the boot screens follow the wallpaper: a root path unit reruns boot-theme after each change,
    # starting with the first theme step below writing ~/.cache/wall/current
    for u in rice-boot-sync.path rice-boot-sync.service; do
        sed -e "s|@HOME@|$HOME|g" -e "s|@USER@|$(id -un)|g" "systemd/$u" | sudo install -Dm644 /dev/stdin "/etc/systemd/system/$u"
    done
    sudo systemctl daemon-reload
    sudo systemctl enable --now rice-boot-sync.path
    mkdir -p "$HOME/Pictures/wallpapers"
    echo "== wallpapers"
    # the presets' wallpapers, plus any of your own dropped in wallpapers/ (not tracked)
    cp -n presets/*/wallpapers/* wallpapers/* "$HOME/Pictures/wallpapers/" 2>/dev/null || true

    echo "== app themes"
    # Spotify theme (if Spotify is installed): colours come from wallust.
    if command -v spicetify >/dev/null && [ -d "$HOME/.config/spicetify" ]; then
        mkdir -p "$HOME/.config/spicetify/Themes/wallust"
        spicetify config current_theme wallust color_scheme Base >/dev/null || true
    fi

    # Discord (Vesktop): turn the system24 (rice) theme on in Vencord's settings, so Discord follows
    # the wallpaper from the start (Themecord (rice) is the other one to pick). The old "wallust"
    # theme is gone, so it is taken off the list. Vesktop rewrites that file while it runs, so only
    # while it is closed.
    if command -v vesktop >/dev/null; then
        if pgrep -x vesktop >/dev/null; then
            note "Discord theme: turn on \"system24 (rice)\" in Vencord Settings > Themes (Vesktop was open)"
        else
            python3 -I - "$HOME/.config/vesktop/settings/settings.json" <<'PY' ||
import json, os, sys
p = sys.argv[1]
try:
    s = json.load(open(p))
except FileNotFoundError:
    s = {}   # never opened yet: Vencord fills in its defaults around this
themes = s.setdefault("enabledThemes", [])
before = list(themes)
themes[:] = [t for t in themes if t != "wallust.theme.css"]
if not any(t in themes for t in ("system24.theme.css", "themecord.theme.css")):
    themes.append("system24.theme.css")
if themes != before:
    os.makedirs(os.path.dirname(p), exist_ok=True)
    json.dump(s, open(p + ".rice", "w"), indent=4)
    os.replace(p + ".rice", p)
PY
                note "Discord theme: turn on \"system24 (rice)\" in Vencord Settings > Themes"
        fi
    fi

    # Quick panel > Deck commands: a starting copy, never overwritten (it is yours to edit).
    [ -e "$HOME/.config/rice/deck.conf" ] || install -Dm644 rice/deck.conf "$HOME/.config/rice/deck.conf"

    # Settings pages write these; hyprlock, hypridle, hyprsunset and hyprland.lua read them, so start them empty.
    touch "$HOME/.config/hypr/"{rice-idle,rice-lock,rice-night}.conf "$HOME/.config/hypr/rice-keys.lua"
}

step_services() {
    # Settings > Bluetooth and Power need these daemons running; the dispatcher runs NetworkManager's
    # event scripts (the login screen's network name).
    sudo systemctl enable --now bluetooth.service power-profiles-daemon.service NetworkManager-dispatcher.service
    # The themed login screen from the next boot (enabled, not started: starting it now would end
    # this session). A different login manager already in use is left alone, with a note on switching.
    echo "== login screen"
    local dm=""
    [ -L /etc/systemd/system/display-manager.service ] && dm=$(basename "$(readlink /etc/systemd/system/display-manager.service)")
    case "$dm" in
        "" | sddm.service) sudo systemctl enable sddm.service ;;
        *) note "login screen: ${dm%.service} is your login manager; to use the rice's: sudo systemctl disable $dm && sudo systemctl enable sddm" ;;
    esac
    # Memory: swap in compressed RAM (zram) and its tuning (idle apps go there first, cached files stay),
    # and earlyoom, which ends the biggest process when RAM and swap both run out, before the desktop
    # freezes (memory/). A zram setup that isn't the rice's is kept as zram-generator.conf.rice-backup.
    # The new zram size applies from the next boot; starting the unit only makes the device on a system
    # that had none.
    echo "== memory: zram swap and earlyoom"
    local z=/etc/systemd/zram-generator.conf
    if [ -f "$z" ] && ! grep -q "installed to $z by install.sh" "$z"; then sudo cp -n "$z" "$z.rice-backup"; fi
    sudo install -Dm644 -o root -g root memory/zram-generator.conf "$z"
    sudo install -Dm644 -o root -g root memory/earlyoom.conf /etc/systemd/system/earlyoom.service.d/rice.conf
    sudo install -Dm644 -o root -g root memory/sysctl.conf /etc/sysctl.d/99-rice-memory.conf
    sudo sysctl -q --load /etc/sysctl.d/99-rice-memory.conf
    sudo install -Dm644 -o root -g root memory/thp.conf /etc/tmpfiles.d/rice-thp.conf
    sudo systemd-tmpfiles --create /etc/tmpfiles.d/rice-thp.conf
    # /tmp lives in RAM: files nobody touched for 3 days are cleared (systemd's default waits 10)
    sudo install -Dm644 -o root -g root memory/tmp.conf /etc/tmpfiles.d/rice-tmp.conf
    sudo systemctl daemon-reload
    sudo systemctl start systemd-zram-setup@zram0.service || note "zram swap: starts at the next boot"
    sudo systemctl enable earlyoom.service
    sudo systemctl restart earlyoom.service
    # Pendrive automount (a user service: no sudo) and the default apps: folders open in Dolphin,
    # photos in Gwenview, videos and music files in VLC, text files in VS Code, archives in Ark, links in Brave, each for every format it can open.
    echo "== automount and default apps"
    systemctl --user daemon-reload 2>/dev/null
    systemctl --user enable --now udiskie.service 2>/dev/null || systemctl --user enable udiskie.service ||
        note "pendrive automount: start it with systemctl --user enable --now udiskie"
    local kind app
    for kind in files:org.kde.dolphin.desktop images:org.kde.gwenview.desktop video:vlc.desktop \
                audio:vlc.desktop editor:com.microsoft.VSCode.desktop archives:org.kde.ark.desktop browser:brave-browser.desktop; do
        app=${kind#*:}
        "$HOME/.local/bin/rice-mime" "${kind%%:*}" "$app" || note "default app not set: $app (Settings > Default apps)"
    done
    # File pickers come from KDE's portal (hypr/hyprland-portals.conf), which the portal reads only
    # when it starts: on a running desktop (a reinstall, or ./install.sh --yes after an update),
    # restart one that started before KDE's portal was installed or the file was linked.
    local started f
    if systemctl --user -q is-active xdg-desktop-portal.service 2>/dev/null; then
        started=$(date -d "$(systemctl --user show xdg-desktop-portal.service -p ActiveEnterTimestamp --value)" +%s 2>/dev/null || echo 0)
        for f in /usr/share/xdg-desktop-portal/portals/kde.portal "$HOME/.config/xdg-desktop-portal/hyprland-portals.conf"; do
            if [ -e "$f" ] && [ "$(stat -c %Z "$f")" -gt "$started" ]; then
                systemctl --user restart xdg-desktop-portal.service || true
                break
            fi
        done
    fi
    # Quickshell is the notification daemon now. An installed mako can still be started by D-Bus
    # before Quickshell is up and then keeps the notification service, so ask for it to go.
    if pacman -Qq mako >/dev/null 2>&1; then
        note "mako would compete with the rice's notifications; remove it: sudo pacman -Rns mako"
    fi
}

# --personal: put the saved settings back (before the first theme, which reads prefs.json)
step_personal() {
    [ "$personal" = 1 ] || return 0
    local f
    mkdir -p "$HOME/.config/rice" "$HOME/.config/hypr"
    [ -s personal/prefs.json ] && cp personal/prefs.json "$HOME/.config/rice/prefs.json"
    [ -s personal/defaults.json ] && cp personal/defaults.json "$HOME/.config/rice/defaults.json"
    [ -s personal/audio.json ] && cp personal/audio.json "$HOME/.config/rice/audio.json"
    [ -s personal/deck.conf ] && cp personal/deck.conf "$HOME/.config/rice/deck.conf"
    for f in personal/hypr/rice-*; do [ -s "$f" ] && cp "$f" "$HOME/.config/hypr/"; done
    if [ -d personal/wireplumber ]; then
        mkdir -p "$HOME/.config/wireplumber/wireplumber.conf.d"
        cp personal/wireplumber/*.conf "$HOME/.config/wireplumber/wireplumber.conf.d/"
    fi
    # VLC: the changed settings (it fills in the rest), the picture-profile command and its entries
    if [ -d personal/vlc ]; then
        mkdir -p "$HOME/.config/vlc" "$HOME/.local/bin" "$HOME/.local/share/applications"
        [ -s personal/vlc/vlcrc ] && cp personal/vlc/vlcrc "$HOME/.config/vlc/vlcrc"
        [ -s personal/vlc/vlc-profile ] && install -m 755 personal/vlc/vlc-profile "$HOME/.local/bin/vlc-profile"
        for f in personal/vlc/*.desktop; do
            [ -f "$f" ] && sed "s|@HOME@|$HOME|g" "$f" > "$HOME/.local/share/applications/${f##*/}"
        done
    fi
    # default apps (after step_services set the rice's own, and after the VLC entries above)
    if [ -s personal/defaults ]; then
        local kind id
        while IFS='=' read -r kind id; do
            [ -n "$id" ] || continue
            "$HOME/.local/bin/rice-mime" "$kind" "$id" >/dev/null 2>&1 ||
                note "default $kind app: $id is not installed, kept the rice's own"
        done < personal/defaults
    fi
    # Bluetooth on a PC that dual-boots Windows: Linux's own adapter address, so pairing in one
    # system does not break the other (personal/bluetooth/bt-own-address explains it)
    if [ -x personal/bluetooth/bt-own-address ]; then
        sudo install -Dm755 personal/bluetooth/bt-own-address /usr/local/bin/bt-own-address
        sudo install -Dm644 personal/bluetooth/bt-own-address.service /etc/systemd/system/bt-own-address.service
        sudo install -Dm644 personal/bluetooth/90-bt-own-address.rules /etc/udev/rules.d/90-bt-own-address.rules
        sudo systemctl daemon-reload
        sudo udevadm control --reload
        sudo systemctl enable --now bt-own-address.service
    fi
    # Brave profiles backup to ~/MEGA/Brave Profiles (personal/brave-mega/, kept by hand): the script,
    # a timer every 3 hours and a run at logout. SUPER+SHIFT+M (personal/hypr/rice-personal.lua) runs
    # it now. With no ~/MEGA folder it does nothing.
    if [ -x personal/brave-mega/brave-mega-backup ]; then
        install -Dm755 personal/brave-mega/brave-mega-backup "$HOME/.local/bin/brave-mega-backup"
        for f in personal/brave-mega/*.service personal/brave-mega/*.timer; do
            install -Dm644 "$f" "$HOME/.config/systemd/user/${f##*/}"
        done
        systemctl --user daemon-reload
        systemctl --user enable --now brave-mega-backup.timer brave-mega-backup-logout.service >/dev/null 2>&1 ||
            note "Brave backup: could not enable its timer (systemctl --user enable --now brave-mega-backup.timer)"
    fi
    # Brave opens on your default profile (personal/brave/default-profile holds its name): its menu
    # entry, links from other apps and plain `brave` (a launcher in ~/.local/bin and a flag in
    # ~/.config/brave-flags.conf). The profile has to be restored into Brave first.
    if [ -x personal/brave/brave-default-profile ] && [ -s personal/brave/default-profile ]; then
        personal/brave/brave-default-profile >/dev/null 2>&1 ||
            note "Brave: after restoring your profiles, run $PWD/personal/brave/brave-default-profile so it opens on $(head -n1 personal/brave/default-profile)"
    fi
    # a launcher entry per Brave profile ("Brave - Creed", "Brave - Deep", ...)
    if [ -x personal/brave/brave-profile-entries ]; then
        personal/brave/brave-profile-entries >/dev/null 2>&1 ||
            note "Brave: after restoring your profiles, run $PWD/personal/brave/brave-profile-entries for a launcher entry per profile"
    fi
    # Brave settings for every profile, new ones too, with no restart (personal/brave/policies/, copied to
    # /etc/brave/policies): Google as the search engine (recommended: a profile can still change it)
    # and News, Rewards, VPN and Together switched off (managed), so their new-tab cards never show.
    if [ -d personal/brave/policies ]; then
        for f in personal/brave/policies/*/*.json; do
            sudo install -Dm644 "$f" "/etc/brave/policies/${f#personal/brave/policies/}" ||
                note "Brave: could not copy ${f##*/} to /etc/brave/policies"
        done
    fi
    # qBittorrent (personal/qbittorrent/, kept by hand): the Rice Mono theme, switched on, a launcher
    # that gives it the portal's file picker, its download settings and the firewall rules for its
    # port. The settings only once it is installed and closed.
    if [ -x personal/qbittorrent/qbittorrent-rice ] && command -v qbittorrent >/dev/null; then
        personal/qbittorrent/qbittorrent-rice >/dev/null 2>&1 ||
            note "qBittorrent: quit it, then run $PWD/personal/qbittorrent/qbittorrent-rice for the Rice Mono theme, download settings and firewall rules"
    fi
    # openTHX copies its factory profiles on first run only when ~/.config/openthx/profiles does not
    # exist yet: never create it here. Restore into a set-up openTHX, else say how to later. Only the EQ
    # profiles: which mode each app plays in (apps.txt) stays as set on this PC.
    if [ -d personal/openthx ]; then
        if [ -d "$HOME/.config/openthx/profiles" ]; then
            cp personal/openthx/eq_profiles.json "$HOME/.config/openthx/profiles/"
        else
            note "openTHX: after installing and opening it once, restore your EQ profiles:"
            note "  cp $PWD/personal/openthx/eq_profiles.json ~/.config/openthx/profiles/ && systemctl --user restart openthx-engine"
        fi
    fi
}

step_theme() {
    # templates/symbol.svg picks the symbol wallust colours in.
    if [ -n "$preset" ]; then
        ln -sfn "../../presets/$preset/symbol.svg" wallust/templates/symbol.svg
        [ -z "$img" ] && img="$HOME/Pictures/wallpapers/$(basename "$(find "presets/$preset/wallpapers" -type f -print -quit)")"
    fi
    [ -e wallust/templates/symbol.svg ] || ln -sfn ../../presets/naruto/symbol.svg wallust/templates/symbol.svg
    [ -z "$img" ] && img=$(find "$HOME/Pictures/wallpapers" -type f -print -quit)
    if [ -n "$img" ]; then
        echo "== colours from $(basename "$img")"
        mkdir -p "$HOME/.cache/wall"; realpath "$img" > "$HOME/.cache/wall/current"
        "$HOME/.local/bin/wall" --colours "$img"
    fi
}

steps=(packages "packages" aur "AUR packages" extras "apps" configs "configs" theming "theming"
       services "services" personal "your settings" theme "first theme")
total=$((${#steps[@]} / 2))

# What a step is doing now: the newest line it wrote to the log (pacman's "(12/80) installing x",
# yay's build output, or the "== ..." markers in the steps), without colour codes or carriage returns.
activity() {  # activity <log offset where the step started>
    local size; size=$(stat -c %s "$log")
    [ "$size" -gt "$1" ] || return 0
    tail -c "$(( size - $1 < 4096 ? size - $1 : 4096 ))" "$log" | tr '\r' '\n' \
        | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/^[[:space:]]*//; s/^== //; /^$/d' | tail -n 1
}

# The running step as one line redrawn in place: spinner, time so far and what it is doing,
# cut to the terminal width so it never wraps.
watch_step() {  # watch_step <pid> <label> <start time> <log offset>
    local pid=$1 label=$2 t0=$3 from=$4 n=0 head act cols
    local frames=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
    [ "${TERM:-}" = linux ] && frames=('|' '/' '-' '\')
    printf '\e[?25l'
    while kill -0 "$pid" 2>/dev/null; do
        cols=$(tput cols 2>/dev/null || echo 80)
        head="  $label ${frames[n % ${#frames[@]}]} $(mmss $((SECONDS - t0)))  "
        act=$(activity "$from")
        act=${act:0:$(( cols - ${#head} - 1 > 0 ? cols - ${#head} - 1 : 0 ))}
        printf '\r\e[K%s%s%s%s' "$head" "$dim" "$act" "$off"
        n=$((n + 1)); sleep 0.2
    done
    printf '\r\e[K\e[?25h'
}

demo_step() {  # stands in for a step in --demo: a few made-up log lines over 2-4 s
    local k n=$((10 + RANDOM % 10))
    for ((k = 1; k <= n; k++)); do echo "($k/$n) demo: working on item $k"; sleep 0.2; done
}

run_step() {  # run_step <index> <name> <title>
    local i=$1 fn="step_$2" title=$3 t0=$SECONDS rc=0 label from
    label=$(printf '[%d/%d] %-16s' "$i" "$total" "$title")
    echo "==== $title" >> "$log"
    # A step runs behind the spinner, so a sudo prompt inside it would be invisible. Refresh sudo here,
    # in the open: if the password is needed again, the prompt shows before the spinner starts.
    if [ "$demo" = 0 ]; then sudo -v || die "sudo failed"; fi
    from=$(stat -c %s "$log")
    # In the background so set -e still stops the step at its first failing command
    # (it is ignored inside a function called as `fn || ...`).
    if [ "$demo" = 1 ]; then demo_step >> "$log" 2>&1 & else "$fn" >> "$log" 2>&1 & fi
    local pid=$!
    if [ -t 1 ]; then watch_step "$pid" "$label" "$t0" "$from"
    else echo "  $label ..."; fi
    wait "$pid" || rc=$?
    if [ "$rc" = 0 ]; then
        printf '  %s %s %s\n' "$label" "$ok" "$dim$(mmss $((SECONDS - t0)))$off"
        return 0
    fi
    printf '  %s %s\n\n' "$label" "$bad"
    tail -n 8 "$log" | sed 's/^/    /'
    echo; say "" "full log: $log"
    [ "$i" -le 3 ] && say "" "nothing was linked yet, so your configs are untouched"
    [ "$i" -ge 4 ] && [ -d "$backup" ] && say "" "configs replaced so far were moved to ${backup/#$HOME/\~}"
    exit 1
}

finish() {
    local t=$SECONDS
    echo
    say "$ok" "Rice installed in $(mmss "$t")$([ "$demo" = 1 ] && echo ' (demo: nothing was changed)')"
    [ -d "$backup" ] && say "" "old configs moved to ${backup/#$HOME/\~}"
    if [ -s "$notes" ]; then echo; while read -r n; do say "$warn" "$n"; done < "$notes"; fi
    local next
    next=$(printf '%s\n' \
        "Next" \
        "  1. Reboot and log in (the login screen starts Hyprland)" \
        "  2. SUPER+W   pick a wallpaper" \
        "  3. SUPER+/   see every shortcut" \
        "" \
        "GRUB, the splash and the login screen follow the wallpaper by themselves.")
    echo
    if [ "$fancy" = 1 ]; then gum style --margin "0 2" "$next"; else echo "$next" | sed 's/^/  /'; fi
    echo
}

# ---------------------------------------------------------------- main
mkdir -p "$(dirname "$log")"; : > "$log"; : > "$notes"
ln -sfn "$log" "$HOME/.cache/rice-install.log"
need_gum
banner
preflight
pick_apps
check_multilib
pick_preset
confirm
# the progress line hides the cursor while it redraws: always give it back
[ -t 1 ] && trap 'tput cnorm 2>/dev/null || true' EXIT
if [ "$demo" = 0 ]; then
    sudo -v || die "sudo failed"
    # Ctrl-C stops the running step too (background jobs ignore SIGINT); on exit, end the keepalive below.
    trap '[ -t 1 ] && tput cnorm 2>/dev/null; echo; say "$bad" "cancelled (log: $log)"; trap - INT TERM; kill 0' INT TERM
    trap '[ -t 1 ] && tput cnorm 2>/dev/null; kill $(jobs -p) 2>/dev/null || true' EXIT
    # keep sudo's timestamp fresh while steps run behind the spinner
    while kill -0 $$ 2>/dev/null; do sudo -n true 2>/dev/null; sleep 50; done &
fi
SECONDS=0
for ((s = 0; s < ${#steps[@]}; s += 2)); do run_step $((s / 2 + 1)) "${steps[s]}" "${steps[s + 1]}"; done
finish
