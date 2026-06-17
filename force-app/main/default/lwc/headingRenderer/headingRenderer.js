import { LightningElement, api, track } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";
import {
  applyActiveInlineLinkKey,
  buildFieldSuggestions,
  buildObjectSuggestions,
  findInlineLinkMatchAtCursor,
  isMergeToken,
  renderInlineFormattingPreview,
  styleObjectToString,
} from "c/editorUtils";
import {
  UndoStack,
  applyInlineFormatShortcut,
  detectSuggestionTrigger,
  handleKeyDownSuggestions,
  insertSuggestionLogic,
  isUndoShortcut,
  parseMergeTokenDrop,
} from "c/textInputUtils";

export default class HeadingRenderer extends LightningElement {
  @api node;
  @api sectionId;
  @api mergeTokens = [];

  @track showSuggestions = false;
  @track suggestions = [];
  @track suggestionMode = "";
  @track activeTokenPrefix = "";
  @track activeSuggestionIndex = -1;
  @track _activeInputElement = null;
  @track isEditing = false;

  _undoStack = new UndoStack();
  _focusInputOnRender = false;

  connectedCallback() {
    loadStyle(this, docIntentStyles);
  }

  get isHeading() {
    return this.node?.type === "heading";
  }

  get isParagraph() {
    return this.node?.type === "paragraph";
  }

  get isText() {
    return this.node?.type === "text";
  }

  get showEditor() {
    return this.isEditing;
  }

  get showFormattedDisplay() {
    return !this.isEditing;
  }

  get computedStyle() {
    if (!this.node || !this.node.style) return "";
    return styleObjectToString(this.node.style);
  }

  get inputComputedStyle() {
    if (!this.node || !this.node.style) return "";
    return styleObjectToString(this.node.style, {
      excludeKeys: ["color", "text-decoration", "font-weight", "font-style"],
      excludeFlags: true,
    });
  }

  get headingComputedStyle() {
    if (!this.isHeading) return "";

    const levelSizes = {
      H1: "21px",
      H2: "17px",
      H3: "16px",
      H4: "16px",
      H5: "15px",
      H6: "13px",
    };

    const nodeStyle = this.node.style || {};
    const userStyle = styleObjectToString(nodeStyle);
    const level = this.node.level || "H1";
    const hasFontSize = nodeStyle["font-size"];
    const hasItalicOverride =
      nodeStyle["font-style"] !== undefined || nodeStyle.italic !== undefined;

    let computed = userStyle;
    if (!hasFontSize) {
      const fontSize = levelSizes[level] || "21px";
      computed = computed
        ? `${computed}; font-size: ${fontSize} !important`
        : `font-size: ${fontSize} !important`;
    }
    if (!hasItalicOverride && level === "H3") {
      computed = computed
        ? `${computed}; font-style: italic`
        : `font-style: italic`;
    }
    return computed;
  }

  get headingInputStyle() {
    if (!this.isHeading) return "";

    const levelSizes = {
      H1: "21px",
      H2: "17px",
      H3: "16px",
      H4: "16px",
      H5: "15px",
      H6: "13px",
    };

    const userStyle = styleObjectToString(this.node.style || {}, {
      excludeKeys: ["color", "text-decoration", "font-weight", "font-style"],
      excludeFlags: true,
    });
    const level = this.node.level || "H1";
    const fontSize = levelSizes[level] || "32px";
    const hasFontSize = this.node.style && this.node.style["font-size"];

    if (hasFontSize) {
      return userStyle;
    }

    return userStyle
      ? `${userStyle}; font-size: ${fontSize} !important`
      : `font-size: ${fontSize} !important`;
  }

  renderedCallback() {
    const displayEl = this.template.querySelector(".inline-format-display");
    if (displayEl) {
      const html = renderInlineFormattingPreview(this.node?.value);
      // eslint-disable-next-line @lwc/lwc/no-inner-html
      displayEl.innerHTML = html || "&nbsp;";
    }

    if (this._focusInputOnRender) {
      const inputEl = this.template.querySelector(".inline-input-field");
      if (inputEl) {
        inputEl.focus();
        const length = String(inputEl.value || "").length;
        inputEl.setSelectionRange(length, length);
      }
      this._focusInputOnRender = false;
    }
  }

