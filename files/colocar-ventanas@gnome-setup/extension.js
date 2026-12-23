// Complemento de PaperWM, que coloca las ventanas en una tira sin huecos y centra la que está sola.
// Aquí, mientras quepan todas en pantalla, cada columna recuerda su sitio y se mueve sin arrastrar
// a las demás. Si no caben, PaperWM funciona como siempre.
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const PAPERWM = 'paperwm@paperwm.github.com';
const IMAN = 80; // píxeles a los que una ventana arrastrada se pega al borde o al centro

// ventana → 'izq' | 'der' | 'centro' | x. Fuera de la clase para que sobreviva al bloqueo de pantalla
const sitios = new WeakMap();

export default class ColocarVentanas extends Extension {
    async enable() {
        const turno = this._turno = {};
        this._proteger();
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
        global.display.disconnectObject(this);
        this._protegidas?.forEach(w => w.disconnectObject(this));
        this._protegidas = null;
    }

    // PaperWM revisa el alto de una ventana durante un segundo tras cambiarla de escritorio o hacerla
    // flotante. Si se cierra en ese rato, la redimensiona cuando ya no existe y GNOME Shell se cae.
    // Con el alto en NaN, PaperWM se salta ese paso.
    _proteger() {
        const protegidas = this._protegidas = new Set();
        const vigilar = win => {
            protegidas.add(win);
            win.connectObject('unmanaging', () => {
                protegidas.delete(win);
                Object.defineProperty(win, '_targetHeight', {get: () => NaN, set: () => {}, configurable: true});
            }, this);
        };
        global.display.connectObject('window-created', (_d, win) => vigilar(win), this);
        global.get_window_actors().forEach(a => vigilar(a.meta_window));
    }

