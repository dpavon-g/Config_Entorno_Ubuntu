#!/bin/sh
# Captura una zona: la guarda en Imágenes y la copia al portapapeles
zona="$(slurp)" || exit 0
d="$(xdg-user-dir PICTURES)/Capturas de pantalla"; mkdir -p "$d"
f="$d/$(date +%Y-%m-%d_%H-%M-%S).png"
grim -g "$zona" "$f" && wl-copy < "$f" && notify-send "Captura guardada" "$f"
