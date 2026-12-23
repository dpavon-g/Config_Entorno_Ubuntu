#!/bin/sh
# Menú para bloquear, cerrar sesión, suspender o apagar
case "$(printf 'Bloquear\nCerrar sesión\nSuspender\nReiniciar\nApagar\n' | fuzzel --dmenu --lines 5 --prompt 'Salir  ')" in
  Bloquear) loginctl lock-session ;;
  "Cerrar sesión") hyprctl dispatch exit ;;
  Suspender) systemctl suspend ;;
  Reiniciar) systemctl reboot ;;
  Apagar) systemctl poweroff ;;
esac
