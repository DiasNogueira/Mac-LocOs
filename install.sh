#!/usr/bin/env bash
#
# LOC-OS DRACULA COMPLETE
# Personalizador modular para Loc-OS / Devuan / Debian com LXDE, Openbox e LXDM.
#
# Uso:
#   chmod +x install.sh
#   ./install.sh
#
# O script:
#   - Detecta o ambiente e os componentes disponíveis.
#   - Faz backup antes de alterar arquivos.
#   - Instala temas, ícones, fontes e utilitários.
#   - Personaliza GTK 2/3/4, Openbox, LXPanel, PCManFM, LXTerminal,
#     LXDM, notificações, dock e GRUB.
#   - Mantém o wallpaper atual da área de trabalho.
#   - Gera um relatório e um script de restauração.
#
# Observação:
#   Nenhum instalador universal consegue prever todas as modificações
#   feitas por cada derivação do Loc-OS. Componentes ausentes são ignorados
#   com aviso em vez de serem substituídos à força.
#
set -Eeuo pipefail
IFS=$'\n\t'
umask 022

# ---------------------------------------------------------------------------
# 01. Identidade visual e caminhos
# ---------------------------------------------------------------------------

readonly PROJECT="Loc-OS Dracula Complete"
readonly VERSION="2.0.0"
readonly THEME="Dracula"
readonly GTK_THEME_DIR="/usr/share/themes/Dracula"
readonly OPENBOX_THEME_DIR="/usr/share/themes/Dracula/openbox-3"
readonly ICON_THEME="Papirus-Dark"
readonly CURSOR_THEME="Adwaita"
readonly GTK_FONT="Inter 10"
readonly MONO_FONT="JetBrains Mono 10"
readonly ACCENT="#bd93f9"
readonly BACKGROUND="#282a36"
readonly BACKGROUND_DARK="#21222c"
readonly FOREGROUND="#f8f8f2"
readonly MUTED="#6272a4"
readonly CURRENT_USER="${SUDO_USER:-${USER:-}}"
readonly CURRENT_HOME="$(getent passwd "${SUDO_USER:-${USER:-}}" | cut -d: -f6 || true)"
readonly TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
readonly STATE_DIR="${CURRENT_HOME}/.local/share/locos-dracula"
readonly BACKUP_DIR="${STATE_DIR}/backups/${TIMESTAMP}"
readonly LOG_DIR="${STATE_DIR}/logs"
readonly LOG_FILE="${LOG_DIR}/install-${TIMESTAMP}.log"
readonly WORK_DIR="$(mktemp -d -t locos-dracula.XXXXXX)"

# Opções. Podem ser sobrescritas por variáveis de ambiente.
INSTALL_DOCK="${INSTALL_DOCK:-1}"
INSTALL_PICOM="${INSTALL_PICOM:-1}"
INSTALL_DUNST="${INSTALL_DUNST:-1}"
INSTALL_GRUB="${INSTALL_GRUB:-1}"
INSTALL_LXDM="${INSTALL_LXDM:-1}"
INSTALL_FONTS="${INSTALL_FONTS:-1}"
INSTALL_ICONS="${INSTALL_ICONS:-1}"
INSTALL_GTK="${INSTALL_GTK:-1}"
INSTALL_OPENBOX="${INSTALL_OPENBOX:-1}"
INSTALL_PANEL="${INSTALL_PANEL:-1}"
INSTALL_TERMINAL="${INSTALL_TERMINAL:-1}"
INSTALL_FILE_MANAGER="${INSTALL_FILE_MANAGER:-1}"
UPDATE_PACKAGES="${UPDATE_PACKAGES:-1}"

# ---------------------------------------------------------------------------
# 02. Logging, erros e utilitários
# ---------------------------------------------------------------------------

mkdir -p "$LOG_DIR"
touch "$LOG_FILE"

exec > >(tee -a "$LOG_FILE") 2>&1

color() {
    local code="$1"; shift
    printf '\033[%sm%s\033[0m\n' "$code" "$*"
}

