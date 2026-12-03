#!/bin/bash
# =========================================================
# MAC-LOCOS COMPLETO - Feito 100% pro Loc-OS LXDE/Openbox
# Muda: Barra, Dock, Ícones, Menu de Apps, Cursor, Fonte,
# Janelas, PCManFM, Terminal, Papel de Parede, Login
# =========================================================

set -e
echo "=== MAC-LOCOS COMPLETO INICIANDO ==="
echo "Isso vai demorar uns 5-10 min, não fecha o terminal!"

# ---------- 0. BACKUP ----------
echo "[1/12] Fazendo backup..."
mkdir -p ~/backup-locos-original
cp -r ~/.config/lxpanel ~/backup-locos-original/ 2>/dev/null || true
cp -r ~/.config/openbox ~/backup-locos-original/ 2>/dev/null || true
cp -r ~/.config/pcmanfm ~/backup-locos-original/ 2>/dev/null || true
cp -r ~/.config/lxterminal ~/backup-locos-original/ 2>/dev/null || true
cp -r ~/.config/lxsession ~/backup-locos-original/ 2>/dev/null || true

# ---------- 1. PACOTES ----------
echo "[2/12] Instalando pacotes..."
sudo apt update
sudo apt install -y git sassc plank rofi picom \
gtk2-engines-murrine gtk2-engines-pixbuf \
fonts-noto-color-emoji fonts-firacode \
lxappearance obconf pcmanfm \
xfce4-screenshooter gnome-screenshot \
pulseaudio pavucontrol network-manager-gnome \
cbatticon volumeicon-alsa \
wget curl unzip inkscape optipng libglib2.0-bin

# ---------- 2. PASTAS ----------
mkdir -p ~/.themes ~/.icons ~/.local/share/themes ~/.local/share/icons
mkdir -p ~/Imagens/wallpapers ~/.config/plank/dock1
mkdir -p ~/.config/rofi ~/.config/picom

# ---------- 3. TEMA WHITESUR GTK ----------
echo "[3/12] Baixando tema WhiteSur..."
cd /tmp
rm -rf WhiteSur-gtk-theme
git clone https://github.com/vinceliuice/WhiteSur-gtk-theme.git
cd WhiteSur-gtk-theme
./install.sh -t all -N glassy --solid --opacity normal
./install.sh -t all -N glassy --tweaks black --solid 2>/dev/null || true
cd /tmp

# ---------- 4. ÍCONES WHITESUR ----------
echo "[4/12] Baixando ícones WhiteSur..."
rm -rf WhiteSur-icon-theme
git clone https://github.com/vinceliuice/WhiteSur-icon-theme.git
cd WhiteSur-icon-theme
./install.sh -t all
cd /tmp

# ---------- 5. CURSOR WHITESUR ----------
echo "[5/12] Baixando cursor..."
rm -rf WhiteSur-cursors
git clone https://github.com/vinceliuice/WhiteSur-cursors.git
cd WhiteSur-cursors
./install.sh
cd /tmp

# ---------- 6. FONTES DO MAC ----------
echo "[6/12] Instalando fonte SF Pro / Inter..."
mkdir -p ~/.local/share/fonts
cd ~/.local/share/fonts
wget -q https://github.com/rsms/inter/releases/download/v4.1/Inter-4.1.zip -O Inter.zip && unzip -o -q Inter.zip && rm Inter.zip || true
# Fonte do sistema estilo Mac
fc-cache -f -v > /dev/null
cd /tmp

# ---------- 7. PAPEL DE PAREDE MAC ----------
echo "[7/12] Baixando wallpapers..."
wget -q https://raw.githubusercontent.com/vinceliuice/WhiteSur-gtk-theme/master/src/Wallpaper/WhiteSur-light.jpg -O ~/Imagens/wallpapers/macOS-light.jpg || true
wget -q https://4kwallpapers.com/images/wallpapers/macos-sonoma-5120x2880-12789.jpg -O ~/Imagens/wallpapers/macos-sonoma.jpg || true
wget -q https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=1920 -O ~/Imagens/wallpapers/macos-abstract.jpg || true
cp ~/Imagens/wallpapers/macOS-light.jpg ~/Imagens/wallpapers/wallpaper-atual.jpg 2>/dev/null || true

