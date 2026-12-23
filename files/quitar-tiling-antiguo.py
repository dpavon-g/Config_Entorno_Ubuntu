"""Quita PaperWM, que usaban versiones anteriores, y devuelve a GNOME los atajos que ocupaba."""
import ast, json, os, shutil, subprocess
def out(*a): return subprocess.run(a, text=True, capture_output=True).stdout.strip()
def run(*a): subprocess.run(a, check=False)
OURS = ("paperwm@paperwm.github.com", "colocar-ventanas@gnome-setup")
base = os.path.expanduser("~/.local/share/gnome-shell/extensions/")
P = "/org/gnome/shell/extensions/paperwm/"
if any(os.path.isdir(base + u) for u in OURS) or out("dconf", "list", P):
    saved = out("dconf", "read", P + "restore-keybinds")
    try: keys = json.loads(ast.literal_eval(saved)) if saved else {}
    except (ValueError, SyntaxError): keys = {}
    for k, v in keys.items(): run("gsettings", "reset", v["schema_id"], k)
    for s, k in (("desktop.wm.keybindings", "maximize"), ("desktop.wm.keybindings", "unmaximize"),
                 ("mutter", "attach-modal-dialogs"), ("mutter", "workspaces-only-on-primary"),
                 ("mutter.keybindings", "toggle-tiled-left"), ("mutter.keybindings", "toggle-tiled-right")):
        run("gsettings", "reset", "org.gnome." + s, k)
    run("dconf", "reset", "-f", P)
    print("  PaperWM quitado; atajos de GNOME recuperados:", len(keys))
for u in OURS: shutil.rmtree(base + u, ignore_errors=True)

SH, MK = "org.gnome.shell", "org.gnome.settings-daemon.plugins.media-keys"
def get(s, k): return ast.literal_eval(out("gsettings", "get", s, k).removeprefix("@as "))
UB = "tiling-assistant@ubuntu.com"   # medias pantallas de Ubuntu, como viene de serie
on = [u for u in get(SH, "enabled-extensions") if u not in OURS]
if os.path.isdir("/usr/share/gnome-shell/extensions/" + UB) and UB not in on: on.append(UB)
run("gsettings", "set", SH, "enabled-extensions", str(on))
run("gsettings", "set", SH, "disabled-extensions", str([u for u in get(SH, "disabled-extensions") if u not in (*OURS, UB)]))
key = "/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/gnome-setup-tiling/"
ks = get(MK, "custom-keybindings")
if key in ks: run("gsettings", "set", MK, "custom-keybindings", str([k for k in ks if k != key]))
run("dconf", "reset", "-f", key)
for f in ("~/.config/autostart/gnome-setup-tiling.desktop", "~/.local/bin/tiling"):
    f = os.path.expanduser(f)
    if os.path.exists(f): os.remove(f)
