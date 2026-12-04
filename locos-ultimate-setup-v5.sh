#!/usr/bin/env bash
# Loc-OS Ultimate Setup — LXDE / Devuan / Debian
# Safe, reversible workstation setup for low-resource hardware.
set -Eeuo pipefail
IFS=$'\n\t'

readonly APP='Loc-OS Ultimate Setup'
readonly VERSION='5.0.0'
readonly BACKUP_ROOT="$HOME/.local/share/locos-ultimate-backups"
readonly STAMP="$(date +%Y%m%d-%H%M%S)"
readonly BACKUP_DIR="$BACKUP_ROOT/$STAMP"
readonly USER_BIN="$HOME/.local/bin"
readonly USER_SHARE="$HOME/.local/share"
readonly USER_CONFIG="$HOME/.config"
readonly WALL_DIR="$USER_SHARE/backgrounds/locos-dracula"
readonly PYENV_DIR="$USER_SHARE/venvs/python-tools"
readonly SYSTEM_WALL_DIR='/usr/local/share/backgrounds/locos-ultimate'
readonly GREETER_CONF='/etc/lightdm/lightdm-gtk-greeter.conf'
readonly LIGHTDM_CONF='/etc/lightdm/lightdm.conf'
readonly DEFAULT_DM='/etc/X11/default-display-manager'

