/**
 * textInputUtils
 *
 * Pure algorithms and reusable classes shared across all text-input renderers.
 * All functions are stateless. UndoStack maintains internal stack state only,
 * per the allowed exceptions in the project immutability policy.
 */


/**
 * Keyed undo stack for merge-token drop operations.
 * _entries is internal stack state — no public mutation surface exposed.
 */
class UndoStack {
  constructor(maxSize = 50) {
    this._entries = [];
    this._maxSize = maxSize;
  }

  /**
   * Push a before/after pair onto the stack.
   * Silently ignores no-op changes.
   */
  push(fieldKey, previousValue, nextValue) {
    if (previousValue === nextValue) {
      return;
    }
    this._entries.push({ fieldKey, previousValue, nextValue });
    if (this._entries.length > this._maxSize) {
      this._entries.shift();
    }
  }

  /**
   * Pop the most-recent entry matching fieldKey.
   * Returns previousValue string, or null if nothing to undo.
   */
  pop(fieldKey) {
    for (let i = this._entries.length - 1; i >= 0; i--) {
      if (this._entries[i].fieldKey === fieldKey) {
        const entry = this._entries[i];
        this._entries.splice(i, 1);
        return entry.previousValue;
      }
    }
    return null;
  }
}


/**
 * Analyse cursor position to determine if an autocomplete trigger is active.
 *
 * Returns:
 *   { mode: null }                                         — no active trigger
 *   { mode: 'object', tokenText, prefix }                 — inside {{prefix
 *   { mode: 'field',  tokenText, objectName, fieldPrefix } — inside {{obj.field
 */
function detectSuggestionTrigger(value, cursorPos) {
  const textBeforeCursor = value.substring(0, cursorPos);
  const lastDoubleBrace = textBeforeCursor.lastIndexOf("{{");

  if (lastDoubleBrace === -1) {
    return { mode: null };
  }

  const tokenText = textBeforeCursor.substring(lastDoubleBrace + 2);

  if (tokenText.indexOf("}}") !== -1) {
    return { mode: null };
  }

  const dotIndex = tokenText.indexOf(".");

  if (dotIndex === -1) {
    return { mode: "object", tokenText, prefix: tokenText };
  }

  return {
    mode: "field",
    tokenText,
    objectName: tokenText.substring(0, dotIndex),
    fieldPrefix: tokenText.substring(dotIndex + 1),
  };
}


/**
 * Compute the new text and cursor position after inserting an autocomplete
 * suggestion into an input field.
 *
 * Returns { newText, newCursorPos, completed }
 *   completed=true  → token is closed ("}}" appended), caller should closeSuggestions
 *   completed=false → object selected, caller should show field suggestions
 */
function insertSuggestionLogic(value, cursorPos, selectedValue, selectedType) {
  const textBeforeCursor = value.substring(0, cursorPos);
  const textAfterCursor = value.substring(cursorPos);
  const lastDoubleBrace = textBeforeCursor.lastIndexOf("{{");

  if (selectedType === "object") {
    const newText =
      value.substring(0, lastDoubleBrace + 2) +
      selectedValue +
      "." +
      textAfterCursor;
    const newCursorPos = lastDoubleBrace + 2 + selectedValue.length + 1;
    return { newText, newCursorPos, completed: false };
  }

  const newText =
    value.substring(0, lastDoubleBrace + 2) +
    selectedValue +
    "}}" +
    textAfterCursor;
  const newCursorPos = lastDoubleBrace + 2 + selectedValue.length + 2;
  return { newText, newCursorPos, completed: true };
}


/**
 * Validate a merge-token drag-drop event and return the raw input element
 * and dropped text.
 *
 * Returns null if the event is invalid (wrong target type, not a merge token).
 * Otherwise returns { inputEl, droppedText }.
 *
 * IMPORTANT: selection position is intentionally NOT read here.
 * Callers must call inputEl.focus() first, then read selectionStart/End.
 * This preserves the original behaviour where focus() preceded selection reads,
 * preventing browsers from resetting the drop cursor position.
 */
function parseMergeTokenDrop(event, isMergeTokenValidator) {
  const inputEl = event.target;

  if (
    !(inputEl instanceof HTMLInputElement) &&
    !(inputEl instanceof HTMLTextAreaElement)
  ) {
    return null;
  }

  const droppedText = String(
    event.dataTransfer?.getData("text/plain") || "",
  ).trim();

  if (!isMergeTokenValidator(droppedText)) {
    return null;
  }

  return { inputEl, droppedText };
}