    _ampliar(Tiling, Grab, Settings) {
        this._originales = [];
        const cambiar = (proto, nombre, crear) => {
            const fn = proto[nombre];
            if (typeof fn !== 'function')
                throw new Error(`PaperWM ya no tiene ${nombre}`);
            this._originales.push([proto, nombre, fn]);
            proto[nombre] = crear(fn);
        };
        const Space = Tiling.Space.prototype, MoveGrab = Grab.MoveGrab.prototype;

        // ---- Medidas. Todas las x son respecto al monitor
        const ancho = (space, col) => {
            const win = col.includes(space.selectedWindow) ? space.selectedWindow : col[0];
            const p = win.preferredWidth; // ventana recién abierta, aún sin su tamaño
            if (p?.unit === 'px' && p.value > 0)
                return p.value;
            if (p?.unit === '%' && p.value > 0) {
                const libre = space.workArea().width - Settings.prefs.horizontal_margin * 2 - Settings.prefs.window_gap;
                return Math.floor(libre * Math.min(p.value / 100, 1));
            }
            return win._fullscreen_frame?.tiledWidth ?? win.get_frame_rect().width;
        };
        // Columnas con su ancho y su x actual, o null si no caben todas a la vez
        const medir = space => {
            const cols = [...space].filter(c => c.length && c.every(w => w.clone));
            if (!cols.length || cols.length !== space.length || cols.some(c => c.some(w => w.fullscreen)))
                return null;
            const area = space.workArea(), margen = Settings.prefs.horizontal_margin, gap = Settings.prefs.window_gap;
            const izq = area.x + margen, der = area.x + area.width - margen;
            const anchos = cols.map(c => ancho(space, c));
            const total = anchos.reduce((a, b) => a + b, gap * (cols.length - 1));
            if (total > der - izq)
                return null;
            return {cols, anchos, gap, izq, der, xs: cols.map(c => space.targetX + c[0].clone.targetX)};
        };
        const centro = (m, w) => Math.round((m.izq + m.der - w) / 2);
        const anotar = (m, i, x, iman = 1) => {
            const w = m.anchos[i];
            let s = Math.round(x);
            if (x <= m.izq + iman)
                s = 'izq';
            else if (x >= m.der - w - iman)
                s = 'der';
            else if (Math.abs(x - centro(m, w)) <= iman)
                s = 'centro';
            m.cols[i].forEach(win => sitios.set(win, s));
        };

        // x de cada columna según su sitio, sin solaparse ni cambiar de orden.
        // null si no hay ninguna colocada a mano: manda PaperWM
        const planear = space => {
            const m = medir(space);
            if (!m || !m.cols.some(c => sitios.has(c[0])))
                return null;
            const n = m.cols.length, xs = [];
            const deseada = i => {
                const s = sitios.get(m.cols[i][0]), w = m.anchos[i];
                return s === 'izq' ? m.izq : s === 'der' ? m.der - w : s === 'centro' ? centro(m, w) : s;
            };
            for (let i = 0; i < n; i++) {
                const minimo = i ? xs[i - 1] + m.anchos[i - 1] + m.gap : m.izq;
                let x = deseada(i);
                if (x === undefined) { // nueva: pegada a la anterior o, si es la primera, a la siguiente
                    const sig = i === 0 && n > 1 ? deseada(1) : undefined;
                    x = sig === undefined ? minimo : sig - m.gap - m.anchos[i];
                }
                xs.push(Math.max(x, minimo));
            }
            for (let i = n - 1, tope = m.der; i >= 0; i--) {
                xs[i] = Math.min(xs[i], tope - m.anchos[i]);
                tope = xs[i] - m.gap;
            }
            const plan = new Map();
            m.cols.forEach((c, i) => c.forEach(w => plan.set(w, xs[i])));
            return plan;
        };

        // ---- Colocación. La tira se queda quieta en _base y cada columna lleva su propia x
        cambiar(Space, 'layout', layout => function (...args) {
            if (this._colocando)
                return layout.apply(this, args);
            this._colocando = true;
            try {
                const plan = this._plan = planear(this);
                if (plan)
                    this._base ??= this.targetX;
                else if (this._base !== undefined)
                    soltar(this);
                layout.apply(this, args);
                const win = this[0]?.[0];
                if (plan && win && plan.has(win))
                    Tiling.move_to(this, win, {x: plan.get(win), animate: args[0] ?? true});
            } finally {
                this._plan = null;
                this._colocando = false;
            }
            return undefined;
        });
        cambiar(Space, 'layoutColumnSimple', fn => function (wins, x, ...resto) {
            const sitio = this._plan?.get(wins[0]);
            return fn.call(this, wins, sitio === undefined ? x : sitio - this._base, ...resto);
        });
        // Vuelve a la tira normal sin que se note: lo que se desplaza la tira se descuenta a las ventanas
        const soltar = space => {
            const primera = space[0]?.[0]?.clone;
            delete space._base;
            if (!primera)
                return;
            const d = primera.targetX - Settings.prefs.window_gap;
            space.targetX += d;
            space.cloneContainer.x += d;
            space.getWindows().forEach(w => {
                w.clone.targetX -= d;
                w.clone.x -= d;
            });
        };

        // PaperWM quiere desplazar la tira entera (centrar, gestos). Se recoloca antes del siguiente fotograma
        const revisar = space => {
            if (space._base === undefined || space.targetX === space._base || space._revisando ||
                space._colocando || space._arrastrando || space._layoutQueued || Main.overview.visible)
                return;
            const m = medir(space), i = space.indexOf(space.selectedWindow);
            if (m && i >= 0 && Math.abs(m.xs[i] - centro(m, m.anchos[i])) <= 1) { // ha pedido centrarla
                const d = space.targetX - space._base;
                m.cols.forEach((_, k) => anotar(m, k, k === i ? m.xs[k] : m.xs[k] - d));
            }
            space._revisando = true;
            Promise.resolve().then(() => {
                space._revisando = false;
                if (space._base !== undefined && !space._arrastrando && this._originales)
                    space.layout();
            }).catch(e => console.error(`${this.uuid}: ${e}`));
        };
        cambiar(Space, 'startAnimate', fn => function (...args) {
            revisar(this);
            return fn.apply(this, args);
        });
        cambiar(Space, 'moveDone', fn => function (...args) {
            revisar(this);
            return fn.apply(this, args);
        });

        // ---- Teclado: avanza hasta la siguiente ventana o el borde; si ya la toca, se cambian de sitio
        cambiar(Space, 'swap', swap => function (dir, win, ...resto) {
            win = win || this.selectedWindow;
            const izq = dir === Meta.MotionDirection.LEFT, i = this.indexOf(win);
            if (i === -1 || (!izq && dir !== Meta.MotionDirection.RIGHT))
                return swap.call(this, dir, win, ...resto);
            const j = izq ? i - 1 : i + 1, vecina = j >= 0 && j < this.length;
            const m = medir(this);
            if (!m) { // no caben: tira normal, y en los extremos se desliza entera
                if (vecina)
                    return swap.call(this, dir, win, ...resto);
                const area = this.workArea(), margen = Settings.prefs.horizontal_margin, w = win.get_frame_rect().width;
                if (!win.fullscreen && w < area.width - 2 * margen)
                    Tiling.move_to(this, win, {x: izq ? area.x + margen : area.x + area.width - margen - w});
                return undefined;
            }

            const x = m.xs[i], w = m.anchos[i];
            let destino = izq
                ? vecina ? m.xs[j] + m.anchos[j] + m.gap : m.izq
                : vecina ? m.xs[j] - m.gap - w : m.der - w;
            if (vecina && Math.abs(destino - x) <= 2) {
                if (this._base !== undefined) {
                    const a = Math.min(i, j), b = Math.max(i, j), fin = m.xs[b] + m.anchos[b];
                    m.cols.forEach((_, k) => anotar(m, k, k === a ? fin - m.anchos[a] : k === b ? m.xs[a] : m.xs[k]));
                }
                return swap.call(this, dir, win, ...resto);
            }
            const c = centro(m, w);
            if (this.length === 1 && (izq ? x > c + 1 : x < c - 1))
                destino = c;
            m.cols.forEach((_, k) => anotar(m, k, k === i ? destino : m.xs[k]));
            this.layout();
            return undefined;
        });

        // ---- Ratón: se arrastra solo esa ventana y se queda donde la sueltas
        cambiar(MoveGrab, 'begin', begin => function (...args) {
            begin.apply(this, args);
            const space = this.initialSpace;
            if (!this.wasTiled || !space || space.indexOf(this.window) === -1 || !medir(space))
                return;
            space._arrastrando = true;
            if (space._base !== undefined)
                space.cloneContainer.x = space._base;
            this._quieta = space.targetX = space.cloneContainer.x;
        });
        cambiar(MoveGrab, 'motion', motion => function (...args) {
            motion.apply(this, args);
            const clone = this.window?.clone;
            if (this._quieta === undefined || this.dnd || !clone)
                return;
            const tira = this.initialSpace.cloneContainer;
            clone.x = clone.targetX + tira.x - this._quieta;
            this.initialSpace.targetX = tira.x = this._quieta;
        });
        cambiar(MoveGrab, 'beginDnD', fn => function (...args) {
            if (!this.dnd && this._quieta !== undefined)
                this.initialSpace.targetX = this.initialSpace.cloneContainer.x = this._quieta;
            return fn.apply(this, args);
        });
        // Empuja la tira al tocar el borde de la pantalla: aquí no hace falta
        cambiar(MoveGrab, '_dragDrfit', fn => function (...args) {
            return this._quieta === undefined ? fn.apply(this, args) : undefined;
        });
        cambiar(MoveGrab, 'end', end => function (...args) {
            const win = this.window, space = this.initialSpace;
            if (this._quieta !== undefined && win?.clone) {
                if (this.dnd)
                    this._soltarEn(win);
                else
                    reordenar(space, win, this._quieta + win.clone.x);
            }
            delete space?._arrastrando;
            return end.apply(this, args);
        });
        MoveGrab._soltarEn = function (win) {
            const destino = this.dndTarget;
            const [px] = global.get_pointer();
            if (destino?.position.length === 2) // dentro de una pila: hereda su sitio
                sitios.set(win, sitios.get(destino.space[destino.position[0]]?.[0]));
            else
                sitios.set(win, Math.round(px - (destino?.space ?? this.initialSpace).monitor.x - win.get_frame_rect().width / 2));
            if (sitios.get(win) === undefined)
                sitios.delete(win);
        };
        this._originales.push([MoveGrab, '_soltarEn', undefined]);
        const reordenar = (space, win, x) => {
            const m = medir(space), i = space.indexOf(win);
            if (!m || i === -1 || Math.abs(x - m.xs[i]) < 3) // un clic, no un arrastre
                return;
            const mitad = x + m.anchos[i] / 2;
            m.cols.forEach((_, k) => k !== i && anotar(m, k, m.xs[k]));
            anotar(m, i, x, IMAN);
            const k = m.cols.filter((_, n) => n !== i && m.xs[n] + m.anchos[n] / 2 < mitad).length;
            for (let a = i; a !== k; a += Math.sign(k - a)) {
                const b = a + Math.sign(k - a);
                [space[a], space[b]] = [space[b], space[a]];
            }
        };

        // Tras el bloqueo de pantalla, cada una vuelve a su sitio
        Tiling.spaces?.forEach(space => space.layout());
    }
}
