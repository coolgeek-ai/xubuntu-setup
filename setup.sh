#!/usr/bin/env bash
# Xubuntu setup: system upgrade, KVM/libvirt, Kali-style ZSH and Xfce desktop.
# Run as a normal user (the script calls sudo itself).
set -Eeuo pipefail

# Official Kali repository. Its latest packages are unpacked; no apt source is added.
KALI_MIRROR="https://kali.download/kali"

PACKAGES=(
  qemu-system-x86 libvirt-clients libvirt-daemon-system bridge-utils
  libguestfs-tools genisoimage virtinst libosinfo-bin virt-manager
  dnsmasq-base iptables
  git curl ca-certificates zsh zsh-syntax-highlighting zsh-autosuggestions
  fonts-firacode fonts-cantarell
  # Kali desktop: terminals, panel plugins, theme engines
  xfce4-terminal qterminal mousepad xfconf xz-utils
  xfce4-whiskermenu-plugin xfce4-genmon-plugin xfce4-cpugraph-plugin
  xfce4-pulseaudio-plugin xfce4-power-manager-plugins
  gtk2-engines-pixbuf adwaita-icon-theme qt5ct
)

# Wait for background updates to release the apt lock, and never stop for prompts.
APT=(sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a apt-get
  -o DPkg::Lock::Timeout=600
  -o Dpkg::Options::=--force-confdef
  -o Dpkg::Options::=--force-confold)

TMP_DIR=""
KALI_ROOT=""
SUDO_PID=""
WARNINGS=()

log()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
warn() { printf '\033[1;33mWARNING:\033[0m %s\n' "$*" >&2; WARNINGS+=("$*"); }

cleanup() {
  [[ -z "$SUDO_PID" ]] || kill "$SUDO_PID" 2>/dev/null || true
  [[ -z "$TMP_DIR" ]] || rm -rf -- "$TMP_DIR"
}

preflight() {
  [[ $EUID -ne 0 ]] || die "Do not run as root or with sudo. Run as your normal user."
  command -v apt-get >/dev/null || die "apt-get not found (Ubuntu/Debian only)."
  command -v sudo >/dev/null || die "sudo not found."
  USER_NAME="$(id -un)"
  sudo -v || die "sudo authentication failed."

  # Keep sudo alive so a long upgrade does not stop to ask for the password again.
  ( while sleep 50; do sudo -n -v || exit; done ) >/dev/null 2>&1 &
  SUDO_PID=$!
}

upgrade_system() {
  log "Upgrading system"
  "${APT[@]}" update
  "${APT[@]}" full-upgrade -y
}

install_packages() {
  log "Installing virtualization and core packages"
  "${APT[@]}" install -y "${PACKAGES[@]}"
}

