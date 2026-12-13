const ENDPOINT = "https://neatstats.net/updoot";
const EMOJI = "❤️";
const GROUP = "like";

export default class LikeButton extends HTMLElement {
  #button;
  #page = "";
  #busy = false;
  #liked = false;
  #registered;

  connectedCallback() {
    this.#button = this.querySelector("button");

    const url = new URL(this.dataset.page ?? "", location.href);
    this.#page = page.origin + page.pathname;

    this.#button.addEventListener("click", () => this.#vote())
    this.#render();
    this.#load();
  }

  async #load() {
    try {
      const response = await fetch(
        `${ENDPOINT}?url=${encodeURIComponent(this.#page)}`,
        { mode: "cors", credentials: "omit", cache: "no-store" },
      );
      const state = await response.json();

      if (state.hidden) {
        this.hidden = true;
        return;
      }

      this.#registered = state.registered !== false;
      this.#liked = state.voted?.[GROUP] === EMOJI;
      this.#render();
    } catch {
      return;
    }
  }

  async #vote() {
    if (this.#liked || this.#busy || !this.#registered) {
      return;
    }

    this.#busy = true;

    try {
      const response = await fetch(ENDPOINT, {
        method: "POST",
        mode: "cors",
        credentials: "omit",
        cache: "no-store",
        headers: { "Content-Type": "text/plain;charset=UTF-8" },
        body: JSON.stringify({
          v: 2,
          url: this.#page,
          key: EMOJI,
          delta: 1,
          group: GROUP,
          slowmode: true
        })
      });
      const result = await response.json();

      if (result.ok === false) {
        return;
      }

      this.#liked = true;
      this.#render();
    } catch {
      return;
    } finally {
      this.#busy = false;
    }
  }

  #render() {
    this.#button.setAttribute("aria-pressed", `${this.#liked}`);
    this.#button.setAttribute("aria-disabled", `${!this.#registered}`);
  }
}

window.customElements.define("like-button", LikeButton);