# ---------- 8. LXSESSION - TEMA GERAL ----------
echo "[8/12] Aplicando tema no LXDE..."
cat > ~/.config/lxsession/LXDE/desktop.conf << 'EOF'
[GTK]
sNet/ThemeName=WhiteSur-dark
sNet/IconThemeName=WhiteSur
sGtk/CursorThemeName=WhiteSur-cursors
sGtk/FontName=Inter 10
sGtk/ToolbarStyle=3
sGtk/ButtonImages=1
sGtk/MenuImages=1

[Mouse]
AccFactor=20
AccThreshold=10
LeftHanded=0

[Keyboard]
Delay=500
Interval=30
Beep=1

[Windows]
Manager=openbox
EOF

# ---------- 9. OPENBOX - JANELAS ESTILO MAC ----------
echo "[9/12] Configurando janelas Openbox..."
cat > ~/.config/openbox/rc.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config xmlns="http://openbox.org/3.4/rc">
  <theme><name>WhiteSur-dark</name><titleLayout>CLIM</titleLayout></theme>
  <desktops><number>4</number><firstdesk>1</firstdesk><names><name>1</name><name>2</name><name>3</name><name>4</name></names><popupTime>0</popupTime></desktops>
  <resize><drawContents>yes</drawContents><popupShow>Nonpixel</popupShow><popupPosition>Center</popupPosition><showRemaining>yes</showRemaining></resize>
  <margins><top>28</top><bottom>70</bottom><left>0</left><right>0</right></margins>
  <dock><position>Bottom</position><floatingX>0</floatingX><floatingY>0</floatingY><noStrut>no</noStrut><stacking>Above</stacking><direction>Horizontal</direction><autoHide>no</autoHide><hideDelay>300</hideDelay><showDelay>300</showDelay><moveButton>Middle</moveButton></dock>
  <keyboard>
    <keybind key="A-space"><action name="Execute"><command>rofi -show drun -show-icons</command></action></keybind>
    <keybind key="A-F4"><action name="Close"/></keybind>
    <keybind key="A-Tab"><action name="NextWindow"/></keybind>
    <keybind key="W-Tab"><action name="NextWindow"/></keybind>
    <keybind key="W-q"><action name="Close"/></keybind>
    <keybind key="W-m"><action name="Iconify"/></keybind>
  </keyboard>
  <mouse>
    <context name="Frame"><mousebind button="A-Left" action="Press"><action name="Focus"/><action name="Raise"/></mousebind><mousebind button="A-Left" action="Drag"><action name="Move"/></mousebind></context>
  </mouse>
  <menu><file>menu.xml</file><showIcons>yes</showIcons></menu>
</openbox_config>
EOF

# Menu Openbox estilo Mac
cat > ~/.config/openbox/menu.xml << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_menu xmlns="http://openbox.org/3.4/menu">
<menu id="root-menu" label="Loc-OS">
  <item label="Finder"><action name="Execute"><command>pcmanfm</command></action></item>
  <item label="Safari"><action name="Execute"><command>firefox</command></action></item>
  <item label="Terminal"><action name="Execute"><command>lxterminal</command></action></item>
  <separator/>
  <item label="Preferências do Sistema"><action name="Execute"><command>lxappearance</command></action></item>
  <item label="Sobre este Mac"><action name="Execute"><command>lxterminal -e neofetch</command></action></item>
  <separator/>
  <item label="Reiniciar"><action name="Execute"><command>reboot</command></action></item>
  <item label="Desligar"><action name="Execute"><command>poweroff</command></action></item>
