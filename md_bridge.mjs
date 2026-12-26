import { marked } from "marked";
import katex from "katex";
import "katex/dist/katex.min.css";
import DOMPurify from "dompurify";

const renderer = new marked.Renderer();
renderer.link = function ({ href, title, tokens }) {
  const text = this.parser.parseInline(tokens);
  const safeHref = (href || "#").trim();
  const titleAttr = title ? ` title="${escapeHtml(title)}"` : "";
  const cardMatch =
    /^card:([A-Za-z0-9_.:-]+)$/i.exec(safeHref) ||
    /^#card=([A-Za-z0-9_.:-]+)$/i.exec(safeHref);
  if (cardMatch) {
    const cid = cardMatch[1];
    return `<a href="#card=${escapeHtml(cid)}" data-nav-card="${escapeHtml(cid)}" class="internal-card-link"${titleAttr}>${text}</a>`;
  }
  const isExternal = /^https?:\/\//i.test(safeHref);
  const targetAttr = isExternal ? ' target="_blank" rel="noopener noreferrer"' : "";
  return `<a href="${escapeHtml(safeHref)}"${titleAttr}${targetAttr}>${text}</a>`;
};

marked.setOptions({
  gfm: true,
  breaks: false,
  renderer,
});

const mdCache = new Map();
const MAX_CACHE = 800;

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

