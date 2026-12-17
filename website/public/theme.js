// Set the theme before the first paint, even on a return visit.
(() => {
  const system = window.matchMedia("(prefers-color-scheme: dark)");
  const root = document.documentElement;
  const applySystem = () => {
    if (!root.hasAttribute("data-manual")) {
      root.dataset.theme = system.matches ? "dark" : "light";
    }
  };

  try {
    const saved = localStorage.getItem("theme");
    if (saved === "light" || saved === "dark") {
      root.dataset.theme = saved;
      root.dataset.manual = "";
    }
  } catch {
    // Storage may be disabled. The toggle still works for this visit.
  }
  // Keyboard navigation should never have to wait for motion to finish.
  document.addEventListener("keydown", () => {
    if (!root.hasAttribute("data-keyboard")) root.dataset.keyboard = "";
  }, true);
  const pointer = () => root.removeAttribute("data-keyboard");
  document.addEventListener("pointerdown", pointer, true);
  document.addEventListener("pointermove", (event) => {
    if (root.hasAttribute("data-keyboard") && (event.movementX || event.movementY)) pointer();
  }, { passive: true });
  document.addEventListener("wheel", pointer, { passive: true });
  applySystem();
  system.addEventListener("change", applySystem);
})();
