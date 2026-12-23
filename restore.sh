#!/usr/bin/env bash
# Vuelve al estado anterior. Sin argumentos usa la copia más antigua (la original).
#   ./restore.sh [carpeta-de-copia]
set -euo pipefail
[ "$EUID" -ne 0 ] || { echo "Ejecútalo como tu usuario, sin sudo." >&2; exit 1; }
S="$HOME/.local/state/gnome-setup"
B="${1:-$(find "$S" -maxdepth 1 -name 'backup-*' -type d 2>/dev/null | sort | head -1)}"
[ -n "$B" ] && [ -f "$B/gnome.dconf" ] || { echo "No encuentro ninguna copia en $S" >&2; exit 1; }
echo "Se restaurarán los ajustes de GNOME, .zshrc, .p10k.zsh y kitty.conf desde $B"
echo "Se perderán los cambios que hayas hecho en ellos después de esa copia."
read -rp "¿Continuar? [s/N] " r; [[ "$r" =~ ^[sSyY]$ ]] || exit 0
dconf reset -f /org/gnome/
dconf load /org/gnome/ < "$B/gnome.dconf"
for f in .zshrc .p10k.zsh .config/kitty/kitty.conf; do
  if [ -e "$B/$f" ]; then cp -a "$B/$f" "$HOME/$f"; fi
done
rm -f "$HOME/.oh-my-zsh/custom/gnome-setup.zsh" "$HOME/.config/autostart/"{gnome-setup-tiling,gnome-setup-fondo,blueman}.desktop
echo "Hecho. Cierra sesión y vuelve a entrar."
echo "Los paquetes siguen instalados. Para quitar zram:"
echo "  sudo rm /etc/systemd/zram-generator.conf /etc/sysctl.d/90-gnome-setup.conf   (y reinicia)"
echo "Para volver al inicio de sesión de Ubuntu:"
echo "  sudo rm -r /usr/share/gdm/dconf/95-gnome-setup /usr/share/backgrounds/gnome-setup && sudo /usr/share/gdm/generate-config"
echo "Si instalaste Hyprland, para quitarlo:"
echo "  sudo apt remove hyprland waybar fuzzel sway-notification-center swayosd blueman swaybg hyprlock hypridle hyprpolkitagent xdg-desktop-portal-hyprland"
echo "  Su configuración está en ~/.config: hypr, waybar, fuzzel, swaync, swayosd y xdg-desktop-portal."
echo "  Si ya tenías alguna de esas carpetas, la copia anterior está en $S/hyprland-antes-*"