export function renderMarkdownHtml(rawInput) {
  const raw = typeof rawInput === "string" ? rawInput.trim() : "";
  if (!raw) return "";

  const cached = mdCache.get(raw);
  if (cached !== undefined) return cached;

  const codeTokens = [];
  const mathTokens = [];

  // 1. Protect fenced code blocks and inline code spans before math scanning
  let working = raw.replace(/```[\s\S]*?```|`[^`\n]+`/g, (match) => {
    const idx = codeTokens.length;
    codeTokens.push(match);
    return `@@CSCODE${idx}END@@`;
  });

  const pushMath = (expr, displayMode) => {
    const idx = mathTokens.length;
    let html = "";
    try {
      html = katex.renderToString(expr.trim(), {
        displayMode,
        throwOnError: false,
        strict: "ignore",
      });
    } catch (_e) {
      html = `<code>${escapeHtml(expr)}</code>`;
    }
    mathTokens.push(
      displayMode ? `<div class="md-math-block">${html}</div>` : html
    );
    return `@@CSMATH${idx}END@@`;
  };

  // 2. Display math: $$...$$ and \[...\]
  working = working.replace(/\$\$([\s\S]+?)\$\$/g, (_m, expr) => pushMath(expr, true));
  working = working.replace(/\\\[([\s\S]+?)\\\]/g, (_m, expr) => pushMath(expr, true));

  // 3. Inline math: \(...\) and $...$ (no leading/trailing whitespace inside $)
  working = working.replace(/\\\(([\s\S]+?)\\\)/g, (_m, expr) => pushMath(expr, false));
  working = working.replace(/\$([^\$\n]+?)\$/g, (full, expr) => {
    if (/^\s|\s$/.test(expr)) return full;
    return pushMath(expr, false);
  });

  // 4. Restore code blocks for marked parsing
  working = working.replace(/@@CSCODE(\d+)END@@/g, (_m, i) => codeTokens[Number(i)] || "");

  // 5. Parse Markdown & sanitize untrusted HTML while math is still placeholder tokens
  let parsed = marked.parse(working);
  let cleanHtml = DOMPurify.sanitize(parsed, {
    ADD_ATTR: ["target", "rel", "data-nav-card"],
  });

  // 6. Restore trusted KaTeX output (preserves SVG braces/radicals & inline alignment styles)
  cleanHtml = cleanHtml.replace(
    /@@CSMATH(\d+)END@@/g,
    (_m, i) => mathTokens[Number(i)] || ""
  );

  if (mdCache.size >= MAX_CACHE) {
    const firstKey = mdCache.keys().next().value;
    if (firstKey !== undefined) mdCache.delete(firstKey);
  }
  mdCache.set(raw, cleanHtml);
  return cleanHtml;
}

export function copyTextToClipboard(text, onDone) {
  const finish = (ok) => {
    if (typeof onDone === "function") onDone(Boolean(ok));
  };
  if (navigator.clipboard && typeof navigator.clipboard.writeText === "function") {
    navigator.clipboard
      .writeText(text)
      .then(() => finish(true))
      .catch(() => fallbackCopy(text, finish));
  } else {
    fallbackCopy(text, finish);
  }
}

function fallbackCopy(text, finish) {
  try {
    const ta = document.createElement("textarea");
    ta.value = text;
    ta.style.position = "fixed";
    ta.style.left = "-9999px";
    document.body.appendChild(ta);
    ta.focus();
    ta.select();
    const ok = document.execCommand("copy");
    document.body.removeChild(ta);
    finish(ok);
  } catch (_e) {
    finish(false);
  }
}

function extractContextFromElement(el) {
  if (!el || typeof el.closest !== "function") return null;
  if (el.closest(".ai-context-ignore")) return null;
  const cardEl = el.closest("[data-cid]");
  if (!cardEl) return null;
  const zoneEl = el.closest("[data-zone]");
  const cardId = cardEl.dataset.cid || "";
  if (!cardId) return null;

  const zone = (zoneEl && zoneEl.dataset.zone) || "card";
  const rawIdx = zoneEl && zoneEl.dataset.sidx !== undefined ? Number(zoneEl.dataset.sidx) : -1;
  const slideIdx = Number.isFinite(rawIdx) ? rawIdx : -1;
  const slideTitle = (zoneEl && zoneEl.dataset.stitle) || "";
  const rawSec = zoneEl && zoneEl.dataset.ssec !== undefined ? Number(zoneEl.dataset.ssec) : -1;
  const startSec = Number.isFinite(rawSec) ? rawSec : -1;

  return {
    cardId,
    zone,
    slideIdx,
    slideTitle,
    startSec,
  };
}

export function installUiContextCapture(onCapture, onClearSelectionFloat) {
  let selTimer = null;

  const checkSelection = () => {
    const sel = window.getSelection();
    if (!sel || sel.isCollapsed || sel.rangeCount === 0) {
      if (typeof onClearSelectionFloat === "function") {
        onClearSelectionFloat();
      }
      return;
    }
    const text = sel.toString().trim();
    if (text.length < 2) return;

    const anchorNode = sel.anchorNode;
    const anchorEl =
      anchorNode && anchorNode.nodeType === 1
        ? anchorNode
        : anchorNode
          ? anchorNode.parentElement
          : null;
    if (!anchorEl || anchorEl.closest(".ai-context-ignore")) return;

    const ctx = extractContextFromElement(anchorEl);
    if (!ctx) return;

    const range = sel.getRangeAt(0);
    const rect = range.getBoundingClientRect();
    const x = Math.max(16, Math.min(window.innerWidth - 340, rect.left));
    const y = Math.max(12, rect.top - 46);

    onCapture({
      mode: "selection",
      cardId: ctx.cardId,
      zone: ctx.zone,
      slideIdx: ctx.slideIdx,
      slideTitle: ctx.slideTitle,
      startSec: ctx.startSec,
      selectedText: text.slice(0, 1600),
      posX: Math.round(x),
      posY: Math.round(y),
    });
  };

  document.addEventListener("mouseup", (ev) => {
    if (ev.target && ev.target.closest && ev.target.closest(".ai-context-ignore")) {
      return;
    }
    if (selTimer) clearTimeout(selTimer);
    selTimer = setTimeout(checkSelection, 40);
  });

  document.addEventListener("keyup", (ev) => {
    if (ev.key === "Shift" || ev.key.startsWith("Arrow")) {
      if (selTimer) clearTimeout(selTimer);
      selTimer = setTimeout(checkSelection, 60);
    }
  });

  // Option / Alt + Click anywhere inside a card captures that exact paragraph/block immediately!
  document.addEventListener(
    "click",
    (ev) => {
      if (!ev.altKey) return;
      const target = ev.target;
      if (!target || typeof target.closest !== "function") return;
      if (target.closest(".ai-context-ignore")) return;

      const ctx = extractContextFromElement(target);
      if (!ctx) return;

      ev.preventDefault();
      ev.stopPropagation();

      const semanticBlock =
        target.closest("p, li, tr, pre, blockquote, h1, h2, h3, h4, [data-zone]") ||
        target;
      const snippet = (semanticBlock.innerText || semanticBlock.textContent || "")
        .trim()
        .replace(/\n{3,}/g, "\n\n")
        .slice(0, 1200);

      semanticBlock.classList.add("ai-flash-target");
      setTimeout(() => semanticBlock.classList.remove("ai-flash-target"), 900);

      onCapture({
        mode: "alt-click",
        cardId: ctx.cardId,
        zone: ctx.zone,
        slideIdx: ctx.slideIdx,
        slideTitle: ctx.slideTitle,
        startSec: ctx.startSec,
        selectedText: snippet,
        posX: Math.round(Math.max(16, Math.min(window.innerWidth - 340, ev.clientX - 80))),
        posY: Math.round(Math.max(12, ev.clientY - 48)),
      });
    },
    true
  );

  // Also allow embedded Canvas iframes to report a selected node/state via postMessage
  window.addEventListener("message", (ev) => {
    const data = ev && ev.data;
    if (!data || data.type !== "crawler-shell:context" || !data.cardId) return;
    onCapture({
      mode: "iframe",
      cardId: String(data.cardId),
      zone: String(data.zone || "frame"),
      slideIdx: -1,
      slideTitle: String(data.label || "Canvas 交互状态"),
      startSec: -1,
      selectedText: String(data.selectedText || data.state || "").slice(0, 1600),
      posX: 40,
      posY: 72,
    });
  });
}

export function scrollPaneIntoViewSmooth(domId) {
  const run = () => {
    const el = document.getElementById(domId);
    if (el && typeof el.scrollIntoView === "function") {
      el.scrollIntoView({ behavior: "smooth", inline: "end", block: "nearest" });
    }
  };
  requestAnimationFrame(() => requestAnimationFrame(run));
}

export function seekVideoDeferred(domId, seconds, play, scrollIntoView) {
  const attempt = (triesLeft) => {
    const vid = document.getElementById(domId);
    if (!vid) {
      if (triesLeft > 0) setTimeout(() => attempt(triesLeft - 1), 45);
      return;
    }
    if (scrollIntoView && typeof vid.scrollIntoView === "function") {
      vid.scrollIntoView({ behavior: "smooth", block: "nearest" });
    }
    const applySeek = () => {
      try {
        vid.currentTime = seconds;
        if (play && typeof vid.play === "function") {
          const p = vid.play();
          if (p && typeof p.catch === "function") p.catch(() => {});
        }
      } catch (_e) {}
    };
    if (vid.readyState >= 1) {
      applySeek();
    } else {
      vid.addEventListener("loadedmetadata", applySeek, { once: true });
      applySeek();
    }
  };
  requestAnimationFrame(() => attempt(4));
}

export function readUrlRouteHash() {
  try {
    const raw = (window.location.hash || "").replace(/^#/, "").trim();
    if (!raw) return { hasRoute: false, col: "", trailCsv: "" };
    const params = new URLSearchParams(raw);
    const col = (params.get("col") || "").trim();
    const trail = (params.get("trail") || "").trim();
    const singleCard = (params.get("card") || "").trim();
    const trailCsv = trail || singleCard;
    if (!col && !trailCsv) return { hasRoute: false, col: "", trailCsv: "" };
    return { hasRoute: true, col, trailCsv };
  } catch (_e) {
    return { hasRoute: false, col: "", trailCsv: "" };
  }
}

export function writeUrlRouteHash(col, trailCsv) {
  try {
    const cleanCol = typeof col === "string" ? col.trim() : "";
    const cleanTrail = typeof trailCsv === "string" ? trailCsv.trim() : "";
    const params = new URLSearchParams();
    if (cleanCol && cleanCol !== "all") {
      params.set("col", cleanCol);
    }
    if (cleanTrail) {
      params.set("trail", cleanTrail);
    }
    const qs = params.toString();
    const nextHash = qs ? `#${qs}` : "";
    const curHash = window.location.hash || "";
    if (nextHash !== curHash) {
      const base = window.location.pathname + window.location.search;
      window.history.replaceState(null, "", base + nextHash);
    }
  } catch (_e) {}
}

