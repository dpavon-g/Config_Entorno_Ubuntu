# Config_Entorno_Ubuntu

Escritorio GNOME y zsh listos para usar en Ubuntu. Hecho y probado en 26.04 (GNOME 50).

![Escritorio](docs/escritorio.png)

**[Guía completa en PDF](docs/Guia_Entorno_Ubuntu.pdf)**: todo lo que incluye, atajos, personalización y problemas frecuentes.

## Instalar

1. Abre una terminal **dentro del escritorio GNOME**.
2. Ejecuta, sin sudo:

       git clone https://github.com/dpavon-g/Config_Entorno_Ubuntu.git
       cd Config_Entorno_Ubuntu
       bash install.sh

3. Cierra sesión y vuelve a entrar.

Necesita internet. Se puede repetir sin duplicar nada, y al terminar la carpeta se puede mover o borrar
(consérvala si quieres poder usar `restore.sh`). Si el equipo no tenía GNOME, ejecuta antes
`bash install.sh --system`, reinicia, y después `bash install.sh`.

## La pantalla

No se copia la resolución de ningún equipo. El instalador mira el monitor conectado, propone su resolución y
frecuencia más altas y **pregunta antes de cambiar nada**.

- Un monitor conectado con dos cables: propone usar solo el mejor y apagar el otro. Si lo usas dividido en dos, di que no.
- Varios monitores distintos: no los toca; se ajustan en Configuración > Pantallas.
- Si cambias de monitor: ejecuta `pantalla` y después `fondo`.

## Comandos y atajos

| | |
|---|---|
| Super+Shift+T, `tiling on`, `tiling off` | Activar o desactivar el tiling |
| Super+← → | Cambiar de ventana |
| Super+Ctrl+← →, o arrastrar el borde | Más estrecha / más ancha |
| Super+R / F | Alternar anchos / todo el ancho |
| Super+Shift+← → / Super+C | Mover solo esa ventana, hasta la siguiente o el borde / centrar |
| Super+I / O | Apilar la de la derecha / sacar de la pila |
| Super+G / H / Q | Flotante / minimizar / cerrar |
| Super+Enter | Claude Code con sudo (pide la contraseña; hay que tenerlo instalado) |
| Super+Shift+Enter / Super+E / Super+B | Terminal / archivos / navegador |
| `atajos poner "Super C" "VS Code" code` | Añadir un atajo (`atajos editar`, `ver` y `quitar`) |
| `pantalla` | Buscar el mejor modo del monitor (`--ver` solo lo muestra) |
| `fondo` | Volver a poner el fondo (`--sin-notas` lo deja limpio) |
| Super+V / Super+M | Portapapeles / notificaciones |
| Tab, Ctrl+R, Ctrl+T (terminal) | Autocompletar, historial y archivos, con búsqueda |
| Esc Esc (terminal) | Añadir sudo al comando |
| `z nombre` | Saltar a una carpeta visitada |

El tiling (PaperWM) arranca encendido: las ventanas van en fila, cada una con su ancho.

## Personalizar

- Apuntes del fondo: edita `~/.local/share/gnome-setup/atajos.txt` y ejecuta `fondo`. Para los equipos nuevos, `files/atajos.txt`.
- Aspecto, dock y extensiones: `files/gnome.dconf`, y repite `bash install.sh --user`.
- Inicio de sesión: `files/login.dconf`, y repite `bash install.sh --system`.
- Fondo: `files/wallpaper.png` (16:9) y `files/wallpaper-wide.png` (32:9).

## Opciones y deshacer

- `--system` solo paquetes, zram e inicio de sesión, `--user` solo configuración, `--no-zram` sin swap comprimida.
- `bash restore.sh` vuelve al estado anterior (copias en `~/.local/state/gnome-setup/`). Los paquetes se quedan.