info()    { color "1;35" "[DRACULA] $*"; }
success() { color "1;32" "[OK] $*"; }
warning() { color "1;33" "[AVISO] $*" >&2; }
error()   { color "1;31" "[ERRO] $*" >&2; }
section() {
    printf '\n'
    color "1;36" "================================================================"
    color "1;36" "$*"
    color "1;36" "================================================================"
}

cleanup() {
    [[ -d "$WORK_DIR" ]] && rm -rf "$WORK_DIR"
}
trap cleanup EXIT

on_error() {
    local code=$?
    error "Falha na linha ${BASH_LINENO[0]:-desconhecida}, código ${code}."
    error "O log completo está em: $LOG_FILE"
    error "Os backups estão em: $BACKUP_DIR"
    exit "$code"
}
trap on_error ERR

die() {
    error "$*"
    exit 1
}

has() { command -v "$1" >/dev/null 2>&1; }

as_root() {
    sudo "$@"
}

as_user() {
    if [[ -n "${SUDO_USER:-}" ]]; then
        sudo -u "$CURRENT_USER" "$@"
    else
        "$@"
    fi
}

# ---------------------------------------------------------------------------
# 03. Pré-requisitos e detecção
# ---------------------------------------------------------------------------

section "01/15 — Diagnóstico inicial"

[[ "$EUID" -ne 0 ]] || die "Execute como usuário normal, sem sudo: ./install.sh"
[[ -n "$CURRENT_USER" && -d "$CURRENT_HOME" ]] || die "Não consegui identificar o usuário e a pasta pessoal."
has sudo || die "O sudo não está instalado."
has apt-get || die "Este instalador precisa do apt-get."
[[ -r /etc/os-release ]] || die "Arquivo /etc/os-release não encontrado."

. /etc/os-release

printf 'Projeto:       %s %s\n' "$PROJECT" "$VERSION"
printf 'Distribuição:  %s\n' "${PRETTY_NAME:-desconhecida}"
printf 'Usuário:       %s\n' "$CURRENT_USER"
printf 'Pasta pessoal: %s\n' "$CURRENT_HOME"
printf 'Sessão:        %s\n' "${XDG_CURRENT_DESKTOP:-não identificada}"
printf 'Display:       %s\n' "${DISPLAY:-não definido}"
printf 'Arquitetura:   %s\n' "$(dpkg --print-architecture 2>/dev/null || uname -m)"

if ! grep -qiE 'Loc-OS|Devuan|Debian' /etc/os-release; then
    warning "Sistema fora do alvo principal. O instalador continuará com cautela."
fi

if [[ -d "$CURRENT_HOME/.config/openbox" ]]; then
    info "Configuração pessoal do Openbox encontrada."
else
    warning "Configuração pessoal do Openbox não encontrada."
fi

if [[ -d "$CURRENT_HOME/.config/lxpanel" ]]; then
    info "LXPanel detectado."
else
    warning "LXPanel não detectado no diretório pessoal."
fi

if has lxdm || systemctl list-unit-files 2>/dev/null | grep -q '^lxdm'; then
    info "LXDM detectado."
else
    warning "Não consegui confirmar o LXDM pelos comandos disponíveis."
fi

# ---------------------------------------------------------------------------
# 04. Backup e restauração
# ---------------------------------------------------------------------------

section "02/15 — Backup das configurações"

mkdir -p "$BACKUP_DIR/files" "$BACKUP_DIR/directories"

backup_path() {
    local source="$1"
    local target
    [[ -e "$source" || -L "$source" ]] || return 0

    target="$BACKUP_DIR/files${source}"
    mkdir -p "$(dirname "$target")"
    if [[ -d "$source" ]]; then
        target="$BACKUP_DIR/directories${source}"
        mkdir -p "$(dirname "$target")"
        cp -a "$source" "$target"
    else
        cp -a "$source" "$target"
    fi
    info "Backup: $source"
}

backup_user_path() {
    backup_path "$1"
}

backup_system_path() {
    backup_path "$1"
}