export function installNavigationAndShortcuts(
  onNavigateCard,
  onEscape,
  onHashRouteChange,
  searchInputId
) {
  document.addEventListener("click", (ev) => {
    if (ev.defaultPrevented || ev.altKey || ev.metaKey || ev.ctrlKey || ev.shiftKey) {
      return;
    }
    const target = ev.target;
    if (!target || typeof target.closest !== "function") return;
    const link = target.closest("a[data-nav-card]");
    if (!link) return;
    const cardId = (link.dataset.navCard || "").trim();
    if (!cardId) return;
    ev.preventDefault();
    ev.stopPropagation();

    const paneEl = link.closest("[data-pane-depth]");
    const rawDepth =
      paneEl && paneEl.dataset.paneDepth !== undefined
        ? Number(paneEl.dataset.paneDepth)
        : -1;
    const paneDepth = Number.isFinite(rawDepth) ? rawDepth : -1;
    const newsOriginEl = link.closest("[data-news-origin]");
    const originCardId =
      (newsOriginEl && newsOriginEl.dataset.newsOrigin) ? newsOriginEl.dataset.newsOrigin.trim() : "";

    if (typeof onNavigateCard === "function") {
      onNavigateCard(cardId, paneDepth, originCardId);
    }
  });

  document.addEventListener("keydown", (ev) => {
    if (ev.defaultPrevented || ev.isComposing) return;
    const el = ev.target;
    const tag = el && el.tagName ? el.tagName.toUpperCase() : "";
    const editable =
      tag === "INPUT" ||
      tag === "TEXTAREA" ||
      tag === "SELECT" ||
      Boolean(el && el.isContentEditable);

    if (ev.key === "/" && !editable && !ev.metaKey && !ev.ctrlKey && !ev.altKey) {
      const input = document.getElementById(searchInputId || "cs-global-search");
      if (input && typeof input.focus === "function") {
        ev.preventDefault();
        input.focus();
        if (typeof input.select === "function") input.select();
      }
      return;
    }

    if (ev.key === "Escape") {
      if (editable) {
        if (el && typeof el.blur === "function") el.blur();
        return;
      }
      if (typeof onEscape === "function") {
        onEscape();
      }
    }
  });

  window.addEventListener("hashchange", () => {
    if (typeof onHashRouteChange !== "function") return;
    const r = readUrlRouteHash();
    onHashRouteChange(r.hasRoute ? r.col : "all", r.trailCsv || "");
  });
}