  handleInput(event) {
    const inputEl = event.target;
    const value = inputEl.value;
    const cursorPos = inputEl.selectionStart;

    this._activeInputElement = inputEl;

    if (inputEl.tagName === "INPUT" || inputEl.tagName === "TEXTAREA") {
      this.fireValueChange(inputEl);
    }

    const trigger = detectSuggestionTrigger(value, cursorPos);

    if (!trigger.mode) {
      this.closeSuggestions();
      return;
    }

    if (trigger.mode === "object") {
      this.suggestionMode = "object";
      this.activeTokenPrefix = trigger.tokenText;
      this.buildObjectSuggestions(trigger.prefix);
    } else {
      this.suggestionMode = "field";
      this.activeTokenPrefix = trigger.tokenText;
      this.buildFieldSuggestions(trigger.objectName, trigger.fieldPrefix);
    }
  }

  buildObjectSuggestions(prefix) {
    const filtered = buildObjectSuggestions(this.mergeTokens, prefix);

    if (filtered.length > 0) {
      this.suggestions = filtered;
      this.showSuggestions = true;
      this.activeSuggestionIndex = 0;
    } else {
      this.closeSuggestions();
    }
  }

  buildFieldSuggestions(objectName, fieldPrefix) {
    const filtered = buildFieldSuggestions(
      this.mergeTokens,
      objectName,
      fieldPrefix,
    );

    if (filtered.length > 0) {
      this.suggestions = filtered;
      this.showSuggestions = true;
      this.activeSuggestionIndex = 0;
    } else {
      this.closeSuggestions();
    }
  }

  handleSuggestionClick(event) {
    event.preventDefault();
    event.stopPropagation();

    const selectedValue = event.currentTarget.dataset.value;
    const selectedType = event.currentTarget.dataset.type;

    this.insertSuggestion(selectedValue, selectedType);
  }

  insertSuggestion(selectedValue, selectedType) {
    const inputEl = this._activeInputElement;
    if (!inputEl) return;

    const { newText, newCursorPos, completed } = insertSuggestionLogic(
      inputEl.value,
      inputEl.selectionStart,
      selectedValue,
      selectedType,
    );

    inputEl.value = newText;
    inputEl.setSelectionRange(newCursorPos, newCursorPos);
    inputEl.focus();

    if (completed) {
      this.closeSuggestions();
    } else {
      this.activeTokenPrefix = selectedValue + ".";
      this.buildFieldSuggestions(selectedValue, "");
    }

    this.fireValueChange(inputEl);
  }