USER_CONFIGS=(
    "$CURRENT_HOME/.config/openbox"
    "$CURRENT_HOME/.config/lxpanel"
    "$CURRENT_HOME/.config/gtk-3.0"
    "$CURRENT_HOME/.config/gtk-4.0"
    "$CURRENT_HOME/.config/pcmanfm"
    "$CURRENT_HOME/.config/lxterminal"
    "$CURRENT_HOME/.config/dunst"
    "$CURRENT_HOME/.config/picom"
    "$CURRENT_HOME/.config/autostart"
    "$CURRENT_HOME/.gtkrc-2.0"
    "$CURRENT_HOME/.Xresources"
    "$CURRENT_HOME/.themes/Dracula"
)

SYSTEM_CONFIGS=(
    "/etc/lxdm/lxdm.conf"
    "/etc/default/grub"
    "/etc/xdg/lxsession/LXDE/autostart"
)

for item in "${USER_CONFIGS[@]}"; do backup_user_path "$item"; done
for item in "${SYSTEM_CONFIGS[@]}"; do backup_system_path "$item"; done

cat > "$BACKUP_DIR/restore.sh" <<'RESTORE'
#!/usr/bin/env bash
set -Eeuo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
USER_NAME="${SUDO_USER:-$USER}"
echo "Restauração do Loc-OS Dracula"
echo "Este processo copia de volta os arquivos salvos."
echo "Execute como usuário normal; será solicitada a senha sudo."
read -r -p "Deseja restaurar os arquivos deste backup? [s/N] " answer
[[ "$answer" =~ ^[sS]$ ]] || exit 0
if [[ -d "$HERE/files" ]]; then
    while IFS= read -r -d '' file; do
        original="${file#"$HERE/files"}"
        sudo mkdir -p "$(dirname "$original")"
        sudo cp -a "$file" "$original"
    done < <(find "$HERE/files" -type f -print0)
fi
if [[ -d "$HERE/directories" ]]; then
    while IFS= read -r -d '' dir; do
        original="${dir#"$HERE/directories"}"
        sudo mkdir -p "$(dirname "$original")"
        sudo cp -a "$dir" "$original"
    done < <(find "$HERE/directories" -mindepth 1 -type d -print0)
fi
echo "Arquivos restaurados. Reinicie a sessão."
RESTORE
chmod +x "$BACKUP_DIR/restore.sh"

success "Backup criado em $BACKUP_DIR"

# ---------------------------------------------------------------------------
# 05. Dependências
# ---------------------------------------------------------------------------

section "03/15 — Dependências"

BASE_PACKAGES=(
    git curl wget ca-certificates
    python3 python3-gi
    fontconfig
    lxappearance
    obconf
    openbox
    lxpanel
    pcmanfm
    lxterminal
    xsettingsd
)

OPTIONAL_PACKAGES=()
[[ "$INSTALL_DOCK" == 1 ]] && OPTIONAL_PACKAGES+=(plank)
[[ "$INSTALL_PICOM" == 1 ]] && OPTIONAL_PACKAGES+=(picom)
[[ "$INSTALL_DUNST" == 1 ]] && OPTIONAL_PACKAGES+=(dunst)
[[ "$INSTALL_FONTS" == 1 ]] && OPTIONAL_PACKAGES+=(fonts-inter fonts-dejavu-core fonts-jetbrains-mono)
[[ "$INSTALL_ICONS" == 1 ]] && OPTIONAL_PACKAGES+=(papirus-icon-theme)
OPTIONAL_PACKAGES+=(gtk2-engines-murrine gtk2-engines-pixbuf)

if [[ "$UPDATE_PACKAGES" == 1 ]]; then
    info "Atualizando índices do apt..."
    as_root apt-get update
fi

info "Instalando dependências disponíveis..."
# Instala pacotes em grupos para que um pacote ausente não cancele tudo.
as_root apt-get install -y --no-install-recommends "${BASE_PACKAGES[@]}" || {
    warning "Um ou mais pacotes-base não estão disponíveis. Tentando os componentes principais."
    as_root apt-get install -y --no-install-recommends git python3 fontconfig openbox lxpanel pcmanfm
}