configure_libvirt() {
  log "Configuring libvirt"
  sudo usermod -aG kvm,libvirt "$USER_NAME"
  sudo systemctl enable --now libvirtd
  sudo systemctl restart libvirtd

  local virsh=(sudo env LC_ALL=C virsh -c qemu:///system)

  if ! "${virsh[@]}" net-info default >/dev/null 2>&1; then
    "${virsh[@]}" net-define /usr/share/libvirt/networks/default.xml
  fi
  "${virsh[@]}" net-autostart default

  local info
  info="$("${virsh[@]}" net-info default)"
  if ! grep -Eq '^Active:[[:space:]]+yes' <<<"$info"; then
    # Not fatal: this fails inside a VM whose host already uses 192.168.122.0/24.
    "${virsh[@]}" net-start default ||
      warn "libvirt default network did not start. Reboot, then run: sudo virsh net-start default"
  fi
}

# pkg_field PACKAGE FIELD
pkg_field() {
  awk -v pkg="$1" -v key="$2:" '
    $1=="Package:" {hit=($2==pkg)}
    hit && $1==key {sub(/^[^ ]+ /, ""); print; exit}' "$TMP_DIR/Packages"
}

fetch_package() {
  local path sum deb="$TMP_DIR/$1.deb"
  path="$(pkg_field "$1" Filename)"
  sum="$(pkg_field "$1" SHA256)"
  [[ -n $path && -n $sum ]] || die "Package $1 not found in the Kali repository."
  log "Downloading $1 $(pkg_field "$1" Version)"
  curl -fsSL "$KALI_MIRROR/$path" -o "$deb"
  echo "$sum  $deb" | sha256sum -c --quiet
  dpkg-deb -x "$deb" "$KALI_ROOT"
}

# Download everything first, so a network error leaves your config untouched.
fetch_kali() {
  log "Fetching the latest Kali look"
  TMP_DIR="$(mktemp -d)"
  KALI_ROOT="$TMP_DIR/root"
  curl -fsSL "$KALI_MIRROR/dists/kali-rolling/main/binary-amd64/Packages.xz" -o "$TMP_DIR/Packages.xz"
  xz -d "$TMP_DIR/Packages.xz"

  local wallpaper
  wallpaper="$(pkg_field kali-themes-common Depends | grep -o 'kali-wallpapers-20[0-9.]*' | head -n 1)" ||
    die "Cannot determine the current Kali wallpaper package."
  local pkg
  for pkg in kali-defaults kali-themes-common kali-themes "$wallpaper"; do
    fetch_package "$pkg"
  done

  # Kali installs some config files through a diversion; put them in their final place.
  if [[ -d $KALI_ROOT/usr/share/kali-themes/etc ]]; then
    mkdir -p "$KALI_ROOT/etc"
    cp -a "$KALI_ROOT/usr/share/kali-themes/etc/." "$KALI_ROOT/etc/"
  fi
}

configure_zsh() {
  log "Applying Kali ZSH configuration"
  local zshrc="$KALI_ROOT/etc/skel/.zshrc"
  [[ -f $zshrc ]] || die "Kali .zshrc not found."

  if [[ -f "$HOME/.zshrc" ]] && ! cmp -s "$zshrc" "$HOME/.zshrc"; then
    local backup
    backup="$HOME/.zshrc.bak.$(date +%Y%m%d-%H%M%S)"
    cp -- "$HOME/.zshrc" "$backup"
    log "Existing .zshrc backed up to $backup"
  fi
  install -m 644 "$zshrc" "$HOME/.zshrc"

  sudo chsh -s "$(command -v zsh)" "$USER_NAME"
}

install_kali_files() {
  log "Installing Kali themes, icons and wallpapers"
  sudo cp -a --remove-destination --no-preserve=ownership "$KALI_ROOT/usr/share/." /usr/share/
  # Helper scripts used by panel items.
  if [[ -d $KALI_ROOT/usr/bin ]]; then
    sudo cp -a --no-preserve=ownership "$KALI_ROOT/usr/bin/." /usr/local/bin/
  fi
  sudo gtk-update-icon-cache -f /usr/share/icons/Flat-Remix-Blue-Dark >/dev/null 2>&1 || true

  # Qt color files, in case Kali only ships the Qt6 ones.
  if [[ -d $KALI_ROOT/usr/share/qt6ct/colors && ! -d $KALI_ROOT/usr/share/qt5ct/colors ]]; then
    sudo mkdir -p /usr/share/qt5ct/colors
    sudo cp -a --no-preserve=ownership "$KALI_ROOT/usr/share/qt6ct/colors/." /usr/share/qt5ct/colors/
  fi

  # Kali may ship color schemes for another Qt version than Ubuntu's QTerminal.
  local scheme dir
  for scheme in "$KALI_ROOT"/usr/share/qtermwidget*/color-schemes/Kali*; do
    [[ -e $scheme ]] || continue
    for dir in /usr/share/qtermwidget5/color-schemes /usr/share/qtermwidget6/color-schemes; do
      sudo install -D -m 644 "$scheme" "$dir/${scheme##*/}"
    done
  done
}

# QTerminal is Kali's default terminal: use Kali's own settings for it.
configure_qterminal() {
  local conf="$1" dir ini
  mkdir -p "$conf/qterminal.org"
  ini="$conf/qterminal.org/qterminal.ini"
  [[ ! -f $ini ]] || cp -- "$ini" "$ini.bak.$(date +%Y%m%d-%H%M%S)"

  local source_ini=""
  for dir in "$KALI_ROOT/etc/skel/.config" "$KALI_ROOT/etc/xdg"; do
    if [[ -f $dir/qterminal.org/qterminal.ini ]]; then
      source_ini="$dir/qterminal.org/qterminal.ini"
      break
    fi
  done
  if [[ -n $source_ini ]]; then
    cp "$source_ini" "$ini"
  else
    warn "Kali QTerminal config not found; using basic Kali values."
    printf '%s\n' '[General]' colorScheme=Kali-Dark fontFamily=FiraCode fontSize=10 \
      TerminalMargin=5 '' '[MainWindow]' ApplicationTransparency=5 >"$ini"
  fi

  # Qt styling (menus, tabs, dialogs). Ubuntu's QTerminal may need qt5ct.
  for dir in qt5ct qt6ct; do
    [[ ! -d $KALI_ROOT/etc/xdg/$dir ]] || cp -a "$KALI_ROOT/etc/xdg/$dir" "$conf/"
  done
  if [[ ! -f $conf/qt5ct/qt5ct.conf && -f $conf/qt6ct/qt6ct.conf ]]; then
    mkdir -p "$conf/qt5ct"
    sed 's/qt6ct/qt5ct/g' "$conf/qt6ct/qt6ct.conf" >"$conf/qt5ct/qt5ct.conf"
  fi
  grep -qs '^export QT_QPA_PLATFORMTHEME=' "$HOME/.xsessionrc" ||
    echo 'export QT_QPA_PLATFORMTHEME=qt5ct' >>"$HOME/.xsessionrc"

  # Make QTerminal the default terminal (Ctrl+Alt+T, panel, menus).
  mkdir -p "$conf/xfce4"
  touch "$conf/xfce4/helpers.rc"
  sed -i '/^TerminalEmulator=/d' "$conf/xfce4/helpers.rc"
  echo 'TerminalEmulator=qterminal' >>"$conf/xfce4/helpers.rc"
  sudo update-alternatives --set x-terminal-emulator /usr/bin/qterminal ||
    warn "Could not set QTerminal as x-terminal-emulator."
}

find_wallpaper() {
  local f="/usr/share/backgrounds/kali-16x9/default"
  if [[ ! -e $f && -d $KALI_ROOT/usr/share/backgrounds ]]; then
    f="$(cd "$KALI_ROOT" && find usr/share/backgrounds -type f \( -name '*.png' -o -name '*.jpg' \) \
      -printf '%s /%p\n' | sort -rn | awk 'NR==1 {print $2}')"
  fi
  [[ -e $f ]] && printf '%s' "$f"
}

# xset CHANNEL PROPERTY TYPE VALUE
xset() {
  xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4" || warn "Could not set $1 $2"
}

configure_desktop() {
  log "Applying Kali desktop look"
  local repo="$KALI_ROOT"
  local conf="${XDG_CONFIG_HOME:-$HOME/.config}"
  local xml="$conf/xfce4/xfconf/xfce-perchannel-xml"

  install_kali_files

  if [[ -z ${DISPLAY:-}${WAYLAND_DISPLAY:-} || -z ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    warn "No desktop session detected. Run the script again in a terminal inside Xfce."
    return 0
  fi

  if [[ -d $conf/xfce4 ]]; then
    local backup
    backup="$conf/xfce4.bak.$(date +%Y%m%d-%H%M%S)"
    cp -a "$conf/xfce4" "$backup"
    log "Xfce settings backed up to $backup"
  fi

  # Stop the panel so it does not overwrite the new layout.
  xfce4-panel --quit >/dev/null 2>&1 || true
  mkdir -p "$xml"

  # Kali's own defaults. Written per user because Xubuntu defaults override /etc/xdg.
  if [[ -d $repo/etc/skel/.config ]]; then
    cp -a "$repo/etc/skel/.config/." "$conf/"
  fi
  if [[ -d $repo/etc/xdg/xfce4 ]]; then
    local item
    for item in helpers.rc terminal whiskermenu; do
      [[ ! -e $repo/etc/xdg/xfce4/$item ]] || cp -a "$repo/etc/xdg/xfce4/$item" "$conf/xfce4/"
    done
    [[ ! -d $repo/etc/xdg/xfce4/xfconf/xfce-perchannel-xml ]] ||
      cp -a "$repo/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/." "$xml/"
  fi
  if [[ -f $repo/etc/xdg/xfce4/panel/default.xml ]]; then
    cp "$repo/etc/xdg/xfce4/panel/default.xml" "$xml/xfce4-panel.xml"
  else
    warn "Kali panel layout not found upstream; panel left unchanged."
  fi
  configure_qterminal "$conf"

  # Restart the settings daemon so it reads the new files.
  pkill -u "$USER_NAME" -x xfconfd || true

  xset xsettings /Net/ThemeName string Kali-Dark
  xset xsettings /Net/IconThemeName string Flat-Remix-Blue-Dark
  xset xsettings /Gtk/CursorThemeName string Adwaita
  xset xsettings /Gtk/FontName string "Cantarell 11"
  xset xsettings /Gtk/MonospaceFontName string "Fira Code Medium 10"
  xset xfwm4 /general/theme string Kali-Dark

  # xfce4-terminal: the "Kali" color preset.
  local preset="$repo/usr/share/xfce4/terminal/colorschemes/Kali.theme" palette=""
  [[ ! -f $preset ]] || palette="$(sed -n 's/^ColorPalette=//p' "$preset")"
  if [[ -n $palette ]]; then
    xset xfce4-terminal /color-palette string "$palette"
    xset xfce4-terminal /color-use-theme bool true
  else
    warn "Kali terminal preset not found; choose it in Terminal preferences."
  fi
  xset xfce4-terminal /font-use-system bool true

  gsettings set org.xfce.mousepad.preferences.view color-scheme Kali-Dark 2>/dev/null || true

  local wall prop monitor
  if wall="$(find_wallpaper)"; then
    {
      xfconf-query -c xfce4-desktop -l 2>/dev/null | grep '/last-image$' || true
      if command -v xrandr >/dev/null; then
        xrandr --query | awk '/ connected/ {print $1}' | while read -r monitor; do
          printf '/backdrop/screen0/monitor%s/workspace0/last-image\n' "$monitor"
        done
      fi
    } | sort -u | while read -r prop; do
      xset xfce4-desktop "$prop" string "$wall"
    done
    xfdesktop --reload >/dev/null 2>&1 || true
  fi

  setsid -f xfce4-panel >/dev/null 2>&1 || warn "Panel will start after reboot."
}

main() {
  trap cleanup EXIT
  trap 'die "Failed at line $LINENO: $BASH_COMMAND"' ERR

  preflight
  upgrade_system
  install_packages
  configure_libvirt
  fetch_kali
  configure_zsh
  configure_desktop

  if ((${#WARNINGS[@]})); then
    log "Finished with warnings:"
    printf '  - %s\n' "${WARNINGS[@]}"
  fi

  log "Done. Please reboot (or log out and back in) to apply group and shell changes."
}

# Wrapped in main so a partially downloaded script does nothing.
main "$@"
