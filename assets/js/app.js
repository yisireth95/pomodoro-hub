// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/pomodoro_hub";
import topbar from "../vendor/topbar";

let Hooks = {};

Hooks.PlannerBlock = {
  mounted() {
    this.pxPerHour = parseInt(this.el.dataset.pxPerHour, 10);
    this.startHour = parseInt(this.el.dataset.startHour, 10);
    this.dragging = false;

    this.el.addEventListener("pointerdown", (e) => this.startDrag(e));
  },

  startDrag(e) {
    if (e.target.closest("[data-delete-block]")) return 
    e.preventDefault();
    e.stopPropagation();
    this.dragging = true;
    this.startY = e.clientY;
    this.startTop = parseFloat(this.el.style.top);
    this.el.setPointerCapture(e.pointerId);

    this.onMove = (ev) => this.handleMove(ev);
    this.onUp = (ev) => this.handleUp(ev);
    window.addEventListener("pointermove", this.onMove);
    window.addEventListener("pointerup", this.onUp);
  },

  handleMove(e) {
    if (!this.dragging) return;
    const delta = e.clientY - this.startY;
    const newTop = Math.max(0, this.startTop + delta);
    this.el.style.top = `${newTop}px`;
  },

  handleUp() {
    this.dragging = false;
    window.removeEventListener("pointermove", this.onMove);
    window.removeEventListener("pointerup", this.onUp);

    const step = this.pxPerHour / 4; // franjas de 15 minutos
    const finalTop = parseFloat(this.el.style.top);
    const snappedTop = Math.round(finalTop / step) * step;
    this.el.style.top = `${snappedTop}px`;

    const totalMinutes =
      Math.round((snappedTop / this.pxPerHour) * 60) + this.startHour * 60;
    const hh = String(Math.floor(totalMinutes / 60)).padStart(2, "0");
    const mm = String(totalMinutes % 60).padStart(2, "0");

    this.pushEvent("move_block", {
      id: this.el.dataset.blockId,
      start_time: `${hh}:${mm}`,
    });
  },
};

Hooks.PlannerGrid = {
  mounted() {
    this.pxPerHour = parseInt(this.el.dataset.pxPerHour, 10);
    this.startHour = parseInt(this.el.dataset.startHour, 10);
    this.drawing = false;
    this.el.addEventListener("pointerdown", (e) => this.startDraw(e));
  },
  startDraw(e) {
    // si el clic empezó sobre un bloque existente, no dibujamos uno nuevo
    if (e.target.closest("[data-block-id]")) return;

    this.drawing = true;
    const rect = this.el.getBoundingClientRect();
    this.startY = e.clientY - rect.top;

    this.ghost = document.createElement("div");
    this.ghost.style.position = "absolute";
    this.ghost.style.left = "60px";
    this.ghost.style.right = "8px";
    this.ghost.style.top = `${this.startY}px`;
    this.ghost.style.height = "0px";
    this.ghost.style.background = "rgba(228, 87, 46, 0.35)";
    this.ghost.style.border = "1px dashed #E4572E";
    this.ghost.style.pointerEvents = "none";
    this.el.appendChild(this.ghost);

    this.el.setPointerCapture(e.pointerId);
    this.onMove = (ev) => this.handleMove(ev);
    this.onUp = (ev) => this.handleUp(ev);
    window.addEventListener("pointermove", this.onMove);
    window.addEventListener("pointerup", this.onUp);
  },
  handleMove(e) {
    if (!this.drawing) return;
    const rect = this.el.getBoundingClientRect();
    const currentY = e.clientY - rect.top;
    const top = Math.min(this.startY, currentY);
    const height = Math.abs(currentY - this.startY);
    this.ghost.style.top = `${top}px`;
    this.ghost.style.height = `${height}px`;
  },
  handleUp(e) {
    if (!this.drawing) return;
    this.drawing = false;
    window.removeEventListener("pointermove", this.onMove);
    window.removeEventListener("pointerup", this.onUp);

    const rect = this.el.getBoundingClientRect();
    const endY = e.clientY - rect.top;
    let top = Math.min(this.startY, endY);
    let bottom = Math.max(this.startY, endY);

    this.ghost.remove();
    this.ghost = null;

    const step = this.pxPerHour / 4; // 15 minutos
    top = Math.round(top / step) * step;
    bottom = Math.round(bottom / step) * step;

    let durationPx = bottom - top;
    if (durationPx < step) durationPx = step; // mínimo 15 min

    const startTotalMinutes =
      Math.round((top / this.pxPerHour) * 60) + this.startHour * 60;
    const durationMinutes = Math.round((durationPx / this.pxPerHour) * 60);

    const hh = String(Math.floor(startTotalMinutes / 60)).padStart(2, "0");
    const mm = String(startTotalMinutes % 60).padStart(2, "0");

    this.pushEvent("open_new_block_form", {
      start_time: `${hh}:${mm}`,
      duration_minutes: durationMinutes,
    });
  },
};


