// Complemento de PaperWM, que centra siempre una ventana sola.
// Aquí se recuerda dónde la has puesto (borde, centro o un punto libre) y se mantiene.
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const PAPERWM = 'paperwm@paperwm.github.com';
const IMAN = 80; // píxeles a los que una ventana arrastrada se pega al borde o al centro

export default class ColocarVentanas extends Extension {
    async enable() {
        const turno = this._turno = {};
        const dir = Main.extensionManager.lookup(PAPERWM)?.dir;
        if (!dir)
            return;
        // Misma dirección que usa PaperWM: se comparten sus módulos, no se cargan otros
        const cargar = f => import(dir.get_child(f).get_uri());
        try {
            const [tiling, grab, settings] = await Promise.all(['tiling.js', 'grab.js', 'settings.js'].map(cargar));
            if (this._turno === turno)
                this._ampliar(tiling, grab, settings);
        } catch (e) {
            console.error(`${this.uuid}: ${e}`);
        }
    }

    disable() {
        this._turno = null;
        this._originales?.forEach(([proto, nombre, fn]) => (proto[nombre] = fn));
        this._originales = null;
        this._sitios = null;
    }

    _ampliar(Tiling, Grab, Settings) {
        const sitios = this._sitios = new WeakMap(); // ventana → 'izq' | 'der' | x
        this._originales = [];
        const cambiar = (proto, nombre, crear) => {
            const fn = proto[nombre];
            if (typeof fn !== 'function')
                throw new Error(`PaperWM ya no tiene ${nombre}`);
            this._originales.push([proto, nombre, fn]);
            proto[nombre] = crear(fn);
        };

        const medidas = (space, win) => {
            const area = space.workArea(), margen = Settings.prefs.horizontal_margin;
            const ancho = win.get_frame_rect().width;
            return {
                izq: area.x + margen,
                der: area.x + area.width - margen - ancho,
                centro: area.x + Math.round((area.width - ancho) / 2),
            };
        };
        // La única ventana de la fila (o la primera, si es una pila), si hay sitio para moverla
        const sola = space => {
            const win = space.length === 1 ? space[0][0] : null;
            if (!win?.clone || space[0].some(w => w.fullscreen))
                return null;
            const m = medidas(space, win);
            return m.der > m.izq ? win : null;
        };
        const anotar = (space, win, x) => {
            const m = medidas(space, win);
            if (Math.abs(x - m.centro) <= IMAN)
                sitios.delete(win);
            else if (x <= m.izq + IMAN)
                sitios.set(win, 'izq');
            else if (x >= m.der - IMAN)
                sitios.set(win, 'der');
            else
                sitios.set(win, Math.round(x));
        };
        const colocar = space => {
            const win = sola(space);
            if (!win || !sitios.has(win))
                return;
            const m = medidas(space, win), s = sitios.get(win);
            const x = typeof s === 'number' ? Math.min(Math.max(s, m.izq), m.der) : m[s];
            Tiling.move_to(space, win, {x});
        };

        cambiar(Tiling.Space.prototype, 'layout', layout => function (...args) {
            const antes = this._colocando;
            this._colocando = true;
            try {
                layout.apply(this, args);
                colocar(this);
            } finally {
                this._colocando = antes;
            }
        });

        // Si algo la lleva a otro sitio (centrar, deslizar la fila), ese pasa a ser el suyo
        cambiar(Tiling.Space.prototype, 'moveDone', moveDone => function (...args) {
            const win = this._colocando || Main.overview.visible ? null : sola(this);
            if (win && sitios.has(win))
                anotar(this, win, this.targetX + win.clone.targetX);
            return moveDone.apply(this, args);
        });

        cambiar(Tiling.Space.prototype, 'swap', swap => function (dir, win, ...resto) {
            win = win || this.selectedWindow;
            const i = this.indexOf(win), izq = dir === Meta.MotionDirection.LEFT;
            const lateral = izq || dir === Meta.MotionDirection.RIGHT;
            if (i === -1 || !lateral || win.fullscreen || i !== (izq ? 0 : this.length - 1))
                return swap.call(this, dir, win, ...resto);

            // No queda ventana con la que cambiarla: se mueve hacia el borde
            const m = medidas(this, win);
            if (m.der <= m.izq)
                return undefined;
            let x = izq ? m.izq : m.der;
            const unica = sola(this);
            if (unica) {
                const s = sitios.get(unica) ?? 'centro';
                const ahora = typeof s === 'number' ? s : m[s];
                if (izq ? ahora > m.centro : ahora < m.centro)
                    x = m.centro;
                anotar(this, unica, x);
            }
            Tiling.move_to(this, win, {x});
            return undefined;
        });

        // Al soltarla con el ratón se queda donde la dejas
        cambiar(Grab.MoveGrab.prototype, 'end', end => function (...args) {
            const win = this.window, space = this.initialSpace;
            if (win?.clone && this.wasTiled) {
                const unica = !this.dnd && space.indexOf(win) === 0 ? sola(space) : null;
                if (unica)
                    anotar(space, unica, space.cloneContainer.x + win.clone.targetX);
                else if (this.dnd && space.length === 0) {
                    const [px] = global.get_pointer();
                    anotar(space, win, px - space.monitor.x - win.get_frame_rect().width / 2);
                }
            }
            return end.apply(this, args);
        });
    }
}