C_RED='\033[0;31m'; C_GREEN='\033[0;32m'; C_YELLOW='\033[0;33m'; C_CYAN='\033[0;36m'; C_RESET='\033[0m'
log(){ printf "${C_CYAN}[%s]${C_RESET} %s\n" "$APP" "$*"; }
ok(){ printf "${C_GREEN}[OK]${C_RESET} %s\n" "$*"; }
warn(){ printf "${C_YELLOW}[AVISO]${C_RESET} %s\n" "$*" >&2; }
fail(){ printf "${C_RED}[ERRO]${C_RESET} %s\n" "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || fail 'Execute como usuário normal, sem sudo: bash locos-ultimate-setup.sh'
command -v apt-get >/dev/null 2>&1 || fail 'Este instalador exige APT (Loc-OS/Devuan/Debian).'
command -v sudo >/dev/null 2>&1 || fail 'O comando sudo não foi encontrado.'
[[ -n "${DISPLAY:-}" ]] || warn 'DISPLAY não definido; configurações de monitor serão detectadas por xrandr se possível.'

mkdir -p "$BACKUP_DIR" "$USER_BIN" "$WALL_DIR" "$USER_CONFIG/autostart"
log "Versão $VERSION — backup: $BACKUP_DIR"

backup_path(){
  local src="$1" dst
  [[ -e "$src" ]] || return 0
  dst="$BACKUP_DIR$src"
  sudo mkdir -p "$(dirname "$dst")" 2>/dev/null || mkdir -p "$(dirname "$dst")"
  if [[ -w "$(dirname "$dst")" ]]; then cp -a "$src" "$dst"; else sudo cp -a "$src" "$dst"; fi
}
backup_user(){
  local src="$1"
  [[ -e "$src" ]] || return 0
  mkdir -p "$BACKUP_DIR$(dirname "$src")"
  cp -a "$src" "$BACKUP_DIR$src"
}

# Capture current state before changing anything.
for p in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/lxsession/LXDE/desktop.conf" \
         "$HOME/.config/lxsession/LXDE/autostart" "$HOME/.config/zed/settings.json" \
         "$HOME/.config/plank/dock1/settings" "$HOME/.gtkrc-2.0" \
         "$HOME/.config/openbox/rc.xml" "$HOME/.Xresources" \
         "$HOME/.config/lxterminal/lxterminal.conf" \
         "$HOME/.config/pcmanfm/LXDE/pcmanfm.conf" \
         "$HOME/.config/dunst/dunstrc" \
         "$HOME/.config/lxpanel/LXDE/panels/panel"; do backup_user "$p"; done
for p in /etc/lxdm/lxdm.conf /etc/lightdm /etc/X11/default-display-manager /etc/gtk-2.0/gtkrc /etc/apt/sources.list.d; do backup_path "$p"; done
if command -v xrandr >/dev/null 2>&1; then xrandr --query > "$BACKUP_DIR/xrandr-before.txt" 2>&1 || true; fi

# Detect the currently connected external display. The laptop panel is treated as monitor 1.
INTERNAL_OUTPUT=''
EXTERNAL_OUTPUT=''
CONNECTED_OUTPUTS=()
if command -v xrandr >/dev/null 2>&1 && [[ -n "${DISPLAY:-}" ]]; then
  mapfile -t CONNECTED_OUTPUTS < <(xrandr --query | awk '$2=="connected" {print $1}')
  for output in "${CONNECTED_OUTPUTS[@]:-}"; do
    if [[ "$output" =~ ^(eDP|EDP|LVDS|DSI) ]]; then INTERNAL_OUTPUT="$output"; else EXTERNAL_OUTPUT="$output"; fi
  done
fi
if [[ -z "$INTERNAL_OUTPUT" && ${#CONNECTED_OUTPUTS[@]} -gt 0 ]]; then INTERNAL_OUTPUT="${CONNECTED_OUTPUTS[0]}"; fi
if [[ -z "$EXTERNAL_OUTPUT" && ${#CONNECTED_OUTPUTS[@]} -gt 1 ]]; then EXTERNAL_OUTPUT="${CONNECTED_OUTPUTS[1]}"; fi
if [[ -z "$EXTERNAL_OUTPUT" ]]; then warn 'Não consegui identificar o monitor externo agora. O login ficará no monitor principal padrão; o script de inicialização tentará detectar novamente.'; fi

log 'Selecionando LightDM como gerenciador de login e atualizando APT...'
if command -v debconf-set-selections >/dev/null 2>&1; then
  printf 'lightdm shared/default-x-display-manager select lightdm\n' | sudo debconf-set-selections
fi
sudo apt-get update
# Prevent package post-install scripts from replacing the active greeter mid-session.
POLICY_CREATED=0
TMP_DIR=''
cleanup(){
  if [[ "${POLICY_CREATED:-0}" == 1 ]]; then sudo rm -f /usr/sbin/policy-rc.d 2>/dev/null || true; fi
  if [[ -n "${TMP_DIR:-}" ]]; then rm -rf "$TMP_DIR"; fi
}
trap cleanup EXIT
if [[ ! -e /usr/sbin/policy-rc.d ]]; then
  printf '#!/bin/sh\nexit 101\n' | sudo tee /usr/sbin/policy-rc.d >/dev/null
  sudo chmod 0755 /usr/sbin/policy-rc.d
  POLICY_CREATED=1
fi
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
  ca-certificates curl wget git unzip xz-utils \
  x11-xserver-utils feh imagemagick \
  lightdm lightdm-gtk-greeter \
  lxappearance papirus-icon-theme \
  gtk2-engines-murrine gtk2-engines-pixbuf gnome-themes-extra \
  plank picom \
  fonts-dejavu-core fonts-liberation2 \
  python3 python3-pip python3-venv python3-tk python3-dev python3-setuptools \
  build-essential pkg-config \
  htop btop tree ripgrep fd-find bat jq \
  lxterminal pcmanfm lxpanel openbox obconf dunst arandr \
  xfce4-power-manager xclip xsel fonts-firacode \
  sqlite3 sqlitebrowser meld shellcheck gdb make cmake ninja-build \
  xdg-utils desktop-file-utils
if [[ "$POLICY_CREATED" == 1 ]]; then sudo rm -f /usr/sbin/policy-rc.d; POLICY_CREATED=0; fi

# Download official Dracula GTK and wallpaper projects from GitHub.
TMP_DIR="$(mktemp -d)"
log 'Baixando tema GTK e wallpapers Dracula do GitHub...'
if git clone --depth 1 https://github.com/dracula/gtk.git "$TMP_DIR/dracula-gtk"; then
  sudo install -d /usr/share/themes/Dracula
  sudo cp -a "$TMP_DIR/dracula-gtk/." /usr/share/themes/Dracula/
  ok 'Tema Dracula GTK instalado.'
else
  warn 'Não foi possível baixar Dracula GTK; mantendo o tema anterior.'
fi
if git clone --depth 1 https://github.com/dracula/wallpaper.git "$TMP_DIR/dracula-wallpaper"; then
  mapfile -t WALLS < <(find "$TMP_DIR/dracula-wallpaper" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) | sort)
  if ((${#WALLS[@]} >= 2)); then
    install -m 0644 "${WALLS[0]}" "$WALL_DIR/monitor-1.${WALLS[0]##*.}"
    install -m 0644 "${WALLS[1]}" "$WALL_DIR/monitor-2.${WALLS[1]##*.}"
  elif ((${#WALLS[@]} == 1)); then
    install -m 0644 "${WALLS[0]}" "$WALL_DIR/monitor-1.${WALLS[0]##*.}"
    cp -f "$WALL_DIR/monitor-1.${WALLS[0]##*.}" "$WALL_DIR/monitor-2.${WALLS[0]##*.}"
  fi
  ok 'Wallpapers Dracula baixados.'
else
  warn 'Download de wallpapers falhou; será usado fundo sólido Dracula no login.'
fi

# Choose downloaded images, with a safe color fallback.
WALL1="$(find "$WALL_DIR" -maxdepth 1 -type f -name 'monitor-1.*' | sort | head -n1 || true)"
WALL2="$(find "$WALL_DIR" -maxdepth 1 -type f -name 'monitor-2.*' | sort | head -n1 || true)"
[[ -n "$WALL1" ]] || WALL1=''
[[ -n "$WALL2" ]] || WALL2="$WALL1"

# Install wallpapers system-wide for the greeter; avoid permissions problems reading HOME.
sudo install -d "$SYSTEM_WALL_DIR"
if [[ -n "$WALL1" ]]; then sudo install -m 0644 "$WALL1" "$SYSTEM_WALL_DIR/monitor-1.${WALL1##*.}"; WALL1="$SYSTEM_WALL_DIR/monitor-1.${WALL1##*.}"; fi
if [[ -n "$WALL2" ]]; then sudo install -m 0644 "$WALL2" "$SYSTEM_WALL_DIR/monitor-2.${WALL2##*.}"; WALL2="$SYSTEM_WALL_DIR/monitor-2.${WALL2##*.}"; fi

# Configure user GTK theme and icons.
mkdir -p "$USER_CONFIG/gtk-3.0"
cat > "$USER_CONFIG/gtk-3.0/settings.ini" <<'GTK3'
[Settings]
gtk-theme-name=Dracula
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=DejaVu Sans 10
gtk-cursor-theme-name=Adwaita
gtk-cursor-theme-size=24
gtk-application-prefer-dark-theme=1
GTK3
cat > "$HOME/.gtkrc-2.0" <<'GTK2'
include "/usr/share/themes/Dracula/gtk-2.0/gtkrc"
gtk-icon-theme-name="Papirus-Dark"
gtk-font-name="DejaVu Sans 10"
GTK2

# Make LXDE use the selected icon theme and keep the user's current desktop wallpaper.
mkdir -p "$USER_CONFIG/lxsession/LXDE"
if [[ -f "$USER_CONFIG/lxsession/LXDE/desktop.conf" ]]; then
  sed -i '/^i[0-9]*\/wallpaper=/d' "$USER_CONFIG/lxsession/LXDE/desktop.conf" || true
fi

# LightDM's GTK greeter supports per-monitor backgrounds and active-monitor.
# This replaces LXDM but leaves its config backed up and available for rollback.
if [[ -f "$GREETER_CONF" ]]; then sudo cp -a "$GREETER_CONF" "$BACKUP_DIR/lightdm-gtk-greeter.conf.before"; fi
if [[ -f "$LIGHTDM_CONF" ]]; then sudo cp -a "$LIGHTDM_CONF" "$BACKUP_DIR/lightdm.conf.before"; fi
sudo install -d /etc/lightdm
{
  printf '[greeter]\n'
  printf 'theme-name=Dracula\n'
  printf 'icon-theme-name=Papirus-Dark\n'
  printf 'cursor-theme-name=Adwaita\n'
  printf 'cursor-theme-size=24\n'
  printf 'font-name=DejaVu Sans 11\n'
  printf 'background=%s\n' "${WALL2:-#282a36}"
  printf 'user-background=false\n'
  printf 'active-monitor=%s\n' "${EXTERNAL_OUTPUT:-0}"
  printf 'position=50%% 48%%\n'
  printf 'indicators=~host;~spacer;~clock;~spacer;~session;~language;~a11y;~power\n'
  printf 'clock-format=%%a, %%d %%b  %%H:%%M\n'
  if [[ -n "$INTERNAL_OUTPUT" && -n "$WALL1" ]]; then
    printf '\n[monitor: %s]\nbackground=%s\nuser-background=false\nlaptop=true\n' "$INTERNAL_OUTPUT" "$WALL1"
  fi
  if [[ -n "$EXTERNAL_OUTPUT" && -n "$WALL2" ]]; then
    printf '\n[monitor: %s]\nbackground=%s\nuser-background=false\n' "$EXTERNAL_OUTPUT" "$WALL2"
  fi
} | sudo tee "$GREETER_CONF" >/dev/null

# LightDM display setup: set external screen primary without disabling the laptop panel.
sudo tee /usr/local/sbin/locos-lightdm-display-setup >/dev/null <<'DISPLAY'
#!/bin/sh
# Called by LightDM before its greeter; keep both screens enabled.
XRANDR="$(command -v xrandr 2>/dev/null || echo /usr/bin/xrandr)"
[ -x "$XRANDR" ] || exit 0
EXTERNAL="$("$XRANDR" --query 2>/dev/null | awk '$2=="connected" && $1 !~ /^(eDP|EDP|LVDS|DSI)/ {print $1; exit}')"
if [ -n "$EXTERNAL" ]; then "$XRANDR" --output "$EXTERNAL" --primary >/dev/null 2>&1 || true; fi
exit 0
DISPLAY
sudo chmod 0755 /usr/local/sbin/locos-lightdm-display-setup
if sudo grep -q '^\[Seat:\*\]' "$LIGHTDM_CONF" 2>/dev/null; then
  sudo sed -i '/^\[Seat:\*\]/a display-setup-script=/usr/local/sbin/locos-lightdm-display-setup' "$LIGHTDM_CONF"
else
  printf '\n[Seat:*]\ndisplay-setup-script=/usr/local/sbin/locos-lightdm-display-setup\n' | sudo tee -a "$LIGHTDM_CONF" >/dev/null
fi

# Configure LightDM as default using Debian/Devuan's debconf selection.
if command -v debconf-set-selections >/dev/null 2>&1; then
  printf 'lightdm shared/default-x-display-manager select lightdm\n' | sudo debconf-set-selections
fi
printf '/usr/sbin/lightdm\n' | sudo tee "$DEFAULT_DM" >/dev/null
sudo update-rc.d lightdm defaults >/dev/null 2>&1 || true
sudo update-rc.d lxdm disable >/dev/null 2>&1 || true

# A session startup script retries PCManFM desktop initialization after LXDE starts.
sudo tee /usr/local/bin/locos-desktop-refresh >/dev/null <<'DESKTOP'
#!/bin/sh
# Fix PCManFM desktop wallpaper timing on slower machines.
LOG="$HOME/.cache/locos-desktop-refresh.log"
mkdir -p "$HOME/.cache"
exec >>"$LOG" 2>&1
sleep 3
if command -v pcmanfm >/dev/null 2>&1; then
  pcmanfm --desktop-off >/dev/null 2>&1 || true
  sleep 1
  pcmanfm --desktop >/dev/null 2>&1 || true
fi
DESKTOP
sudo chmod 0755 /usr/local/bin/locos-desktop-refresh
cat > "$USER_CONFIG/autostart/locos-desktop-refresh.desktop" <<'AUTOSTART'
[Desktop Entry]
Type=Application
Name=PCManFM Desktop Refresh
Comment=Initialize the desktop wallpaper after LXDE startup
Exec=/usr/local/bin/locos-desktop-refresh
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
NoDisplay=true
AUTOSTART

# Start Plank after display layout is settled; it follows the primary output.
cat > "$USER_BIN/locos-start-plank" <<'PLANK'
#!/bin/sh
sleep 5
if command -v xrandr >/dev/null 2>&1; then
  EXT="$(xrandr --query | awk '$2=="connected" && $1 !~ /^(eDP|EDP|LVDS|DSI)/ {print $1; exit}')"
  [ -n "$EXT" ] && xrandr --output "$EXT" --primary >/dev/null 2>&1 || true
fi
exec plank
PLANK
chmod 0755 "$USER_BIN/locos-start-plank"
cat > "$USER_CONFIG/autostart/locos-plank.desktop" <<EOFPLANK
[Desktop Entry]
Type=Application
Name=Plank Dock
Comment=Minimal dock on the external primary monitor
Exec=$USER_BIN/locos-start-plank
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
EOFPLANK
if command -v gsettings >/dev/null 2>&1; then
  PLANK_SCHEMA='net.launchpad.plank.dock.settings'
  if gsettings list-schemas 2>/dev/null | grep -qx "$PLANK_SCHEMA"; then
    gsettings set "$PLANK_SCHEMA" icon-size 44 >/dev/null 2>&1 || true
    gsettings set "$PLANK_SCHEMA" position 'bottom' >/dev/null 2>&1 || true
    gsettings set "$PLANK_SCHEMA" alignment 'center' >/dev/null 2>&1 || true
    gsettings set "$PLANK_SCHEMA" hide-mode 'intelligent' >/dev/null 2>&1 || true
    gsettings set "$PLANK_SCHEMA" theme 'Gtk+' >/dev/null 2>&1 || true
  fi
fi

# Conservative compositor: disable shadows/blur to avoid overloading the Atom CPU.
mkdir -p "$USER_CONFIG/picom"
cat > "$USER_CONFIG/picom/picom.conf" <<'PICOM'
backend = "xrender";
vsync = false;
shadow = false;
fading = false;
active-opacity = 1.0;
inactive-opacity = 0.96;
frame-opacity = 1.0;
PICOM
cat > "$USER_CONFIG/autostart/locos-picom.desktop" <<'PICOMDESK'
[Desktop Entry]
Type=Application
Name=Picom compositor
Exec=picom --config $HOME/.config/picom/picom.conf
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
PICOMDESK

# Python tools live in an isolated venv; never inject pip packages into system Python.
log 'Preparando ambiente virtual de ferramentas Python...'
python3 -m venv "$PYENV_DIR"
"$PYENV_DIR/bin/python" -m pip install --upgrade pip wheel setuptools
"$PYENV_DIR/bin/python" -m pip install \
  ruff black pytest mypy basedpyright debugpy \
  requests httpx beautifulsoup4 python-dotenv rich pillow sqlalchemy || \
  warn 'Algumas bibliotecas Python não puderam ser instaladas; confira o ambiente virtual.'
cat > "$USER_BIN/python-tools" <<EOFTOOLS
#!/bin/sh
exec "$PYENV_DIR/bin/python" "\$@"
EOFTOOLS
cat > "$USER_BIN/python-tools-pip" <<EOFPIP
#!/bin/sh
exec "$PYENV_DIR/bin/python" -m pip "\$@"
EOFPIP
chmod 0755 "$USER_BIN/python-tools" "$USER_BIN/python-tools-pip"

# Zed: auto-install editor add-ons and enable built-in Python tooling.
ZED_SETTINGS="$USER_CONFIG/zed/settings.json"
mkdir -p "$(dirname "$ZED_SETTINGS")"
if command -v python3 >/dev/null 2>&1; then
  python3 - "$ZED_SETTINGS" <<'PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
try:
    data = json.loads(p.read_text()) if p.exists() else {}
except Exception:
    backup = p.with_suffix('.json.before-locos')
    if p.exists(): backup.write_text(p.read_text())
    data = {}
ext = data.setdefault('auto_install_extensions', {})
if not isinstance(ext, dict):
    ext = {}
    data['auto_install_extensions'] = ext
for name in ('toml', 'html', 'json', 'markdown', 'dockerfile', 'git-firefly', 'dracula'):
    ext[name] = True
data.setdefault('languages', {}).setdefault('Python', {})['language_servers'] = ['basedpyright', 'ruff', '...']
data['languages']['Python']['format_on_save'] = 'on'
data['languages']['Python']['formatter'] = {'language_server': {'name': 'ruff'}}
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(data, indent=2) + '\n')
PY
fi

# Install Brave only on supported 64-bit Intel/AMD systems, using Brave's official repository.
ARCH="$(dpkg --print-architecture 2>/dev/null || uname -m)"
if [[ ( "$ARCH" == 'amd64' || "$ARCH" == 'x86_64' ) && $(grep -Eci '(^| )ssse3( |$)' /proc/cpuinfo 2>/dev/null || true) -gt 0 ]]; then
  log 'Instalando Brave pelo repositório oficial...'
  # Brave requires a 64-bit Intel/AMD CPU with SSSE3 support.
  sudo install -d -m 0755 /usr/share/keyrings
  if curl -fsSL https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg -o "$TMP_DIR/brave-keyring.gpg"; then
    sudo install -m 0644 "$TMP_DIR/brave-keyring.gpg" /usr/share/keyrings/brave-browser-archive-keyring.gpg
    curl -fsSL https://brave-browser-apt-release.s3.brave.com/brave-browser.sources -o "$TMP_DIR/brave-browser.sources"
    sudo install -m 0644 "$TMP_DIR/brave-browser.sources" /etc/apt/sources.list.d/brave-browser-release.sources
    sudo apt-get update
    sudo apt-get install -y brave-browser || warn 'O pacote Brave não foi instalado; confira compatibilidade da versão do Loc-OS.'
  else
    warn 'Não consegui obter a chave oficial do Brave.'
  fi
else
  warn "Brave ignorado: arquitetura $ARCH ou CPU sem SSSE3. Consulte os requisitos oficiais antes de tentar instalar."
fi


# -----------------------------------------------------------------------------
# 11. Openbox: custom low-resource Dracula theme
# -----------------------------------------------------------------------------
# This creates a small Openbox theme locally instead of replacing system files.
OPENBOX_THEME_DIR="$HOME/.themes/LocOS-Dracula/openbox-3"
mkdir -p "$OPENBOX_THEME_DIR"
cat > "$OPENBOX_THEME_DIR/themerc" <<'OPENBOX_THEME'
# Loc-OS Dracula Openbox theme
# Colors based on the Dracula palette.
window.active.title.bg: Flat Solid
window.active.title.bg.color: #282a36
window.active.label.bg: Parentrelative
window.active.label.text.color: #f8f8f2
window.active.label.text.font: shadow=y:shadowtint=30:shadowoffset=1
window.active.button.unpressed.bg: Flat Solid
window.active.button.unpressed.bg.color: #44475a
window.active.button.unpressed.image.color: #f8f8f2
window.active.button.pressed.bg: Flat Solid
window.active.button.pressed.bg.color: #6272a4
window.active.button.pressed.image.color: #ffffff
window.active.button.hover.bg: Flat Solid
window.active.button.hover.bg.color: #6272a4
window.active.button.hover.image.color: #ffffff
window.active.border.color: #6272a4
window.active.client.color: #282a36
window.inactive.title.bg: Flat Solid
window.inactive.title.bg.color: #21222c
window.inactive.label.bg: Parentrelative
window.inactive.label.text.color: #bd93f9
window.inactive.button.unpressed.bg: Flat Solid
window.inactive.button.unpressed.bg.color: #343746
window.inactive.button.unpressed.image.color: #bd93f9
window.inactive.border.color: #191a21
window.inactive.client.color: #21222c
menu.title.bg: Flat Solid
menu.title.bg.color: #282a36
menu.title.text.color: #bd93f9
menu.items.bg: Flat Solid
menu.items.bg.color: #21222c
menu.items.text.color: #f8f8f2
menu.items.disabled.text.color: #6272a4
menu.items.active.bg: Flat Solid
menu.items.active.bg.color: #44475a
menu.items.active.text.color: #50fa7b
menu.border.color: #6272a4
menu.separator.color: #44475a
gpadding: 4
window.handle.width: 4
window.client.padding.width: 0
window.client.padding.height: 0
border.width: 2
padding.width: 6
padding.height: 4

# On-screen resize grips and menu borders
window.active.grip.bg: Flat Solid
window.active.grip.bg.color: #6272a4
window.inactive.grip.bg: Flat Solid
window.inactive.grip.bg.color: #343746
OPENBOX_THEME

# Select the custom theme in Openbox's rc.xml without replacing other settings.
OPENBOX_RC="$HOME/.config/openbox/rc.xml"
mkdir -p "$(dirname "$OPENBOX_RC")"
if [[ ! -f "$OPENBOX_RC" ]]; then
  if [[ -f /etc/xdg/openbox/rc.xml ]]; then cp /etc/xdg/openbox/rc.xml "$OPENBOX_RC"; fi
fi
if [[ -f "$OPENBOX_RC" ]] && command -v python3 >/dev/null 2>&1; then
  python3 - "$OPENBOX_RC" <<'OPENBOX_PY'
import sys
import xml.etree.ElementTree as ET
p = sys.argv[1]
try:
    tree = ET.parse(p)
    root = tree.getroot()
    theme = root.find('./theme')
    if theme is None:
        theme = ET.SubElement(root, 'theme')
    name = theme.find('name')
    if name is None:
        name = ET.SubElement(theme, 'name')
    name.text = 'LocOS-Dracula'
    tree.write(p, encoding='utf-8', xml_declaration=True)
except Exception as exc:
    print(f'Não foi possível ajustar rc.xml: {exc}')
OPENBOX_PY
fi

# -----------------------------------------------------------------------------
# 12. LXTerminal: readable Dracula palette and compact typography
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/lxterminal"
if [[ -f "$HOME/.config/lxterminal/lxterminal.conf" ]]; then
  cp -a "$HOME/.config/lxterminal/lxterminal.conf" "$BACKUP_DIR/lxterminal.conf.before" 2>/dev/null || true
fi
cat > "$HOME/.config/lxterminal/lxterminal.conf" <<'LXTERM'
[general]
fontname=DejaVu Sans Mono 10
selbackcolor=#44475a
selforecolor=#f8f8f2
bgcolor=#282a36
fgcolor=#f8f8f2
palette=#21222c;#ff5555;#50fa7b;#f1fa8c;#bd93f9;#ff79c6;#8be9fd;#f8f8f2;#6272a4;#ff6e6e;#69ff94;#ffffa5;#d6acff;#ff92df;#a4ffff;#ffffff

[shortcut]
LXTERM

# -----------------------------------------------------------------------------
# 13. GTK, Xresources, cursor and font rendering
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/fontconfig" "$HOME/.config/gtk-2.0" "$HOME/.config/gtk-3.0"
cat > "$HOME/.Xresources" <<'XRES'
! Loc-OS Dracula Xresources
Xft.dpi: 96
Xft.antialias: true
Xft.hinting: true
Xft.hintstyle: hintslight
Xft.rgba: rgb
XTerm*background: #282a36
XTerm*foreground: #f8f8f2
XTerm*cursorColor: #f8f8f2
XTerm*color0: #21222c
XTerm*color1: #ff5555
XTerm*color2: #50fa7b
XTerm*color3: #f1fa8c
XTerm*color4: #bd93f9
XTerm*color5: #ff79c6
XTerm*color6: #8be9fd
XTerm*color7: #f8f8f2
XRES
if command -v xrdb >/dev/null 2>&1 && [[ -n "${DISPLAY:-}" ]]; then xrdb -merge "$HOME/.Xresources" >/dev/null 2>&1 || true; fi

# -----------------------------------------------------------------------------
# 14. PCManFM: theme, thumbnails and desktop preferences
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/pcmanfm/LXDE"
PCMANFM_CONF="$HOME/.config/pcmanfm/LXDE/pcmanfm.conf"
if [[ -f "$PCMANFM_CONF" ]]; then cp -a "$PCMANFM_CONF" "$BACKUP_DIR/pcmanfm.conf.before" 2>/dev/null || true; fi
if [[ ! -f "$PCMANFM_CONF" ]]; then touch "$PCMANFM_CONF"; fi
if ! grep -q '^\[ui\]' "$PCMANFM_CONF"; then printf '\n[ui]\n' >> "$PCMANFM_CONF"; fi
if ! grep -q '^always_show_tabs=' "$PCMANFM_CONF"; then printf 'always_show_tabs=0\n' >> "$PCMANFM_CONF"; fi
if ! grep -q '^big_icon_size=' "$PCMANFM_CONF"; then printf 'big_icon_size=48\n' >> "$PCMANFM_CONF"; fi
if ! grep -q '^thumbnail_size=' "$PCMANFM_CONF"; then printf 'thumbnail_size=128\n' >> "$PCMANFM_CONF"; fi

# -----------------------------------------------------------------------------
# 15. Dunst notifications: restrained colors and compact layout
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/dunst" "$HOME/.config/autostart"
cat > "$HOME/.config/dunst/dunstrc" <<'DUNST'
[global]
monitor = 0
follow = mouse
width = 300
height = 120
offset = 12x36
gap_size = 6
frame_width = 2
frame_color = "#6272a4"
separator_color = "#44475a"
font = DejaVu Sans 9
markup = full
format = "<b>%s</b>\n%b"
sort = yes
indicate_hidden = yes
alignment = left
show_age_threshold = 60
word_wrap = yes
ignore_newline = no
stack_duplicates = true
hide_duplicate_count = false
icon_position = left
max_icon_size = 48

[urgency_low]
background = "#282a36"
foreground = "#f8f8f2"
timeout = 4

[urgency_normal]
background = "#282a36"
foreground = "#f8f8f2"
timeout = 6

[urgency_critical]
background = "#44475a"
foreground = "#ff5555"
frame_color = "#ff5555"
timeout = 0
DUNST
cat > "$HOME/.config/autostart/locos-dunst.desktop" <<'DUNSTDESK'
[Desktop Entry]
Type=Application
Name=Dracula notifications
Comment=Lightweight desktop notifications
Exec=dunst
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
DUNSTDESK

# -----------------------------------------------------------------------------
# 16. Keyboard shortcuts: keep defaults, add useful terminal/file manager keys
# -----------------------------------------------------------------------------
if [[ -f "$OPENBOX_RC" ]] && command -v python3 >/dev/null 2>&1; then
  python3 - "$OPENBOX_RC" <<'KEYS_PY'
import sys
import xml.etree.ElementTree as ET
p = sys.argv[1]
try:
    tree = ET.parse(p)
    root = tree.getroot()
    keys = root.find('keyboard')
    if keys is None:
        keys = ET.SubElement(root, 'keyboard')
    wanted = {
        'W-Return': 'lxterminal',
        'W-e': 'pcmanfm',
        'W-r': 'lxpanelctl run',
    }
    for key, command in wanted.items():
        exists = any(n.get('key') == key for n in keys.findall('keybind'))
        if exists:
            continue
        bind = ET.SubElement(keys, 'keybind', {'key': key})
        action = ET.SubElement(bind, 'action', {'name': 'Execute'})
        ET.SubElement(action, 'command').text = command
    tree.write(p, encoding='utf-8', xml_declaration=True)
except Exception as exc:
    print(f'Atalhos não foram alterados: {exc}')
KEYS_PY
fi

# -----------------------------------------------------------------------------
# 17. Power management and laptop-friendly defaults
# -----------------------------------------------------------------------------
if command -v xfconf-query >/dev/null 2>&1; then
  xfconf-query -c xfce4-power-manager -p /xfce4-power-manager/lock-screen-suspend-hibernate -n -t bool -s true >/dev/null 2>&1 || true
fi
mkdir -p "$HOME/.config/autostart"
cat > "$HOME/.config/autostart/locos-power-manager.desktop" <<'POWERDESK'
[Desktop Entry]
Type=Application
Name=Power Manager
Comment=Battery and power controls
Exec=xfce4-power-manager
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
POWERDESK

# -----------------------------------------------------------------------------
# 18. File manager defaults, useful development tools and app menu entries
# -----------------------------------------------------------------------------
if command -v xdg-mime >/dev/null 2>&1; then
  xdg-mime default pcmanfm.desktop inode/directory >/dev/null 2>&1 || true
fi
mkdir -p "$HOME/.local/share/applications"
cat > "$HOME/.local/share/applications/python-tools-terminal.desktop" <<EOF_PYAPP
[Desktop Entry]
Type=Application
Name=Python Tools Terminal
Comment=Open the isolated Python tools environment
Exec=$USER_BIN/python-tools -m IPython
Icon=utilities-terminal
Terminal=true
Categories=Development;Education;
EOF_PYAPP
cat > "$HOME/.local/share/applications/locos-system-monitor.desktop" <<'SYSMON'
[Desktop Entry]
Type=Application
Name=System Monitor (btop)
Comment=Monitor CPU, memory and processes
Exec=x-terminal-emulator -e btop
Icon=utilities-system-monitor
Terminal=false
Categories=System;Monitor;
SYSMON

# -----------------------------------------------------------------------------
# 19. Python developer environment: additional lightweight quality-of-life tools
# -----------------------------------------------------------------------------
if [[ -x "$PYENV_DIR/bin/python" ]]; then
  "$PYENV_DIR/bin/python" -m pip install \
    ipython pytest-cov tox pre-commit typer textual pydantic \
    flask fastapi uvicorn ruff-lsp || warn 'Algumas ferramentas extras do Python falharam.'
  cat > "$USER_BIN/activate-python-tools" <<EOF_ACTIVATE
#!/bin/sh
. "$PYENV_DIR/bin/activate"
printf 'Ambiente Python de ferramentas ativado.\n'
EOF_ACTIVATE
  chmod 0755 "$USER_BIN/activate-python-tools"
fi

# -----------------------------------------------------------------------------
# 20. Zed: valid extension map, Dracula theme, Python formatting and diagnostics
# -----------------------------------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
  python3 - "$ZED_SETTINGS" <<'ZED_PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
try:
    data = json.loads(p.read_text()) if p.exists() else {}
except Exception:
    old = p.with_suffix('.json.invalid-backup')
    if p.exists(): old.write_text(p.read_text())
    data = {}
# Zed documents auto_install_extensions as an object of extension-name: bool.
ext = data.setdefault('auto_install_extensions', {})
if not isinstance(ext, dict):
    ext = {}
    data['auto_install_extensions'] = ext
for name in ('dracula', 'toml', 'html', 'json', 'markdown', 'dockerfile', 'git-firefly'):
    ext[name] = True
# Avoid replacing unrelated user preferences.
data.setdefault('theme', 'Dracula')
data.setdefault('ui_font_size', 14)
data.setdefault('buffer_font_size', 13)
data.setdefault('buffer_font_family', 'FiraCode Nerd Font')
data.setdefault('format_on_save', 'on')
py = data.setdefault('languages', {}).setdefault('Python', {})
py['language_servers'] = ['basedpyright', 'ruff', '...']
py['format_on_save'] = 'on'
py['formatter'] = {'language_server': {'name': 'ruff'}}
py['tab_size'] = 4
p.parent.mkdir(parents=True, exist_ok=True)
p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n')
ZED_PY
fi

# -----------------------------------------------------------------------------
# 21. Desktop cache refresh and safe reload of user-session components
# -----------------------------------------------------------------------------
cat > "$USER_BIN/locos-reload-appearance" <<'RELOAD'
#!/bin/sh
set -u
command -v lxpanelctl >/dev/null 2>&1 && lxpanelctl restart >/dev/null 2>&1 || true
command -v openbox >/dev/null 2>&1 && openbox --reconfigure >/dev/null 2>&1 || true
command -v pcmanfm >/dev/null 2>&1 && { pcmanfm --desktop-off >/dev/null 2>&1 || true; sleep 1; pcmanfm --desktop >/dev/null 2>&1 || true; }
command -v dunst >/dev/null 2>&1 && { pkill dunst 2>/dev/null || true; dunst >/dev/null 2>&1 & }
command -v xrdb >/dev/null 2>&1 && xrdb -merge "$HOME/.Xresources" >/dev/null 2>&1 || true
printf 'Aparência recarregada. Se algo não mudar, faça logout/login.\n'
RELOAD
chmod 0755 "$USER_BIN/locos-reload-appearance"

# -----------------------------------------------------------------------------
# 22. Generate a system report for troubleshooting without exposing passwords
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.local/share/locos-ultimate"
REPORT="$HOME/.local/share/locos-ultimate/system-report.txt"
{
  printf 'Loc-OS Ultimate Setup report\n'
  printf 'Date: %s\n' "$(date -Is 2>/dev/null || date)"
  printf 'Kernel: %s\n' "$(uname -r)"
  printf 'Architecture: %s\n' "$(dpkg --print-architecture 2>/dev/null || uname -m)"
  printf '\nDesktop/session:\n'
  printf 'XDG_CURRENT_DESKTOP=%s\n' "${XDG_CURRENT_DESKTOP:-unknown}"
  printf 'DESKTOP_SESSION=%s\n' "${DESKTOP_SESSION:-unknown}"
  printf '\nConnected displays:\n'
  xrandr --query 2>/dev/null | grep -E ' connected|Screen ' || true
  printf '\nDisplay manager:\n'
  cat /etc/X11/default-display-manager 2>/dev/null || true
  printf '\nMemory:\n'
  free -h 2>/dev/null || true
  printf '\nDisk:\n'
  df -h "$HOME" 2>/dev/null || true
} > "$REPORT"
chmod 0600 "$REPORT"

# -----------------------------------------------------------------------------
# 23. Final validation of installed commands and important configuration files
# -----------------------------------------------------------------------------
for required_cmd in pcmanfm lxterminal lxpanelctl xrandr; do
  if command -v "$required_cmd" >/dev/null 2>&1; then
    ok "Comando disponível: $required_cmd"
  else
    warn "Comando não encontrado após instalação: $required_cmd"
  fi
done
[[ -s "$HOME/.config/gtk-3.0/settings.ini" ]] && ok 'Configuração GTK criada.'
[[ -s "$HOME/.config/openbox/rc.xml" ]] && ok 'Configuração Openbox criada.'
[[ -s "$HOME/.config/lxterminal/lxterminal.conf" ]] && ok 'Configuração do terminal criada.'
[[ -s "$REPORT" ]] && ok "Relatório salvo em $REPORT"


# Refresh caches and write a rollback helper.
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f "$HOME/.local/share/icons/Papirus-Dark" >/dev/null 2>&1 || true
fi
cat > "$USER_BIN/locos-restore-display-manager" <<EOFRESTORE
#!/bin/sh
set -eu
BACKUP='$BACKUP_DIR'
if [ -f "\$BACKUP/etc/X11/default-display-manager" ]; then
  sudo cp -a "\$BACKUP/etc/X11/default-display-manager" /etc/X11/default-display-manager
else
  printf '/usr/sbin/lxdm\n' | sudo tee /etc/X11/default-display-manager >/dev/null
fi
sudo update-rc.d lightdm disable >/dev/null 2>&1 || true
sudo update-rc.d lxdm defaults >/dev/null 2>&1 || true
printf 'Display manager restaurado para LXDM. Reinicie o computador.\n'
EOFRESTORE
chmod 0755 "$USER_BIN/locos-restore-display-manager"

cat <<SUMMARY

============================================================
 $APP $VERSION — CONCLUÍDO
============================================================
Backup: $BACKUP_DIR
Monitor interno detectado: ${INTERNAL_OUTPUT:-não identificado}
Monitor externo detectado: ${EXTERNAL_OUTPUT:-não identificado}
Gerenciador de login padrão: LightDM GTK Greeter
Python venv: $PYENV_DIR
Comandos Python: $USER_BIN/python-tools e python-tools-pip
Wallpaper do usuário: preservado (PCManFM será reinicializado ao entrar)

PRÓXIMOS PASSOS:
1. Reinicie o notebook para ativar o LightDM.
2. Se o login não aparecer corretamente, use Ctrl+Alt+F2 para terminal e execute:
   $USER_BIN/locos-restore-display-manager
3. Para voltar ao LXDM, o comando acima restaura o gerenciador de login e você reinicia.
4. As extensões Zed marcadas serão instaladas pelo próprio Zed ao iniciar.

Observação: o LightDM GTK Greeter permite escolher o monitor ativo e definir fundos por monitor.
O resultado depende dos nomes de saída detectados pelo xrandr; confira o arquivo:
/etc/lightdm/lightdm-gtk-greeter.conf
============================================================
SUMMARY