/**
 * Returns true when the keyboard event is the standard undo shortcut
 * (Ctrl+Z or Cmd+Z, without Shift or Alt).
 */
function isUndoShortcut(event) {
  return (
    (event.ctrlKey || event.metaKey) &&
    !event.shiftKey &&
    !event.altKey &&
    event.key.toLowerCase() === "z"
  );
}

/**
 * Compute the next suggestion-navigation action from a keyboard event.
 *
 * Returns { type, newIndex }
 *   type: 'arrowDown' | 'arrowUp' | 'select' | 'escape' | 'none'
 *   newIndex: updated activeSuggestionIndex (for arrow types only)
 */
function handleKeyDownSuggestions(event, activeSuggestionIndex, suggestionsLen) {
  if (event.key === "ArrowDown") {
    return {
      type: "arrowDown",
      newIndex: Math.min(activeSuggestionIndex + 1, suggestionsLen - 1),
    };
  }
  if (event.key === "ArrowUp") {
    return {
      type: "arrowUp",
      newIndex: Math.max(activeSuggestionIndex - 1, 0),
    };
  }
  if (event.key === "Enter" || event.key === "Tab") {
    if (activeSuggestionIndex >= 0 && suggestionsLen > 0) {
      return { type: "select", newIndex: activeSuggestionIndex };
    }
  }
  if (event.key === "Escape") {
    return { type: "escape", newIndex: -1 };
  }
  return { type: "none", newIndex: activeSuggestionIndex };
}


function isInlineFormatShortcut(event) {
  if (!(event.ctrlKey || event.metaKey) || event.altKey) {
    return null;
  }

  const key = event.key.toLowerCase();
  if (!event.shiftKey && key === "b") {
    return "**";
  }
  if (!event.shiftKey && key === "i") {
    return "*";
  }
  if (!event.shiftKey && key === "u") {
    return "++";
  }
  if (event.shiftKey && key === "x") {
    return "~~";
  }

  return null;
}

function toggleInlineFormat(value, selectionStart, selectionEnd, marker) {
  const start = Math.max(0, Number(selectionStart) || 0);
  const end = Math.max(start, Number(selectionEnd) || 0);
  const markerLen = marker.length;

  if (end > start) {
    const before = value.slice(0, start);
    const selected = value.slice(start, end);
    const after = value.slice(end);

    const hasLeading =
      start >= markerLen && value.slice(start - markerLen, start) === marker;
    const hasTrailing =
      end + markerLen <= value.length &&
      value.slice(end, end + markerLen) === marker;

    if (hasLeading && hasTrailing) {
      const nextValue =
        value.slice(0, start - markerLen) +
        selected +
        value.slice(end + markerLen);
      const nextStart = start - markerLen;
      const nextEnd = end - markerLen;
      return {
        value: nextValue,
        selectionStart: nextStart,
        selectionEnd: nextEnd,
      };
    }

    const nextValue = before + marker + selected + marker + after;
    const nextStart = start + markerLen;
    const nextEnd = end + markerLen;
    return {
      value: nextValue,
      selectionStart: nextStart,
      selectionEnd: nextEnd,
    };
  }

  const before = value.slice(0, start);
  const after = value.slice(start);
  const nextValue = before + marker + marker + after;
  const cursor = start + markerLen;
  return { value: nextValue, selectionStart: cursor, selectionEnd: cursor };
}

function applyInlineFormatShortcut(event, inputEl) {
  const marker = isInlineFormatShortcut(event);
  if (!marker) {
    return { handled: false };
  }

  if (
    !(inputEl instanceof HTMLInputElement) &&
    !(inputEl instanceof HTMLTextAreaElement)
  ) {
    return { handled: false };
  }

  const value = String(inputEl.value || "");
  const selectionStart = Number.isInteger(inputEl.selectionStart)
    ? inputEl.selectionStart
    : value.length;
  const selectionEnd = Number.isInteger(inputEl.selectionEnd)
    ? inputEl.selectionEnd
    : value.length;

  const result = toggleInlineFormat(value, selectionStart, selectionEnd, marker);
  return { handled: true, ...result };
}

export {
  UndoStack,
  detectSuggestionTrigger,
  handleKeyDownSuggestions,
  insertSuggestionLogic,
  isUndoShortcut,
  parseMergeTokenDrop,
  applyInlineFormatShortcut,
};