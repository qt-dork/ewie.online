export default class CommentForm extends HTMLElement {
  connectedCallback() {
    this.addEventListener("input", () => this.update());
    this.addEventListener("comment-sent", () => {
      const body = this.querySelector("textarea[name=body]");
      if (body) body.value = "";
    });
    this.update();
  }

  update() {
    const shape = this.querySelector("input[name=avatar_shape]:checked");
    this.querySelector("[data-avatar-preview]")
      ?.setAttribute("data-avatar-mask", shape?.value ?? "circle");
  }
}

customElements.define("comment-form", CommentForm);
