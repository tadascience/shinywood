// Added by shinywood to each page it films: draws the pointer and the caption,
// finds targets, and knows when Shiny is idle. What to draw comes from R with
// each image, so nothing is lost when the app loads another page.
(() => {
  if (window.top !== window) return;

  const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

  // Shiny ------------------------------------------------------------------

  let connected = false;
  let disconnected = false;
  let wasIdle = false;

  // Shiny connects after this, so none of its events are missed.
  document.addEventListener("DOMContentLoaded", () => {
    if (!window.jQuery) return;
    window.jQuery(document)
      .on("shiny:connected", () => {
        connected = true;
        disconnected = false;
        wasIdle = false;
      })
      .on("shiny:disconnected", () => { disconnected = true; })
      .on("shiny:idle", () => { wasIdle = true; });
  });

  function status() {
    if (disconnected) return "disconnected";
    if (!window.Shiny) return "absent";
    if (!connected || !wasIdle) return "starting";
    const busy = document.documentElement.classList.contains("shiny-busy");
    return busy ? "busy" : "idle";
  }

  // Idle for a while, as inputs reach the server with a delay.
  async function idle(quiet, timeout) {
    const end = performance.now() + timeout;
    let since = null;
    while (performance.now() < end) {
      const now = status();
      if (now === "disconnected") return now;
      if (now !== "idle") {
        since = null;
      } else {
        since ??= performance.now();
        if (performance.now() - since >= quiet) return now;
      }
      await sleep(20);
    }
    return status() === "idle" ? "busy" : status();
  }

  // Validation messages are part of what an app shows. Other errors are not.
  function outputError() {
    const failed = [...document.querySelectorAll(
      ".shiny-output-error:not(.shiny-output-error-validation)"
    )].find((el) => el.getClientRects().length > 0);
    return failed ? { id: failed.id, message: failed.innerText.trim() } : null;
  }

  // Targets ----------------------------------------------------------------

  // An id first, and of an input first: an output can have the same one.
  function find(target) {
    const same = [...document.querySelectorAll(`[id="${CSS.escape(target)}"]`)];
    return same.find((el) => el.classList.contains("shiny-bound-input")) ??
      same[0] ?? document.querySelector(target);
  }

  // Some inputs hide their element, and draw something else next to it.
  function drawn(el) {
    if (el.selectize) return el.selectize.$control[0];
    if (el.classList.contains("js-range-slider")) {
      return el.parentElement.querySelector(".irs-handle") ?? el;
    }
    return el;
  }

  const inside = (x, y) =>
    x >= 0 && y >= 0 && x < window.innerWidth && y < window.innerHeight;

  function topmost(x, y) {
    let el = document.elementFromPoint(x, y);
    while (el?.shadowRoot) {
      const inner = el.shadowRoot.elementFromPoint(x, y);
      if (!inner || inner === el) break;
      el = inner;
    }
    return el;
  }

  function receives(el, x, y) {
    let hit = topmost(x, y);
    if (hit?.closest("label")?.control === el) return true;
    while (hit) {
      if (hit === el) return true;
      hit = hit.parentNode ?? hit.host;
    }
    return false;
  }

  function describe(el) {
    if (!el) return "nothing";
    const classes = [...el.classList].map((name) => "." + name).join("");
    return `<${el.tagName.toLowerCase()}${el.id ? "#" + el.id : ""}${classes}>`;
  }

  function middle(el) {
    const box = el.getBoundingClientRect();
    return [box.x + box.width / 2, box.y + box.height / 2];
  }

  // Where something is, or why it cannot be used.
  function place(found, reachable) {
    if (found?.jquery) found = found[0];
    if (found === null || found === undefined) return { why: "missing" };
    if (found instanceof Element) {
      const el = drawn(found);
      if (!el.checkVisibility({ visibilityProperty: true })) {
        return { why: "hidden" };
      }
      const box = el.getBoundingClientRect();
      if (box.width === 0 || box.height === 0) return { why: "hidden" };
      const usable = (x, y) =>
        inside(x, y) && (!reachable || receives(el, x, y));
      if (!usable(...middle(el))) {
        el.scrollIntoView({
          block: "center", inline: "center", behavior: "instant"
        });
      }
      const [x, y] = middle(el);
      if (!inside(x, y)) return { why: "outside", detail: [x, y] };
      if (!usable(x, y)) {
        return { why: "covered", detail: describe(topmost(x, y)) };
      }
      return { x, y, width: box.width, height: box.height };
    }
    const [x, y] = Array.isArray(found) ? found : [found.x, found.y];
    if (!Number.isFinite(x) || !Number.isFinite(y)) {
      return { why: "position", detail: JSON.stringify(found) ?? "nothing" };
    }
    return inside(x, y) ? { x, y } : { why: "outside", detail: [x, y] };
  }

  // Waits until the target is there, and does not move any more.
  async function locate(finder, reachable, timeout) {
    const end = performance.now() + timeout;
    let last = null;
    let result;
    do {
      try {
        result = place(await finder(), reachable);
      } catch (error) {
        result = { why: "error", detail: String(error) };
        if (error.name === "SyntaxError") return result;
      }
      if (!result.why && last &&
          Math.hypot(result.x - last.x, result.y - last.y) < 0.5) {
        return result;
      }
      last = result.why ? null : result;
      await sleep(50);
    } while (performance.now() < end);
    return result.why ? result : { why: "moving" };
  }

  // Checks -----------------------------------------------------------------

  async function until(check, timeout) {
    const end = performance.now() + timeout;
    let value;
    do {
      try {
        value = await check();
        if (value === true) return { ok: true };
        value = JSON.stringify(value) ?? "undefined";
      } catch (error) {
        value = String(error);
        if (error.name === "SyntaxError") break;
      }
      await sleep(50);
    } while (performance.now() < end);
    return { ok: false, value };
  }

  async function hasText(target, text, timeout) {
    const clean = (value) => String(value).replace(/\s+/g, " ").trim();
    let seen = null;
    const result = await until(() => {
      const el = find(target);
      seen = el && clean(el.value ?? el.innerText);
      return seen !== null && seen.includes(clean(text));
    }, timeout);
    return { ok: result.ok, seen };
  }

  // Typing -----------------------------------------------------------------

  function focused() {
    let el = document.activeElement;
    while (el?.shadowRoot?.activeElement) el = el.shadowRoot.activeElement;
    return el;
  }

  function canType(replace) {
    const el = focused();
    if (!el) return false;
    const field = el.matches("textarea, input:not([type=checkbox], " +
      "[type=radio], [type=button], [type=submit], [type=range], [type=file])");
    if (el.disabled || el.readOnly) return false;
    if (!field && !el.isContentEditable) return false;
    if (replace) {
      if (field) el.select();
      else window.getSelection().selectAllChildren(el);
    }
    return true;
  }

  // Pointer and caption ----------------------------------------------------

  let host, screen, caption, pointer, ring;

  // In a shadow root, so that the styles of the app do not apply.
  function build() {
    host = document.createElement("div");
    host.style.cssText = "all: initial; position: fixed; inset: 0; " +
      "z-index: 2147483647; pointer-events: none;";
    const root = host.attachShadow({ mode: "open" });
    root.innerHTML = `
      <style>
        div, svg { position: absolute; pointer-events: none; }
        #screen { width: 100vw; height: 100vh; transform-origin: 0 0; }
        #caption {
          left: 50%; transform: translateX(-50%); box-sizing: border-box;
          width: max-content; max-width: 86%; padding: 0.45em 1em;
          border-radius: 1.2em; background: rgba(33, 37, 41, 0.92);
          color: #fff; text-align: center; text-wrap: balance;
          font: clamp(14px, 1.5vw, 30px) / 1.35 system-ui, sans-serif;
        }
        #caption.bottom { bottom: 6%; }
        #caption.top { top: 6%; }
        #ring {
          width: 44px; height: 44px; margin: -22px; border-radius: 50%;
          border: 3px solid #0d6efd; box-sizing: border-box;
        }
        #pointer { left: -3px; top: -2px; }
      </style>
      <div id="screen"><div id="caption"></div></div>
      <div id="ring"></div>
      <svg id="pointer" width="24" height="24" viewBox="0 0 24 24">
        <path d="M3 2 L3 19 L7.5 15 L10.5 21.5 L13.5 20 L10.5 14 L16.5 14 Z"
          fill="#000" stroke="#fff" stroke-width="1.5"/>
      </svg>`;
    [screen, caption, ring, pointer] = ["screen", "caption", "ring", "pointer"]
      .map((id) => root.getElementById(id));
  }

  // `click` goes from 0 to 1 in the images after a click. `view` is the part of the
  // window that is filmed: the caption has the same place and size in all of them.
  // Returns where the window is in the page.
  function draw({ x, y, text, side, click, view }) {
    if (!host) build();
    if (!host.isConnected) document.documentElement.append(host);
    screen.style.transform =
      `translate(${view.x}px, ${view.y}px) scale(${1 / view.zoom})`;
    caption.style.display = text ? "" : "none";
    caption.textContent = text ?? "";
    caption.className = side;
    pointer.style.transform = `translate(${x}px, ${y}px)`;
    ring.style.display = click === null ? "none" : "";
    ring.style.left = `${x}px`;
    ring.style.top = `${y}px`;
    ring.style.transform = `scale(${0.3 + 0.7 * click})`;
    ring.style.opacity = 1 - click;
    return [window.scrollX, window.scrollY];
  }

  // Would the pointer hide part of the caption?
  function onCaption(x, y) {
    if (!caption || caption.style.display === "none") return false;
    const box = caption.getBoundingClientRect();
    return x > box.left - 24 && x < box.right + 8 &&
      y > box.top - 28 && y < box.bottom + 8;
  }

  window.shinywood = {
    idle, outputError, find, locate, until, hasText, canType, draw, onCaption
  };
})();