</menu>
</openbox_menu>
EOF

# ---------- 10. BARRA DE CIMA - LXPANEL ----------
echo "[10/12] Criando barra de cima estilo Mac..."
mkdir -p ~/.config/lxpanel/LXDE/panels
cat > ~/.config/lxpanel/LXDE/panels/panel << 'EOF'
Global {
  edge=top
  allign=center
  margin=0
  widthtype=percent
  width=100
  height=28
  transparent=0
  tintcolor=#ffffff
  alpha=255
  setdocktype=1
  setpartialstrut=1
  usefontcolor=1
  fontcolor=#000000
  background=0
  backgroundfile=/usr/share/lxpanel/images/background.png
  iconsize=22
}
Plugin {
  type=menu
  Config {
    image=/usr/share/icons/WhiteSur/apps/scalable/apple.svg
    system=true
    name=Apple
  }
}
Plugin {
  type=space
  Config { Size=8 }
}
Plugin {
  type=taskbar
  expand=1
  Config {
    tooltips=1
    IconsOnly=0
    ShowAllDesks=0
    UseMouseWheel=1
    UseUrgencyHint=1
    FlatButton=1
    MaxButtonWidth=180
    spacing=2
  }
}
Plugin {
  type=tray
  Config { }
}
Plugin {
  type=volumealsa
  Config { }
}
Plugin {
  type=netstat
  Config { }
}
Plugin {
  type=batt
  Config {
    hidetimeout=2
    alarmcommand=
    alarmTime=5
    Border=1
    Background=1
    ShowPercentage=1
  }
}
Plugin {
  type=dclock
  Config {
    ClockFmt=%a %d %b  %H:%M
    TooltipFmt=%A %d %B %Y
    Action=gnome-calendar
  }
}
EOF

# ---------- 11. PLANK DOCK EMBAIXO ----------
echo "[11/12] Configurando Plank Dock..."
cat > ~/.config/plank/dock1/settings << 'EOF'
[Dock]
Position=3
Alignment=3
HideMode=1
IconSize=52
ItemsAlignment=3
LockItems=false
Monitor=
Offset=0
Theme=Transparent
TooltipsEnabled=true
ZoomEnabled=true
ZoomPercent=140
EOF

# Launchers do Plank
mkdir -p ~/.config/plank/dock1/launchers
for app in firefox pcmanfm lxterminal gimp libreoffice-writer; do
  if [ -f /usr/share/applications/$app.desktop ]; then
    cp /usr/share/applications/$app.desktop ~/.config/plank/dock1/launchers/ 2>/dev/null || true
  fi
done

cat > ~/.config/autostart/plank.desktop << 'EOF'
[Desktop Entry]
Type=Application
Exec=plank
Hidden=false
X-GNOME-Autostart-enabled=true
Name=Plank
EOF

# ---------- 12. ROFI - O NGC DE ESCOLHER APPS (SPOTLIGHT / LAUNCHPAD) ----------
echo "[12/12] Configurando Rofi estilo Spotlight..."
cat > ~/.config/rofi/config.rasi << 'EOF'
configuration {
    modi: "drun,run,window";
    show-icons: true;
    icon-theme: "WhiteSur";
    font: "Inter 11";
    drun-display-format: "{icon} {name}";
    display-drun: "Pesquisar";
    display-run: "Executar";
    display-window: "Janelas";
}
@theme "mac-spotlight"
EOF

