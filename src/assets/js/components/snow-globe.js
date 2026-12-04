const SOFT_SNOW_MAX_SIZE = 0.8;
const THEME_OBSERVER_OPTIONS = {
  attributes: true,
  attributeFilter: ["data-theme-appearance", "style"],
};

class SnowFall {
  #frame = 0;
  #observer;
  #themeObserver;

  #canvas;
  #context;
  #particles;
  #fillStyle = "white";
  #fillStyleSoft = "white";

  constructor(canvasElement) {
    this.#canvas = canvasElement;
    this.#context = this.#canvas.getContext("2d");
    this.#particles = [];

    this.prevTime = 0;
    this.running = false;
    this.targetOpacity = 0;
    this.currentOpacity = 0;

    this.#observer = new ResizeObserver(() => { this.#resize(); });
    this.#observer.observe(this.#canvas);

    this.#themeObserver = new MutationObserver(() => this.#refreshColors());
    this.#themeObserver.observe(document.documentElement, THEME_OBSERVER_OPTIONS);

    for (let i = 0; i < 2000; i++) {
      this.#particles.push({
        x: Math.random(),
        y: Math.random(),

        vx: Math.random() - 0.5,
        vy: (Math.random() * 10) / 10,

        freqx: 1 + Math.random() * 5,
        freqy: 1 + Math.random() * 5,

        size: 0.1 + Math.random() * 1.4,

        phasex: Math.random() * 2 * Math.PI,
        phasey: Math.random() * 2 * Math.PI,
      });
    }
  }

  #resize() {
    const dpr = window.devicePixelRatio || 1;
    const { width, height } = this.#canvas.getBoundingClientRect();
    this.#canvas.width = Math.round(width * dpr);
    this.#canvas.height = Math.round(height * dpr);
    if (this.running) this.render();
  }

  #refreshColors() {
    const style = getComputedStyle(this.#canvas);
    this.#fillStyle = style.color || this.#fillStyle;
    this.#fillStyleSoft = style.outlineColor || this.#fillStyle;
  }

  start() {
    this.targetOpacity = 1;
    this.currentOpacity = 1;
    if (!this.#context || this.running) return;
    this.running = true;
    this.#refreshColors();
    this.prevTime = performance.now();
    this.#observer.observe(this.#canvas);
    this.#themeObserver.observe(document.documentElement, THEME_OBSERVER_OPTIONS);
    this.animate();
  }

  stop() {
    this.targetOpacity = 0;
  }

  animate() {
    this.#frame = requestAnimationFrame(() => {
      if (!this.running) return;

      this.render();
      if (Math.abs(this.currentOpacity) > 1e-6 || this.targetOpacity !== 0) {
        this.animate();
      } else {
        this.running = false;
        this.#context.clearRect(0, 0, this.#canvas.width, this.#canvas.height);
        this.#frame = 0;
      }
    });
  }

  render() {
    this.currentOpacity += (this.targetOpacity - this.currentOpacity) * 0.05;

    const w = this.#canvas.width;
    const h = this.#canvas.height;

    const now = performance.now();
    const delta = (now - this.prevTime) / 16;
    this.prevTime = now;

    const context = this.#context;
    const devicePixelRatio = window.devicePixelRatio;

    context.globalAlpha = this.currentOpacity;
    context.clearRect(0, 0, w, h);

    const softPath = new Path2D();
    const nearPath = new Path2D();

    for (const p of this.#particles) {
      // inverse physics
      const k = (2 * p.vx) / p.size / w;
      const l = (2 * p.vy) / p.size / h;

      const drawX = p.x * w;
      const drawY = p.y * h;

      // sway math
      const swayX = (w / 200) * Math.sin(p.freqx * now * l + p.phasex
      );
      const swayY = (h / 200) * Math.sin(p.freqy * now * k + p.phasey);

      const r = p.size * devicePixelRatio;
      const path = p.size < SOFT_SNOW_MAX_SIZE ? softPath : nearPath;
      path.moveTo(drawX + swayX + r, drawY + swayY);
      path.arc(
        drawX + swayX,
        drawY + swayY,
        r,
        0,
        2 * Math.PI
      );

      // update position
      p.x += k * delta;
      p.y += l * delta;

      // wrap
      p.x %= 1;
      p.y %= 1;

      if (p.x < 0) p.x += 1;
      if (p.y < 0) p.y += 1;
    }

    context.fillStyle = this.#fillStyleSoft;
    context.fill(softPath);
    context.fillStyle = this.#fillStyle;
    context.fill(nearPath);
  }

  destroy() {
    this.running = false;
    cancelAnimationFrame(this.#frame);
    this.#frame = 0;
    this.targetOpacity = 0;
    this.currentOpacity = 0;
    this.#observer.disconnect();
    this.#themeObserver.disconnect();
    this.#context?.clearRect(0, 0, this.#canvas.width, this.#canvas.height);
  }
}

export default class LetItSnow extends HTMLElement {
  #snowFall = null;
  #rendered = false;

  connectedCallback() {
    if (matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    if (!this.#rendered) {
      const canvas = document.createElement("canvas");
      canvas.setAttribute("aria-hidden", "true");
      this.#snowFall = new SnowFall(canvas);
      this.append(canvas);
      this.#rendered = true;
    }
    this.#snowFall.start();
  }

  disconnectedCallback() {
    this.#snowFall?.destroy();
  }
}

customElements.define("snow-globe", LetItSnow);
