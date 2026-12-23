#!/bin/sh
# Arranca la barra y los avisos. Al volver a entrar sin reiniciar pueden quedar servicios de la sesión
# anterior, sin pantalla, y la barra se quedaría esperándolos: primero se quitan.
P="xdg-desktop-portal-gtk.service xdg-desktop-portal-hyprland.service"
S="xdg-desktop-portal.service $P swaync.service"
dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP
pkill -U "$(id -u)" -x swaync-client
for n in 1 2 3; do
  systemctl --user kill -s KILL $S 2>/dev/null
  timeout 5 systemctl --user stop $S
  systemctl --user reset-failed $S 2>/dev/null
  # Uno a uno y en este orden: si los pide el principal, D-Bus puede seguir esperando una petición antigua
  for s in $P xdg-desktop-portal.service swaync.service; do timeout 5 systemctl --user start $s; done
  gdbus call --session --timeout 2 --dest org.freedesktop.portal.Desktop --object-path /org/freedesktop/portal/desktop \
    --method org.freedesktop.portal.Settings.ReadOne org.freedesktop.appearance color-scheme >/dev/null 2>&1 && break
done
exec waybar
