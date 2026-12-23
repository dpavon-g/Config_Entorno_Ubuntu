#!/bin/sh
# Alterna entre flotante (con un tamaño cómodo y centrada) y encajada
if hyprctl activewindow -j | grep -q '"floating": true'; then hyprctl dispatch settiled
else hyprctl --batch "dispatch setfloating; dispatch resizeactive exact 40% 70%; dispatch centerwindow"; fi
