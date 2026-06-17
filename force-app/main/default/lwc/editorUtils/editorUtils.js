const INLINE_LINK_PLACEHOLDER_REGEX = /\[(.*?)\]/g;
const INLINE_FORMAT_MARKERS = [
  { open: "**", close: "**", tag: "strong" },
  { open: "__", close: "__", tag: "strong" },
  { open: "~~", close: "~~", tag: "s" },
  { open: "++", close: "++", tag: "u" },
  { open: "*", close: "*", tag: "em" },
  { open: "_", close: "_", tag: "em" },
  { open: "<u>", close: "</u>", tag: "u", html: true },
  { open: "<ins>", close: "</ins>", tag: "u", html: true },
  { open: "<s>", close: "</s>", tag: "s", html: true },
  { open: "<del>", close: "</del>", tag: "s", html: true },
];

function buildObjectSuggestions(mergeTokens, prefix) {
  if (!Array.isArray(mergeTokens) || mergeTokens.length === 0) {
    return [];
  }

  const lowerPrefix = String(prefix || "").toLowerCase();
  return mergeTokens
    .map((t) => ({
      label: t.objectName,
      value: t.objectName,
      type: "object",
      isField: false,
    }))
    .filter((s) => s.label.toLowerCase().includes(lowerPrefix));
}

function buildFieldSuggestions(mergeTokens, objectName, fieldPrefix) {
  if (!Array.isArray(mergeTokens) || mergeTokens.length === 0) {
    return [];
  }

  const tokenObj = mergeTokens.find(
    (t) => t.objectName.toLowerCase() === String(objectName || "").toLowerCase(),
  );

  if (!tokenObj || !Array.isArray(tokenObj.fields)) {
    return [];
  }

  const lowerPrefix = String(fieldPrefix || "").toLowerCase();
  return tokenObj.fields
    .map((f) => ({
      label: f,
      value: `${objectName}.${f}`,
      type: "field",
      isField: true,
    }))
    .filter((s) => s.label.toLowerCase().includes(lowerPrefix));
}

function isMergeToken(value) {
  return /^\{\{[^{}]+\}\}$/.test(String(value || "").trim());
}

function findInlineLinkMatchAtCursor(value, cursorPosition) {
  const source = String(value || "");
  const cursor = Number.isInteger(cursorPosition) ? cursorPosition : source.length;

  INLINE_LINK_PLACEHOLDER_REGEX.lastIndex = 0;
  let match;
  while ((match = INLINE_LINK_PLACEHOLDER_REGEX.exec(source)) !== null) {
    const start = match.index;
    const end = start + String(match[0] || "").length;
    if (cursor >= start && cursor <= end) {
      const key = String(match[1] || "").trim();
      if (!key) {
        return null;
      }

      return {
        key,
        startIndex: start,
        endIndex: end,
      };
    }
  }

  return null;
}

function findInlineLinkKeyAtCursor(value, cursorPosition) {
  return findInlineLinkMatchAtCursor(value, cursorPosition)?.key || null;
}

function applyActiveInlineLinkKey(updatedNode, inputEl, nodeType) {
  if (!["heading", "paragraph", "text"].includes(nodeType)) {
    return;
  }

  const match = findInlineLinkMatchAtCursor(
    inputEl.value,
    Number.isInteger(inputEl.selectionStart)
      ? inputEl.selectionStart
      : String(inputEl.value || "").length,
  );

  updatedNode.activeInlineLinkKey = match?.key || null;
  updatedNode.activeInlineLinkStartIndex = Number.isInteger(match?.startIndex)
    ? match.startIndex
    : null;
  updatedNode.activeInlineLinkEndIndex = Number.isInteger(match?.endIndex)
    ? match.endIndex
    : null;
}

function styleObjectToString(styleObj, options = {}) {
  if (!styleObj || typeof styleObj !== "object") return "";
  const excludeKeys = Array.isArray(options.excludeKeys)
    ? new Set(options.excludeKeys)
    : new Set();
  const excludeFlags = options.excludeFlags === true;

  return Object.entries(styleObj)
    .map(([key, value]) => {
      if (excludeKeys.has(key)) return "";
      if (excludeFlags && (key === "bold" || key === "italic" || key === "underline")) {
        return "";
      }
      if (key === "bold" && value) return "font-weight: bold !important";
      if (key === "italic" && value) return "font-style: italic !important";
      if (key === "underline" && value)
        return "text-decoration: underline !important";

      if (value && typeof value === "string") {
        return `${key}: ${value} !important`;
      }
      return "";
    })
    .filter(Boolean)
    .join("; ");
}