Hooks.PlannerBlockResize = {
  mounted() {
    this.pxPerHour = parseInt(this.el.dataset.pxPerHour, 10);
    this.resizing = false;
    this.el.addEventListener("pointerdown", (e) => this.startResize(e));
  },

  startResize(e) {
    e.preventDefault();
    e.stopPropagation();
    this.resizing = true;
    this.startY = e.clientY;
    this.blockEl = this.el.parentElement;
    this.startHeight = parseFloat(this.blockEl.style.height);
    this.el.setPointerCapture(e.pointerId);

    this.onMove = (ev) => this.handleMove(ev);
    this.onUp = (ev) => this.handleUp(ev);
    window.addEventListener("pointermove", this.onMove);
    window.addEventListener("pointerup", this.onUp);
  },

  handleMove(e) {
    if (!this.resizing) return;
    const delta = e.clientY - this.startY;
    const step = this.pxPerHour / 4;
    const newHeight = Math.max(step, this.startHeight + delta);
    this.blockEl.style.height = `${newHeight}px`;
  },

  handleUp() {
    this.resizing = false;
    window.removeEventListener("pointermove", this.onMove);
    window.removeEventListener("pointerup", this.onUp);

    const step = this.pxPerHour / 4; // 15 minutos
    const finalHeight = parseFloat(this.blockEl.style.height);
    let snappedHeight = Math.round(finalHeight / step) * step;
    if (snappedHeight < step) snappedHeight = step;
    this.blockEl.style.height = `${snappedHeight}px`;

    const durationMinutes = Math.round((snappedHeight / this.pxPerHour) * 60);

    this.pushEvent("resize_block", {
      id: this.blockEl.dataset.blockId,
      duration_minutes: durationMinutes,
    });
  },
};






// Temporizador Pomodoro: muestra el tiempo en el título de la pestaña y avisa
// con un sonido y una notificación del navegador cuando termina una fase.
Hooks.PomodoroTimer = {
  mounted() {
    this.originalTitle = document.title;
    this.updateTitle();

    // Pedimos permiso para notificar la primera vez que se pulsa "Iniciar".
    this.el.addEventListener("click", (e) => {
      if (e.target.closest("[data-request-notifications]") && "Notification" in window &&
          Notification.permission === "default") {
        Notification.requestPermission();
      }
    });

    this.handleEvent("pomodoro:finished", ({ message }) => {
      this.beep();
      if ("Notification" in window && Notification.permission === "granted") {
        new Notification("Podaily", { body: message, icon: "/images/launchericon-192x192.png" });
      }
    });
  },
  updated() {
    this.updateTitle();
  },
  destroyed() {
    document.title = this.originalTitle;
  },
  updateTitle() {
    const { remaining, phase, running } = this.el.dataset;
    document.title = running === "true" ? `${remaining} · ${phase} — Podaily` : this.originalTitle;
  },
  beep() {
    try {
      const ctx = new (window.AudioContext || window.webkitAudioContext)();
      [0, 0.35, 0.7].forEach((delay) => {
        const osc = ctx.createOscillator();
        const gain = ctx.createGain();
        osc.frequency.value = 880;
        gain.gain.setValueAtTime(0.2, ctx.currentTime + delay);
        gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + delay + 0.3);
        osc.connect(gain).connect(ctx.destination);
        osc.start(ctx.currentTime + delay);
        osc.stop(ctx.currentTime + delay + 0.3);
      });
    } catch (_e) {
      // Sin audio disponible: nos quedamos solo con la notificación.
    }
  },
};

const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken, tz_offset: new Date().getTimezoneOffset() },
  hooks: { ...colocatedHooks, ...Hooks },
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener(
    "phx:live_reload:attached",
    ({ detail: reloader }) => {
      // Enable server log streaming to client.
      // Disable with reloader.disableServerLogs()
      reloader.enableServerLogs();

      // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
      //
      //   * click with "c" key pressed to open at caller location
      //   * click with "d" key pressed to open at function component definition location
      let keyDown;
      window.addEventListener("keydown", (e) => (keyDown = e.key));
      window.addEventListener("keyup", (_e) => (keyDown = null));
      window.addEventListener(
        "click",
        (e) => {
          if (keyDown === "c") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtCaller(e.target);
          } else if (keyDown === "d") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtDef(e.target);
          }
        },
        true,
      );

      window.liveReloader = reloader;
    },
  );
}