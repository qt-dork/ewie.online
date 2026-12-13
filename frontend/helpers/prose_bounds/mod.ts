import type Site from "@lumeland/core/site.ts";

export default function proseBounds() {
  return (site: Site) => {
    site.process([".html"], function processProseBounds(pages) {
      for (const page of pages) {
        for (const element of page.document.querySelectorAll(".prose *")) {
          // add attribute to custom elements or anything with inline styles
          // in prose blocks
          // they can probably manage their own spacing
          if (!(element.hasAttribute("style") || element.localName.includes("-"))) {
            continue;
          }
          if (element.parentElement?.closest("[data-prose=off")) {
            continue;
          }
          element.setAttribute("data-prose", "false")
        }
      }
    })
  }
}
