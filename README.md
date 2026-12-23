# Config_Entorno_Ubuntu

Dos escritorios con el mismo aspecto para Ubuntu, y una terminal con zsh lista para usar. Al iniciar sesión eliges cuál abrir:

- **GNOME**: el escritorio de Ubuntu, con dock y ventanas normales.
- **Hyprland** (opcional): tiling. Las ventanas se reparten solas la pantalla y se manejan con el teclado.

Hecho y en uso en Ubuntu 26.04 (GNOME 50, Hyprland 0.53).

| Hyprland | GNOME |
|---|---|
| ![Hyprland con tres ventanas repartidas](docs/hyprland.png) | ![Escritorio GNOME](docs/gnome.png) |

**[Guía completa en PDF](docs/Guia_Entorno_Ubuntu.pdf)**: los dos entornos, todos los atajos, personalización y problemas frecuentes.

## Instalar

Abre una terminal **dentro del escritorio GNOME** y ejecuta, sin sudo:

    git clone https://github.com/dpavon-g/Config_Entorno_Ubuntu.git
    cd Config_Entorno_Ubuntu
    bash install.sh --hyprland

Para instalar solo GNOME, quita `--hyprland`; puedes añadirlo más adelante con el mismo comando.
Al terminar, cierra sesión y vuelve a entrar.

Necesita internet. Se puede repetir sin duplicar nada, y después la carpeta se puede mover o borrar
(consérvala si quieres poder usar `restore.sh`). Si el equipo no tenía GNOME, ejecuta antes
`bash install.sh --system`, reinicia, y después el comando de arriba.

## Elegir escritorio

En la pantalla de inicio de sesión, pulsa tu usuario y después el **engranaje** de abajo a la derecha:

- **Ubuntu** abre GNOME.
- **Hyprland** abre el escritorio con tiling. Si sale también «Hyprland (uwsm-managed)», no la uses.

Se recuerda la última elección. Los programas y archivos son los mismos en los dos.

## Atajos

Salen dibujados en el fondo de cada escritorio.

| Iguales en los dos | |
|---|---|
| Super | Buscar y abrir programas |
| Super+Enter | Claude Code con sudo (pide la contraseña; hay que tenerlo instalado) |
| Super+Shift+Enter / Super+E / Super+B | Terminal / archivos / navegador |
| Super+Q / Super+H / Alt+Tab | Cerrar / minimizar / cambiar de ventana |
| Super+V / Super+L | Portapapeles / bloquear |

| Hyprland | |
|---|---|
| Super+flechas | Ir a la ventana de ese lado |
| Super+Shift+flechas | Moverla de sitio |
| Super+Ctrl+flechas | Cambiar su tamaño |
| Super+arrastrar, con el botón izquierdo o el derecho | Mover la ventana / cambiar su tamaño |
| Super+F / Super+G / Super+I | Ocupar todo / dejarla flotante / al lado o debajo |
| Super+1…9 | Ir a otro escritorio. Con Shift, lleva la ventana |
| Super+Shift+H | Ver las minimizadas |
| Super+N / Super+Space | Avisos / idioma del teclado |
| Super+Shift+S / Super+Shift+E | Captura de una zona / salir o apagar |

| GNOME | |
|---|---|
| Super+← → | Media pantalla |
| Super+↑ / Super+↓ | Maximizar / restaurar |
| Super+M | Notificaciones |

| Terminal | |
|---|---|
| Tab, Ctrl+R, Ctrl+T | Autocompletar, historial y archivos, con búsqueda |
| Esc Esc | Añadir sudo al comando |
| `z nombre` | Saltar a una carpeta visitada |

## Personalizar

| | Hyprland | GNOME |
|---|---|---|
| Pantalla | `monitor = …` en `~/.config/hypr/local.conf` | `pantalla`, y después `fondo` |
| Añadir un atajo | `bind = SUPER, T, exec, programa` en `local.conf` | `atajos poner "Super C" "VS Code" code` |
| Lista del fondo | `~/.local/share/gnome-setup/atajos-hyprland.txt`, y `fondo` | `~/.local/share/gnome-setup/atajos.txt`, y `fondo` |
| Aspecto | `files/hyprland/`, y `bash install.sh --user --hyprland` | `files/gnome.dconf`, y `bash install.sh --user` |

Tus cambios de Hyprland van en `~/.config/hypr/local.conf`: es el único archivo suyo que el instalador nunca sobrescribe.
En GNOME, el instalador propone la mejor resolución del monitor y pregunta antes de cambiarla. En Hyprland se usa la más alta.

## Opciones y deshacer

| Opción | Qué hace |
|---|---|
| `--hyprland` | Añade la sesión de Hyprland |
| `--system` | Solo paquetes, zram e inicio de sesión |
| `--user` | Solo la configuración de tu usuario |
| `--no-zram` | Sin swap comprimida |

`bash restore.sh` devuelve GNOME, zsh y kitty a su estado anterior y muestra cómo quitar lo demás, Hyprland incluido.
Las copias se guardan en `~/.local/state/gnome-setup/`.

## Si algo falla

- **Hyprland no arranca:** elige **Ubuntu** en el engranaje. GNOME no depende de él.
- **No sale la barra de Hyprland:** ejecuta `hyprctl dispatch exec '~/.config/hypr/inicio.sh'`.
- **Aviso de «problema del sistema» tras salir de Hyprland:** es un fallo suyo al cerrarse, cuando ya ha terminado. No impide volver a entrar.
- **NVIDIA:** aquí se usa con una, pero Hyprland no le da soporte oficial.
