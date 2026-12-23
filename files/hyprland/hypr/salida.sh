#!/bin/sh
# Al salir: primero los programas que volverían a pedir estos servicios y después los servicios
pkill -U "$(id -u)" -x 'swaync-client|waybar'
systemctl --user stop --no-block xdg-desktop-portal.service xdg-desktop-portal-gtk.service xdg-desktop-portal-hyprland.service swaync.service