  fireValueChange(inputEl) {
    const updatedNode = {
      ...this.node,
      value: inputEl.value,
    };
    applyActiveInlineLinkKey(updatedNode, inputEl, this.node?.type);

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  getUndoFieldKey() {
    return `node:${this.node.id}`;
  }

  handleKeyDown(event) {
    const inlineFormat = applyInlineFormatShortcut(event, event.target);
    if (inlineFormat.handled) {
      event.preventDefault();
      event.stopPropagation();

      const inputEl = event.target;
      inputEl.value = inlineFormat.value;
      inputEl.setSelectionRange(
        inlineFormat.selectionStart,
        inlineFormat.selectionEnd,
      );
      this._activeInputElement = inputEl;
      this.fireValueChange(inputEl);
      this.closeSuggestions();
      return;
    }

    if (isUndoShortcut(event)) {
      const inputEl = event.target;
      if (
        inputEl instanceof HTMLInputElement ||
        inputEl instanceof HTMLTextAreaElement
      ) {
        const previousValue = this._undoStack.pop(this.getUndoFieldKey());
        if (previousValue !== null) {
          inputEl.value = previousValue;
          inputEl.focus();
          inputEl.setSelectionRange(previousValue.length, previousValue.length);
          this.fireValueChange(inputEl);
          event.preventDefault();
          event.stopPropagation();
          this.closeSuggestions();
          return;
        }
      }
    }

    if (!this.showSuggestions) return;

    const result = handleKeyDownSuggestions(
      event,
      this.activeSuggestionIndex,
      this.suggestions.length,
    );

    if (result.type === "arrowDown" || result.type === "arrowUp") {
      event.preventDefault();
      this.activeSuggestionIndex = result.newIndex;
    } else if (result.type === "select") {
      event.preventDefault();
      const selected = this.suggestions[this.activeSuggestionIndex];
      this.insertSuggestion(selected.value, selected.type);
    } else if (result.type === "escape") {
      this.closeSuggestions();
    }
  }

  handleBlur() {
    // Delay close to allow click on suggestion and preserve drop target while
    // merge-token drags are in progress from the sidebar.
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.closeSuggestions();
      if (document?.documentElement?.dataset?.mergeTokenDragging === "true") {
        return;
      }
      this.isEditing = false;
    }, 200);
  }

  handleFocus() {
    this.isEditing = true;
  }

  handleFormattedDisplayClick() {
    this.isEditing = true;
    this._focusInputOnRender = true;
  }

  handleTextSelectionChange(event) {
    if (!this.isHeading && !this.isParagraph && !this.isText) {
      return;
    }

    const inputEl = event.target;
    const startIndex = Number.isInteger(inputEl.selectionStart)
      ? inputEl.selectionStart
      : null;
    const endIndex = Number.isInteger(inputEl.selectionEnd)
      ? inputEl.selectionEnd
      : null;

    if (
      this.node?.activeTextSelectionStartIndex === startIndex &&
      this.node?.activeTextSelectionEndIndex === endIndex
    ) {
      return;
    }

    const updatedNode = {
      ...this.node,
      value: inputEl.value,
      activeTextSelectionStartIndex: startIndex,
      activeTextSelectionEndIndex: endIndex,
    };
    applyActiveInlineLinkKey(updatedNode, inputEl, this.node?.type);

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  handleInlineLinkCursorChange(event) {
    if (!this.isHeading && !this.isParagraph && !this.isText) {
      return;
    }

    const inputEl = event.target;
    const match = findInlineLinkMatchAtCursor(
      inputEl.value,
      Number.isInteger(inputEl.selectionStart)
        ? inputEl.selectionStart
        : String(inputEl.value || "").length,
    );
    const activeInlineLinkKey = match?.key || null;

    const currentKey = String(this.node?.activeInlineLinkKey || "").trim();
    const nextKey = String(activeInlineLinkKey || "").trim();
    const currentStart = Number.isInteger(this.node?.activeInlineLinkStartIndex)
      ? this.node.activeInlineLinkStartIndex
      : null;
    const currentEnd = Number.isInteger(this.node?.activeInlineLinkEndIndex)
      ? this.node.activeInlineLinkEndIndex
      : null;
    const nextStart = Number.isInteger(match?.startIndex)
      ? match.startIndex
      : null;
    const nextEnd = Number.isInteger(match?.endIndex) ? match.endIndex : null;

    if (
      currentKey === nextKey &&
      currentStart === nextStart &&
      currentEnd === nextEnd
    ) {
      return;
    }

    const updatedNode = {
      ...this.node,
      value: inputEl.value,
      activeInlineLinkKey: nextKey || null,
      activeInlineLinkStartIndex: nextStart,
      activeInlineLinkEndIndex: nextEnd,
    };

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  handleValueChange(event) {
    const updatedNode = {
      ...this.node,
      value: event.target.value,
    };
    applyActiveInlineLinkKey(updatedNode, event.target, this.node?.type);

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  handleMergeTokenDragOver(event) {
    event.preventDefault();
    event.stopPropagation();
    event.dataTransfer.dropEffect = "copy";
  }

  handleMergeTokenDragLeave(event) {
    event.preventDefault();
    event.stopPropagation();
  }

  handleMergeTokenDrop(event) {
    event.preventDefault();
    event.stopPropagation();

    const drop = parseMergeTokenDrop(event, isMergeToken);
    if (!drop) return;

    const { inputEl, droppedText } = drop;
    const previousValue = inputEl.value || "";
    this._activeInputElement = inputEl;

    inputEl.focus();

    const insertionStart = Number.isInteger(inputEl.selectionStart)
      ? inputEl.selectionStart
      : previousValue.length;
    const insertionEnd = Number.isInteger(inputEl.selectionEnd)
      ? inputEl.selectionEnd
      : previousValue.length;

    const nextValue =
      previousValue.slice(0, insertionStart) +
      droppedText +
      previousValue.slice(insertionEnd);

    inputEl.value = nextValue;
    const nextCursorPos = insertionStart + droppedText.length;
    inputEl.setSelectionRange(nextCursorPos, nextCursorPos);

    this._undoStack.push(this.getUndoFieldKey(), previousValue, nextValue);
    this.fireValueChange(inputEl);
  }

  closeSuggestions() {
    this.showSuggestions = false;
    this.suggestions = [];
    this.activeSuggestionIndex = -1;
  }
}