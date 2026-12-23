#!/usr/bin/env bash
# gnome-setup: escritorio GNOME, sesión opcional de Hyprland con tiling y zsh, repetible en cualquier Ubuntu con GNOME 45 o posterior.
#   ./install.sh              todo (pide sudo para los paquetes)
#   ./install.sh --system     solo paquetes, zram y pantalla de inicio de sesión (root)
#   ./install.sh --user       solo la configuración del usuario (sin sudo)
#   Opciones: --no-zram, --hyprland (añade una sesión con tiling, aparte de GNOME)
set -euo pipefail

DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
STATE="$HOME/.local/state/gnome-setup"
DO_SYSTEM=1 DO_USER=1 ZRAM=1 HYPR=0
for a in "$@"; do case "$a" in
  --system) DO_USER=0 ;;
  --user) DO_SYSTEM=0 ;;
  --no-zram) ZRAM=0 ;;
  --hyprland) HYPR=1 ;;
  -h|--help) sed -n '2,6p' "$0"; exit 0 ;;
  *) echo "Opción desconocida: $a" >&2; exit 2 ;;
esac; done

say()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31m[x] %s\033[0m\n' "$*" >&2; exit 1; }

if [ "$EUID" -eq 0 ] && [ "$DO_USER" = 1 ]; then
  die "Ejecútalo como tu usuario normal, no con sudo (pedirá la contraseña cuando haga falta)."
fi
root() { if [ "$EUID" -eq 0 ]; then "$@"; else sudo "$@"; fi; }

PACKAGES=(zsh git curl unzip xz-utils python3 python3-gi-cairo gir1.2-pango-1.0 dconf-cli kitty
  gnome-tweaks gnome-shell-extension-manager
  papirus-icon-theme bibata-cursor-theme fonts-inter
  eza bat fzf zoxide fd-find ripgrep btop fastfetch)

HYPR_PACKAGES=(hyprland hyprlock hypridle hyprpolkitagent xdg-desktop-portal-hyprland waybar fuzzel
  sway-notification-center swayosd blueman hyprland-qtutils swaybg grim slurp wl-clipboard cliphist playerctl pavucontrol network-manager-gnome)

EXTENSIONS=(blur-my-shell@aunetx just-perfection-desktop@just-perfection
  caffeine@patapon.info clipboard-indicator@tudmotu.com)

# ---------------------------------------------------------------- sistema
system_setup() {
  [ -r /etc/os-release ] && . /etc/os-release
  [ "${ID:-}" = ubuntu ] || warn "Pensado para Ubuntu; aquí hay ${ID:-desconocido}."
  command -v apt-get >/dev/null || die "Hace falta Ubuntu o un derivado con apt."
  say "Paquetes"
  root apt-get update -q || warn "Algún repositorio falló; sigo con los demás."
  local pk=("${PACKAGES[@]}")
  command -v gnome-shell >/dev/null || pk+=(ubuntu-desktop-minimal)
  [ "$ZRAM" = 1 ] && pk+=(systemd-zram-generator)
  # NEEDRESTART_MODE=l: solo lista servicios pendientes, no reinicia ninguno
  local p ok=()
  for p in "${pk[@]}"; do   # versiones antiguas de Ubuntu no tienen todos los paquetes
    if [ -n "$(apt-cache policy "$p" | grep 'Candid' | grep -v '(')" ]; then ok+=("$p"); else warn "$p no existe en este Ubuntu; lo omito."; fi
  done
  root env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l \
    apt-get install -y -q --no-remove "${ok[@]}"

  if [ "$ZRAM" = 1 ]; then
    say "Swap comprimida en RAM (zram)"
    root tee /etc/systemd/zram-generator.conf >/dev/null <<'Z'
# gnome-setup
[zram0]
zram-size = min(ram / 2, 8192)
compression-algorithm = zstd
swap-priority = 100
Z
    root tee /etc/sysctl.d/90-gnome-setup.conf >/dev/null <<'Z'
# gnome-setup: con zram conviene paginar antes y sin lectura anticipada
vm.swappiness = 100
vm.page-cluster = 0
Z
    root systemctl daemon-reload
    root systemctl restart systemd-zram-setup@zram0.service || warn "zram quedará activo al reiniciar."
    root sysctl -q -p /etc/sysctl.d/90-gnome-setup.conf
  fi
}

# Sesión de Hyprland: se elige con el engranaje al iniciar sesión. GNOME no cambia
hypr_system() {
  say "Hyprland"
  if [ -z "$(apt-cache policy hyprland | grep 'Candid' | grep -v '(')" ]; then warn "Este Ubuntu no trae Hyprland; lo omito."; return; fi
  root env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l \
    apt-get install -y -q --no-remove --no-install-recommends "${HYPR_PACKAGES[@]}"
  # Ubuntu los arranca en todos los escritorios; aquí los lanza solo Hyprland
  root systemctl --global disable waybar.service swaync.service hypridle.service hyprpolkitagent.service blueman-applet.service 2>/dev/null || true
  root systemctl disable --now swayosd-libinput-backend.service 2>/dev/null || true   # leería todo el teclado; no hace falta
}
hypr_user() {
  command -v Hyprland >/dev/null || { warn "Hyprland no está instalado: ejecuta antes ./install.sh --system --hyprland"; return; }
  say "Configuración de Hyprland"
  local c="${XDG_CONFIG_HOME:-$HOME/.config}" sh="$HOME/.local/share/gnome-setup" d f b
  b="$STATE/hyprland-antes-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$sh" "$HOME/.local/bin"
  for d in hypr waybar fuzzel swaync swayosd xdg-desktop-portal; do
    if [ -d "$c/$d" ]; then mkdir -p "$b"; cp -a "$c/$d" "$b/"; fi
    mkdir -p "$c/$d"
    for f in "$DIR/files/hyprland/$d"/*; do install -m "$([ -x "$f" ] && echo 755 || echo 644)" "$f" "$c/$d/"; done
  done
  install -m 755 "$DIR/bin/fondo" "$DIR/bin/claude-sudo" "$HOME/.local/bin/"
  mkdir -p "$HOME/.config/autostart"   # el Bluetooth de Hyprland no debe aparecer en GNOME
  printf '[Desktop Entry]\nType=Application\nName=Blueman\nExec=blueman-applet\nHidden=true\n' > "$HOME/.config/autostart/blueman.desktop"
  # Recibir archivos por Bluetooth se queda esperando a un servicio y falla; el resto no lo necesita
  gsettings set org.blueman.general plugin-list "['!TransferService']" 2>/dev/null || true
  install -m 644 "$DIR"/files/wallpaper*.png "$sh/"
  [ -f "$sh/atajos-hyprland.txt" ] || install -m 644 "$DIR/files/hyprland/atajos.txt" "$sh/atajos-hyprland.txt"
  if [ ! -f "$c/hypr/local.conf" ]; then
    { echo "# Ajustes de este equipo. Pantalla: monitor = NOMBRE, 2560x1440@144, 0x0, 1   (nombres: hyprctl monitors)"
      if [ -e /proc/driver/nvidia/version ]; then echo "env = __GLX_VENDOR_LIBRARY_NAME,nvidia"; fi; } > "$c/hypr/local.conf"
  fi
}

# Pantalla de inicio de sesión, con los ajustes que ofrece Ubuntu (no se modifica ningún archivo suyo)
login_screen() {
  local d=/usr/share/gdm/dconf t
  if [ ! -d "$d" ] || [ ! -x /usr/share/gdm/generate-config ]; then warn "No encuentro GDM; dejo el inicio de sesión como está."; return; fi
  say "Pantalla de inicio de sesión"
  t="$(mktemp -d)"   # se comprueba antes en una copia
  cp -L "$d"/[0-9]* "$t/"; cp "$DIR/files/login.dconf" "$t/95-gnome-setup"
  if ! dconf compile "$t.db" "$t"; then rm -rf "$t" "$t.db"; warn "Ajustes no válidos; no la cambio."; return; fi
  rm -rf "$t" "$t.db"
  root install -D -m 644 "$DIR/files/wallpaper-wide.png" /usr/share/backgrounds/gnome-setup/login.png
  root install -m 644 "$DIR/files/login.dconf" "$d/95-gnome-setup"
  root /usr/share/gdm/generate-config || warn "Se aplicará al reiniciar."
}

# ---------------------------------------------------------------- usuario
backup() {
  local b; b="$STATE/backup-$(date +%Y%m%d-%H%M%S)"
  say "Copia de seguridad en $b"
  mkdir -p "$b"
  dconf dump /org/gnome/ > "$b/gnome.dconf"
  local f
  for f in .zshrc .p10k.zsh .config/kitty/kitty.conf; do
    if [ -e "$HOME/$f" ]; then mkdir -p "$b/$(dirname "$f")"; cp -aL "$HOME/$f" "$b/$f"; fi
  done
}

fonts() {
  local d="$HOME/.local/share/fonts/JetBrainsMonoNerd"
  if compgen -G "$d/*.ttf" >/dev/null; then return; fi
  say "Fuente JetBrainsMono Nerd Font"
  local t; t="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$t/f.tar.xz" \
    https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz
  mkdir -p "$d"
  tar -xJf "$t/f.tar.xz" -C "$d" --wildcards 'JetBrainsMonoNerdFont-*.ttf'
  rm -rf "$t"
  fc-cache -f "$d"
}

extensions() {
  say "Extensiones de GNOME"
  local v t u url; v="$(gnome-shell --version | grep -oE '[0-9]+' | head -1)"
  t="$(mktemp -d)"
  READY=()
  for u in "${EXTENSIONS[@]}"; do
    # La web elige la versión compatible con este GNOME
    url="$(curl -fsSL --retry 3 -G https://extensions.gnome.org/extension-info/ \
        --data-urlencode "uuid=$u" -d "shell_version=$v" |
      python3 -I -c 'import json,sys
d=json.load(sys.stdin); m=d.get("shell_version_map",{}).get(sys.argv[1])
print("https://extensions.gnome.org/download-extension/%s.shell-extension.zip?version_tag=%d"%(d["uuid"],m["pk"]) if m else "")' "$v")" || url=""
    if [ -z "$url" ]; then warn "$u no está disponible para GNOME $v; la omito."; continue; fi
    if curl -fsSL --retry 3 -o "$t/$u.zip" "$url" && gnome-extensions install --force "$t/$u.zip"; then
      READY+=("$u"); echo "  ok  $u"
    else warn "No pude instalar $u"; fi
  done
  rm -rf "$t"
}

desktop() {
  say "Aspecto y ajustes de GNOME"
  if grep -qs 'Activar o desactivar' "$HOME/.local/share/gnome-setup/atajos.txt"; then   # apuntes del tiling antiguo
    mv "$HOME/.local/share/gnome-setup/atajos.txt" "$HOME/.local/share/gnome-setup/atajos.txt.antes"
  fi
  python3 -I "$DIR/files/quitar-tiling-antiguo.py"
  dconf load / < "$DIR/files/gnome.dconf"

  # Se copia todo a la carpeta personal: después, esta carpeta se puede mover o borrar
  local sh="$HOME/.local/share/gnome-setup" b
  mkdir -p "$HOME/.local/bin" "$sh"
  for b in fondo pantalla atajos claude-sudo; do install -m 755 "$DIR/bin/$b" "$HOME/.local/bin/$b"; done
  install -m 644 "$DIR"/files/wallpaper*.png "$sh/"
  for b in atajos.txt apps.conf; do   # si ya los has personalizado, se respetan
    [ -f "$sh/$b" ] || install -m 644 "$DIR/files/$b" "$sh/$b"
  done

  # Listas: se añade a lo que ya haya, sin pisarlo
  python3 -I - "${READY[@]}" <<'P'
import ast, subprocess, sys
def get(s, k):
    o = subprocess.check_output(["gsettings", "get", s, k], text=True).strip()
    return ast.literal_eval(o.removeprefix("@as "))
def put(s, k, v): subprocess.check_call(["gsettings", "set", s, k, str(v)])
ready = sys.argv[1:]
sh = "org.gnome.shell"
on = get(sh, "enabled-extensions")
off = [u for u in get(sh, "disabled-extensions") if u not in ready]
put(sh, "enabled-extensions", on + [u for u in ready if u not in on])
put(sh, "disabled-extensions", off)
P
  gsettings set org.gnome.shell disable-user-extensions false

  mkdir -p "$HOME/.config/autostart"
  printf '[Desktop Entry]\nType=Application\nName=Fondo según la pantalla\nExec=%s --vigilar\nNoDisplay=true\n' \
    "$HOME/.local/bin/fondo" > "$HOME/.config/autostart/gnome-setup-fondo.desktop"
}

terminal() {
  say "Kitty"
  local k="$HOME/.config/kitty"
  mkdir -p "$k"
  install -m 644 "$DIR/files/kitty.conf" "$k/gnome-setup.conf"
  touch "$k/kitty.conf"
  grep -qxF 'include gnome-setup.conf' "$k/kitty.conf" ||
    printf '\n# gnome-setup (borra esta línea para quitarlo)\ninclude gnome-setup.conf\n' >> "$k/kitty.conf"
}

clone() { # repo destino
  if [ -d "$2/.git" ]; then git -C "$2" pull -q --ff-only || warn "No pude actualizar $2"
  else git clone -q --depth 1 "https://github.com/$1" "$2"; fi
}

shell_setup() {
  say "Oh My Zsh y plugins"
  local z="$HOME/.oh-my-zsh" c
  [ -d "$z" ] || git clone -q --depth 1 https://github.com/ohmyzsh/ohmyzsh "$z"
  c="$z/custom"
  clone romkatv/powerlevel10k "$c/themes/powerlevel10k"
  clone zsh-users/zsh-autosuggestions "$c/plugins/zsh-autosuggestions"
  clone zsh-users/zsh-completions "$c/plugins/zsh-completions"
  clone zdharma-continuum/fast-syntax-highlighting "$c/plugins/fast-syntax-highlighting"
  clone Aloxaf/fzf-tab "$c/plugins/fzf-tab"
  [ -f "$HOME/.p10k.zsh" ] || install -m 644 "$DIR/files/p10k.zsh" "$HOME/.p10k.zsh"
  install -m 644 "$DIR/files/pre-omz.zsh" "$c/gnome-setup-pre.zshrc"   # la extensión evita la autocarga
  install -m 644 "$DIR/files/post-omz.zsh" "$c/gnome-setup.zsh"        # esta la autocarga Oh My Zsh

  local rc="$HOME/.zshrc"
  if ! grep -q 'oh-my-zsh.sh' "$rc" 2>/dev/null; then
    { [ -f "$rc" ] && cat "$rc"; cat "$DIR/files/zshrc"; } > "$rc.gnome-setup"
    mv "$rc.gnome-setup" "$rc"
  fi
  if ! grep -q 'gnome-setup-pre.zshrc' "$rc"; then
    python3 -I - "$rc" <<'P'
import re, sys
f = sys.argv[1]; s = open(f).read()
line = 'source "$ZSH/custom/gnome-setup-pre.zshrc"  # gnome-setup\n'
s, n = re.subn(r'^(?=\s*(?:source|\.)\s+\S*oh-my-zsh\.sh)', lambda m: line, s, count=1, flags=re.M)
if not n: sys.exit("No encuentro la línea que carga oh-my-zsh.sh en " + f)
open(f, "w").write(s)
P
  fi
  zsh -n "$rc"
  if [ "$(getent passwd "$(id -un)" | cut -d: -f7)" != "$(command -v zsh)" ]; then
    if [ "$DO_SYSTEM" = 1 ]; then sudo chsh -s "$(command -v zsh)" "$(id -un)"
    else warn "Para usar zsh por defecto: chsh -s $(command -v zsh)"; fi
  fi
}

user_setup() {
  # Sin sesión gráfica (p. ej. por SSH) hace falta un bus propio para dconf
  if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    if [ -S "/run/user/$UID/bus" ]; then export DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$UID/bus"
    else die "No hay sesión D-Bus. Inicia sesión en el escritorio y repite con --user."; fi
  fi
  backup; fonts; extensions; desktop; terminal; shell_setup
  say "Pantalla"
  python3 "$HOME/.local/bin/pantalla" || true
  python3 "$HOME/.local/bin/atajos" --sin-fondo || warn "Revisa los atajos con: atajos editar"
  python3 "$HOME/.local/bin/fondo" || warn "No pude poner el fondo; ejecuta 'fondo' dentro de GNOME."
  say "Listo. Cierra sesión y vuelve a entrar para cargar las extensiones."
  echo "    Deshacer: $DIR/restore.sh"
}

if [ "$DO_SYSTEM" = 1 ]; then system_setup; login_screen; if [ "$HYPR" = 1 ]; then hypr_system; fi; fi
if [ "$DO_USER" = 1 ]; then user_setup; if [ "$HYPR" = 1 ]; then hypr_user; fi; fi