mkdir -p ~/.local/share/rofi/themes
cat > ~/.local/share/rofi/themes/mac-spotlight.rasi << 'EOF'
* {
    bg: #1e1e1eF2;
    bg-alt: #2a2a2aF2;
    fg: #FFFFFF;
    selected: #0A84FF;
    border: 0;
    border-radius: 18;
}
window {
    width: 640;
    location: center;
    anchor: center;
    background-color: @bg;
    border-radius: 18;
    padding: 12;
}
mainbox { children: [ inputbar, listview ]; background-color: transparent; }
inputbar { children: [ prompt, entry ]; background-color: @bg-alt; border-radius: 12; padding: 12; }
prompt { background-color: transparent; text-color: @fg; }
entry { background-color: transparent; text-color: @fg; placeholder: "Pesquisar apps, arquivos..."; }
listview { lines: 8; background-color: transparent; spacing: 4; padding: 8 0 0 0; }
element { background-color: transparent; text-color: @fg; border-radius: 10; padding: 10; }
element selected { background-color: @selected; text-color: #FFFFFF; }
element-icon { size: 32px; }
EOF

# ---------- 13. PCMANFM - FINDER ----------
cat > ~/.config/pcmanfm/LXDE/pcmanfm.conf << 'EOF'
[config]
bm_open_method=0
su_cmd=gksu %s
only_icon=0
show_hidden=0
show_mount=1
show_desktop=1
desktop_bg=#2e3440
desktop_fg=#ffffff
desktop_shadow=#000000
desktop_font=Inter 10
always_show_tabs=1
max_tab_chars=32
win_width=900
win_height=600
splitter_pos=150
media_in_new_tab=0
desktop_wallpaper_mode=crop
desktop_wallpaper=~/Imagens/wallpapers/macOS-light.jpg
desktop_text=0
show_trash=1
show_mounts=1
EOF

# ---------- 14. TERMINAL ESTILO MAC ----------
mkdir -p ~/.config/lxterminal
cat > ~/.config/lxterminal/lxterminal.conf << 'EOF'
[general]
fontname=Monospace 11
fgcolor=#ffffff
bgcolor=#1e1e1e
tabpos=top
hidemenubar=0
hideclosebutton=0
hidescrollbar=0
geometry=95x28
autohide=0
EOF

# ---------- 15. PICOM - TRANSPARÊNCIA E SOMBRA ----------
cat > ~/.config/picom/picom.conf << 'EOF'
backend = "glx";
vsync = true;
shadow = true;
shadow-radius = 18;
shadow-opacity = 0.5;
shadow-offset-x = -12;
shadow-offset-y = -8;
fading = true;
fade-in-step = 0.03;
fade-out-step = 0.03;
corner-radius = 14;
rounded-corners-exclude = [ "class_g = 'plank'" ];
blur-background = true;
blur-method = "dual_kawase";
blur-strength = 6;
EOF

cat > ~/.config/autostart/picom.desktop << 'EOF'
[Desktop Entry]
Type=Application
Exec=picom -b
Hidden=false
Name=Picom
EOF

# ---------- 16. WALLPAPER + TELA DE BLOQUEIO ----------
pcmanfm --set-wallpaper ~/Imagens/wallpapers/macOS-light.jpg 2>/dev/null || true
# Troca o wallpaper do lightdm se existir
sudo cp ~/Imagens/wallpapers/macOS-light.jpg /usr/share/backgrounds/macos.jpg 2>/dev/null || true

# ---------- FINAL ----------
echo "=== APLICANDO TUDO ==="
openbox --reconfigure
killall lxpanel 2>/dev/null || true
lxpanel &
killall plank 2>/dev/null || true
plank &
picom -b 2>/dev/null || true

echo ""
echo "=========================================="
echo " PRONTO! MAC-LOCOS COMPLETO INSTALADO"
echo "=========================================="
echo " - Barra em cima estilo Mac: OK"
echo " - Dock Plank embaixo: OK"
echo " - Ícones WhiteSur (bateria nova): OK"
echo " - Menu de Apps: Aperta ALT + ESPAÇO"
echo " - Botões da janela na esquerda: OK"
echo " - Transparência e sombra: OK"
echo ""
echo "REINICIA O PC PRA APLICAR 100%"
echo "Backup original em: ~/backup-locos-original"