// Serializes a style object to a flat CSS string for the PDF backend.
// Mirrors serializeStyleMap() in ZeroExportTemplateService: converts boolean flags
// (bold, italic, underline, strike) to their CSS equivalents, skips width-preset.
// Does NOT handle spacing — callers must skip nodes whose style has a spacing key.
// No !important — this is for backend consumption, not browser preview overrides.
function serializeToPdfCss(styleObj) {
  if (!styleObj || typeof styleObj !== "object") return "";
  const parts = [];
  for (const [key, value] of Object.entries(styleObj)) {
    if (key === "width-preset" || key === "spacing") continue;
    if (key === "bold") {
      if (value === true) parts.push("font-weight:bold");
    } else if (key === "italic") {
      if (value === true) parts.push("font-style:italic");
    } else if (key === "underline") {
      if (value === true) parts.push("text-decoration:underline");
    } else if (key === "strike") {
      if (value === true) parts.push("text-decoration:line-through");
    } else if (value !== null && value !== undefined && value !== "") {
      parts.push(`${key}:${value}`);
    }
  }
  return parts.join(";");
}

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

function startsWithAt(source, token, index) {
  return source.slice(index, index + token.length) === token;
}

function findNextInlineFormat(source, cursor = 0) {
  const lowerSource = source.toLowerCase();

  for (let index = cursor; index < source.length; index += 1) {
    for (const marker of INLINE_FORMAT_MARKERS) {
      const scanSource = marker.html ? lowerSource : source;
      if (!startsWithAt(scanSource, marker.open, index)) {
        continue;
      }

      const contentStart = index + marker.open.length;
      const contentEnd = scanSource.indexOf(marker.close, contentStart);
      if (contentEnd <= contentStart) {
        continue;
      }

      if (
        marker.open.length === 1 &&
        startsWithAt(source, marker.open, contentStart)
      ) {
        continue;
      }

      return {
        startIndex: index,
        endIndex: contentEnd + marker.close.length,
        tag: marker.tag,
        content: source.slice(contentStart, contentEnd),
      };
    }
  }

  return null;
}

function renderInlineFormattingPreview(value) {
  const source = String(value || "");
  const chunks = [];
  let cursor = 0;

  while (cursor < source.length) {
    const match = findNextInlineFormat(source, cursor);

    if (!match) {
      chunks.push(escapeHtml(source.slice(cursor)));
      break;
    }

    if (match.startIndex > cursor) {
      chunks.push(escapeHtml(source.slice(cursor, match.startIndex)));
    }

    chunks.push(
      `<${match.tag}>${renderInlineFormattingPreview(match.content)}</${match.tag}>`,
    );
    cursor = match.endIndex;
  }

  return chunks.join("").replace(/\n/g, "<br>");
}

function hasInlineFormatting(value) {
  return findNextInlineFormat(String(value || ""), 0) !== null;
}

/**
 * Returns a debounced version of `fn` that delays invocation until `wait` ms
 * have elapsed since the last call.
 *
 * LWC-safe: uses setTimeout / clearTimeout only (no lodash dependency).
 *
 * @param {Function} fn    The function to debounce.
 * @param {number}   wait  Milliseconds to wait (default 300).
 * @returns {Function}     Debounced function. Call `.cancel()` to clear pending timer.
 */
function debounce(fn, wait = 300) {
  let timer;

  function debounced(...args) {
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    clearTimeout(timer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    timer = setTimeout(() => {
      fn(...args);
    }, wait);
  }

  debounced.cancel = () => {
    clearTimeout(timer);
  };

  return debounced;
}

export {
  applyActiveInlineLinkKey,
  buildFieldSuggestions,
  buildObjectSuggestions,
  debounce,
  findInlineLinkKeyAtCursor,
  findInlineLinkMatchAtCursor,
  hasInlineFormatting,
  isMergeToken,
  renderInlineFormattingPreview,
  serializeToPdfCss,
  styleObjectToString,
};