if ((${#OPTIONAL_PACKAGES[@]})); then
    as_root apt-get install -y --no-install-recommends "${OPTIONAL_PACKAGES[@]}" || \
        warning "Alguns componentes opcionais não estão disponíveis nos repositórios."
fi

# ---------------------------------------------------------------------------
# 06. Temas GTK
# ---------------------------------------------------------------------------

section "04/15 — Tema GTK Dracula"

if [[ "$INSTALL_GTK" == 1 ]]; then
    if has git; then
        if git clone --depth 1 https://github.com/dracula/gtk.git "$WORK_DIR/gtk"; then
            as_root mkdir -p "$GTK_THEME_DIR"
            as_root cp -a "$WORK_DIR/gtk/." "$GTK_THEME_DIR/"
            as_root chmod -R a+rX "$GTK_THEME_DIR"
            success "Tema GTK Dracula instalado."
        else
            warning "Não foi possível baixar o repositório GTK Dracula."
        fi
    fi
else
    info "Instalação do tema GTK desativada."
fi

# Tema Openbox próprio: não depende da estrutura do tema GTK.
as_root mkdir -p "$OPENBOX_THEME_DIR"
as_root tee "$OPENBOX_THEME_DIR/themerc" >/dev/null <<'THEMERC'
# Dracula Openbox
border.width: 2
padding.width: 7
padding.height: 4
window.active.border.color: #bd93f9
window.inactive.border.color: #44475a
window.active.title.bg: flat solid
window.active.title.bg.color: #282a36
window.active.label.bg: parentrelative
window.active.label.text.color: #f8f8f2
window.inactive.title.bg: flat solid
window.inactive.title.bg.color: #21222c
window.inactive.label.bg: parentrelative
window.inactive.label.text.color: #6272a4
window.active.button.unpressed.bg: flat solid
window.active.button.unpressed.bg.color: #282a36
window.active.button.unpressed.image.color: #f8f8f2
window.active.button.pressed.bg: flat solid
window.active.button.pressed.bg.color: #44475a
window.active.button.pressed.image.color: #bd93f9
window.inactive.button.unpressed.bg: flat solid
window.inactive.button.unpressed.bg.color: #21222c
window.inactive.button.unpressed.image.color: #6272a4
menu.border.width: 1
menu.border.color: #bd93f9
menu.title.bg: flat solid
menu.title.bg.color: #282a36
menu.title.text.color: #f8f8f2
menu.items.bg: flat solid
menu.items.bg.color: #21222c
menu.items.text.color: #f8f8f2
menu.items.active.bg: flat solid
menu.items.active.bg.color: #44475a
menu.items.active.text.color: #bd93f9
osd.border.color: #bd93f9
osd.bg: flat solid
osd.bg.color: #282a36
osd.label.text.color: #f8f8f2
THEMERC
as_root chmod -R a+rX /usr/share/themes/Dracula

# ---------------------------------------------------------------------------
# 07. Ícones, fontes e cursor
# ---------------------------------------------------------------------------

section "05/15 — Ícones, fontes e cursor"

if [[ "$INSTALL_ICONS" == 1 ]]; then
    if dpkg -s papirus-icon-theme >/dev/null 2>&1; then
        success "Papirus Dark disponível."
    else
        warning "Papirus Dark não foi instalado; será mantido o tema de ícones disponível."
    fi
fi

if [[ "$INSTALL_FONTS" == 1 ]]; then
    if ! fc-match "Inter" | grep -qi "Inter"; then
        warning "Fonte Inter não encontrada; será usada uma fonte de sistema como fallback."
    fi
    if ! fc-match "JetBrains Mono" | grep -qi "JetBrains"; then
        warning "JetBrains Mono não encontrada; será usada uma fonte monoespaçada de sistema."
    fi
    fc-cache -f >/dev/null 2>&1 || true
fi

# ---------------------------------------------------------------------------
# 08. Configurações GTK 2, 3 e 4
# ---------------------------------------------------------------------------

section "06/15 — GTK 2/3/4"

mkdir -p "$CURRENT_HOME/.config/gtk-3.0" "$CURRENT_HOME/.config/gtk-4.0"

cat > "$CURRENT_HOME/.gtkrc-2.0" <<EOF
gtk-theme-name="$THEME"
gtk-icon-theme-name="$ICON_THEME"
gtk-font-name="$GTK_FONT"
gtk-cursor-theme-name="$CURSOR_THEME"
gtk-cursor-theme-size=24
gtk-toolbar-style=GTK_TOOLBAR_BOTH_HORIZ
gtk-button-images=1
gtk-menu-images=1
gtk-enable-event-sounds=0
gtk-enable-input-feedback-sounds=0
EOF

cat > "$CURRENT_HOME/.config/gtk-3.0/settings.ini" <<EOF
[Settings]
gtk-theme-name=$THEME
gtk-icon-theme-name=$ICON_THEME
gtk-cursor-theme-name=$CURSOR_THEME
gtk-cursor-theme-size=24
gtk-font-name=$GTK_FONT
gtk-application-prefer-dark-theme=1
gtk-toolbar-style=GTK_TOOLBAR_BOTH_HORIZ
gtk-button-images=1
gtk-menu-images=1
gtk-enable-animations=1
gtk-primary-button-warps-slider=false
EOF

cat > "$CURRENT_HOME/.config/gtk-4.0/settings.ini" <<EOF
[Settings]
gtk-theme-name=$THEME
gtk-icon-theme-name=$ICON_THEME
gtk-cursor-theme-name=$CURSOR_THEME
gtk-cursor-theme-size=24
gtk-font-name=$GTK_FONT
gtk-application-prefer-dark-theme=1
EOF

# ---------------------------------------------------------------------------
# 09. Openbox
# ---------------------------------------------------------------------------

section "07/15 — Openbox"

mkdir -p "$CURRENT_HOME/.config/openbox"

if [[ -f "$CURRENT_HOME/.config/openbox/rc.xml" ]]; then
    python3 - "$CURRENT_HOME/.config/openbox/rc.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

path = Path(sys.argv[1])
try:
    tree = ET.parse(path)
    root = tree.getroot()
    theme = root.find("theme")
    if theme is None:
        theme = ET.SubElement(root, "theme")
    name = theme.find("name")
    if name is None:
        name = ET.SubElement(theme, "name")
    name.text = "Dracula"
    tree.write(path, encoding="UTF-8", xml_declaration=True)
except Exception as exc:
    print(f"Não foi possível atualizar rc.xml automaticamente: {exc}")
PY
else
    warning "rc.xml não encontrado; não vou substituir sua configuração do Openbox."
fi

# Configuração de atalhos é criada apenas se não existir.
if [[ ! -f "$CURRENT_HOME/.config/openbox/rc.xml" ]]; then
    warning "O Openbox ainda não possui rc.xml pessoal. A configuração original será preservada."
fi

# ---------------------------------------------------------------------------
# 10. LXPanel
# ---------------------------------------------------------------------------

section "08/15 — LXPanel"

PANEL_FILE="$CURRENT_HOME/.config/lxpanel/LXDE/panels/panel"

if [[ "$INSTALL_PANEL" == 1 && -f "$PANEL_FILE" ]]; then
    python3 - "$PANEL_FILE" <<'PY'
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
text = path.read_text(errors="replace")
match = re.search(r'(?ms)^Global\s*\{.*?^\}', text)

if not match:
    print("Bloco Global do LXPanel não encontrado; arquivo mantido.")
    raise SystemExit(0)

block = match.group(0)
values = {
    "edge": "top",
    "align": "center",
    "widthtype": "percent",
    "width": "100",
    "height": "36",
    "margin": "0",
    "monitor": "0",
    "iconsize": "24",
    "transparent": "1",
    "tintcolor": "#282a36",
    "alpha": "94",
    "usefontcolor": "1",
    "fontcolor": "#f8f8f2",
    "fontsize": "10",
}
for key, value in values.items():
    pattern = rf'(?m)^(\s*{re.escape(key)}\s*=\s*).*$'
    if re.search(pattern, block):
        block = re.sub(pattern, lambda m: m.group(1) + value, block)
    else:
        block = block[:-1] + f"    {key} = {value}\n}}"

path.write_text(text[:match.start()] + block + text[match.end():])
print("Aparência global do LXPanel atualizada; plugins existentes preservados.")
PY
else
    warning "Configuração do LXPanel não encontrada ou personalização desativada."
fi

# ---------------------------------------------------------------------------
# 11. PCManFM
# ---------------------------------------------------------------------------

section "09/15 — PCManFM"

PCMANFM_DIR="$CURRENT_HOME/.config/pcmanfm/LXDE"
mkdir -p "$PCMANFM_DIR"

if [[ -f "$PCMANFM_DIR/pcmanfm.conf" ]]; then
    python3 - "$PCMANFM_DIR/pcmanfm.conf" <<'PY'
import sys
from pathlib import Path

p = Path(sys.argv[1])
s = p.read_text(errors="replace")
if "[ui]" not in s:
    s += "\n[ui]\n"
start = s.find("[ui]")
end = s.find("\n[", start + 1)
if end < 0:
    end = len(s)
block = s[start:end]
settings = {
    "big_icon_size": "48",
    "small_icon_size": "24",
    "thumbnail_size": "128",
    "show_hidden": "0",
}
for key, value in settings.items():
    import re
    pattern = rf"(?m)^{key}\s*=.*$"
    if re.search(pattern, block):
        block = re.sub(pattern, f"{key}={value}", block)
    else:
        block += f"\n{key}={value}"
p.write_text(s[:start] + block + s[end:])
PY
else
    warning "Configuração do PCManFM não encontrada; não será criada uma configuração completa do zero."
fi

# ---------------------------------------------------------------------------
# 12. LXTerminal
# ---------------------------------------------------------------------------

section "10/15 — LXTerminal"

mkdir -p "$CURRENT_HOME/.config/lxterminal"
cat > "$CURRENT_HOME/.config/lxterminal/lxterminal.conf" <<EOF
[general]
fontname=$MONO_FONT
selchars=-A-Za-z0-9,./?%&#:_=+@~
scrollback=10000
bgcolor=$BACKGROUND
fgcolor=$FOREGROUND
palette_color_0=#21222c
palette_color_1=#ff5555
palette_color_2=#50fa7b
palette_color_3=#f1fa8c
palette_color_4=#bd93f9
palette_color_5=#ff79c6
palette_color_6=#8be9fd
palette_color_7=#f8f8f2
palette_color_8=#6272a4
palette_color_9=#ff6e6e
palette_color_10=#69ff94
palette_color_11=#ffffa5
palette_color_12=#d6acff
palette_color_13=#ff92df
palette_color_14=#a4ffff
palette_color_15=#ffffff
EOF

# ---------------------------------------------------------------------------
# 13. Picom, Dunst e Plank
# ---------------------------------------------------------------------------

section "11/15 — Efeitos, notificações e dock"

mkdir -p "$CURRENT_HOME/.config/autostart"

if [[ "$INSTALL_PICOM" == 1 ]] && has picom; then
    mkdir -p "$CURRENT_HOME/.config/picom"
    cat > "$CURRENT_HOME/.config/picom/picom.conf" <<'EOF'
backend = "xrender";
vsync = false;
shadow = true;
shadow-radius = 12;
shadow-opacity = 0.28;
shadow-offset-x = -7;
shadow-offset-y = -7;
fading = true;
fade-in-step = 0.03;
fade-out-step = 0.03;
inactive-opacity = 1.0;
active-opacity = 1.0;
frame-opacity = 1.0;
corner-radius = 8;
detect-client-opacity = true;
mark-wmwin-focused = true;
mark-ovredir-focused = true;
use-damage = true;
shadow-exclude = [
  "name = 'Notification'",
  "class_g = 'Plank'",
  "class_g = 'Dunst'"
];
EOF
    cat > "$CURRENT_HOME/.config/autostart/picom.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Picom compositor
Exec=picom --config %h/.config/picom/picom.conf
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
EOF
else
    warning "Picom não instalado; efeitos de composição ignorados."
fi

if [[ "$INSTALL_DUNST" == 1 ]] && has dunst; then
    mkdir -p "$CURRENT_HOME/.config/dunst"
    cat > "$CURRENT_HOME/.config/dunst/dunstrc" <<'EOF'
[global]
monitor = 0
follow = mouse
width = 320
height = 140
origin = top-right
offset = 16x42
scale = 0
notification_limit = 5
progress_bar = true
indicate_hidden = yes
transparency = 5
separator_height = 2
padding = 12
horizontal_padding = 14
text_icon_padding = 10
frame_width = 2
frame_color = "#bd93f9"
separator_color = "#44475a"
font = Inter 10
line_height = 0
markup = full
format = "<b>%s</b>\n%b"
alignment = left
vertical_alignment = center
show_age_threshold = 60
word_wrap = yes
ignore_newline = no
stack_duplicates = true
hide_duplicate_count = false
show_indicators = yes
icon_position = left
max_icon_size = 48
sticky_history = yes
history_length = 20
browser = sensible-browser
always_run_script = true

[urgency_low]
background = "#282a36"
foreground = "#f8f8f2"
timeout = 5

[urgency_normal]
background = "#282a36"
foreground = "#f8f8f2"
timeout = 8

[urgency_critical]
background = "#44475a"
foreground = "#ff5555"
frame_color = "#ff5555"
timeout = 0
EOF
    cat > "$CURRENT_HOME/.config/autostart/dunst.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Dunst notifications
Exec=dunst
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
EOF
else
    warning "Dunst não instalado; notificações originais serão mantidas."
fi

if [[ "$INSTALL_DOCK" == 1 ]] && has plank; then
    cat > "$CURRENT_HOME/.config/autostart/plank.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Plank Dock
Exec=plank
OnlyShowIn=LXDE;
X-GNOME-Autostart-enabled=true
EOF
else
    warning "Plank não instalado; dock não será ativado."
fi

# ---------------------------------------------------------------------------
# 14. LXDM
# ---------------------------------------------------------------------------

section "12/15 — Tela de login LXDM"

LXDM_CONF="/etc/lxdm/lxdm.conf"

if [[ "$INSTALL_LXDM" == 1 && -f "$LXDM_CONF" ]]; then
    as_root python3 - "$LXDM_CONF" <<'PY'
import re
import sys
from pathlib import Path

p = Path(sys.argv[1])
s = p.read_text(errors="replace")

if not re.search(r"(?m)^\[base\]\s*$", s):
    s += "\n[base]\n"

start = re.search(r"(?m)^\[base\]\s*$", s).end()
next_section = re.search(r"(?m)^\[", s[start:])
end = start + next_section.start() if next_section else len(s)
block = s[start:end]

updates = {
    "gtk_theme": "Dracula",
}
for key, value in updates.items():
    pattern = rf"(?m)^\s*#?\s*{re.escape(key)}\s*=.*$"
    if re.search(pattern, block):
        block = re.sub(pattern, f"{key}={value}", block)
    else:
        block += f"\n{key}={value}\n"

p.write_text(s[:start] + block + s[end:])
PY
    success "Tema GTK definido no LXDM. O resultado visual depende do suporte do greeter."
else
    warning "LXDM não encontrado; não alterei outro gerenciador de login."
fi

# ---------------------------------------------------------------------------
# 15. GRUB
# ---------------------------------------------------------------------------

section "13/15 — GRUB"

if [[ "$INSTALL_GRUB" == 1 ]] && has update-grub && has grub-mkconfig; then
    GRUB_THEME_DIR="/boot/grub/themes/locos-dracula"
    as_root mkdir -p "$GRUB_THEME_DIR"

    as_root tee "$GRUB_THEME_DIR/theme.txt" >/dev/null <<'EOF'
desktop-color: "#282a36"
title-text: "Loc-OS"
title-color: "#f8f8f2"
message-color: "#bd93f9"
message-bg-color: "#282a36"
terminal-font: "DejaVu Sans Mono 12"

+ boot_menu {
    left = 18%
    top = 28%
    width = 64%
    height = 48%
    item_font = "DejaVu Sans Mono 12"
    item_color = "#f8f8f2"
    selected_item_color = "#bd93f9"
    item_height = 36
    item_padding = 8
}
EOF
    as_root chmod -R a+rX "$GRUB_THEME_DIR"

    if [[ -f /etc/default/grub ]]; then
        as_root python3 - <<'PY'
import re
from pathlib import Path
p = Path("/etc/default/grub")
s = p.read_text(errors="replace")
line = 'GRUB_THEME="/boot/grub/themes/locos-dracula/theme.txt"'
if re.search(r"(?m)^#?\s*GRUB_THEME=", s):
    s = re.sub(r"(?m)^#?\s*GRUB_THEME=.*$", line, s)
else:
    s += "\n" + line + "\n"
p.write_text(s)
PY

        # Gera em arquivo temporário e valida antes de atualizar o GRUB ativo.
        if as_root grub-mkconfig -o "$WORK_DIR/grub.cfg" >/dev/null 2>&1; then
            if ! has grub-script-check || grub-script-check "$WORK_DIR/grub.cfg" >/dev/null 2>&1; then
                as_root update-grub
                success "Configuração do GRUB atualizada."
            else
                warning "Validação do grub.cfg falhou; não atualizei o GRUB ativo."
            fi
        else
            warning "Não consegui gerar grub.cfg; não atualizei o GRUB ativo."
        fi
    else
        warning "/etc/default/grub não encontrado."
    fi
else
    warning "Ferramentas do GRUB ausentes ou personalização desativada."
fi

# ---------------------------------------------------------------------------
# 16. Autostart e integrações finais
# ---------------------------------------------------------------------------

section "14/15 — Integrações da sessão"

# Garante que os diretórios e arquivos pertençam ao usuário da sessão.
for path in \
    "$CURRENT_HOME/.config" \
    "$CURRENT_HOME/.themes" \
    "$CURRENT_HOME/.gtkrc-2.0"; do
    [[ -e "$path" ]] && chown -R "$CURRENT_USER":"$(id -gn "$CURRENT_USER")" "$path" 2>/dev/null || true
done

# Recarrega apenas componentes que podem ser reiniciados com segurança.
if [[ -n "${DISPLAY:-}" ]] && has openbox; then
    openbox --reconfigure >/dev/null 2>&1 || true
fi

if [[ -n "${DISPLAY:-}" ]] && has lxpanelctl; then
    lxpanelctl restart >/dev/null 2>&1 || true
fi

# ---------------------------------------------------------------------------
# 17. Relatório e conclusão
# ---------------------------------------------------------------------------

section "15/15 — Relatório final"

REPORT="$BACKUP_DIR/INSTALL-REPORT.txt"
{
    echo "$PROJECT $VERSION"
    echo "Data: $(date)"
    echo "Sistema: ${PRETTY_NAME:-desconhecido}"
    echo "Usuário: $CURRENT_USER"
    echo "Sessão: ${XDG_CURRENT_DESKTOP:-não identificada}"
    echo "Tema GTK: $THEME"
    echo "Ícones: $ICON_THEME"
    echo "Cursor: $CURSOR_THEME"
    echo "Fonte: $GTK_FONT"
    echo "Fonte monoespaçada: $MONO_FONT"
    echo "Wallpaper da área de trabalho: não alterado"
    echo "Backup: $BACKUP_DIR"
    echo "Log: $LOG_FILE"
} > "$REPORT"

success "Personalização concluída."
printf '\n'
printf 'Backup:  %s\n' "$BACKUP_DIR"
printf 'Log:     %s\n' "$LOG_FILE"
printf 'Relatório: %s\n' "$REPORT"
printf '\n'
printf 'O wallpaper da área de trabalho não foi alterado.\n'
printf 'Faça logout/login para aplicar todas as configurações.\n'
printf 'Se precisar reverter, execute:\n  %s/restore.sh\n' "$BACKUP_DIR"
printf '\n'
warning "O LXDM e o GRUB podem ter limitações específicas da versão instalada."
warning "Confira o resultado após reiniciar antes de apagar o backup."
