import { LightningElement, api, track } from "lwc";
import {
  applyActiveInlineLinkKey,
  buildFieldSuggestions,
  buildObjectSuggestions,
  findInlineLinkMatchAtCursor,
  isMergeToken,
  styleObjectToString,
} from "c/editorUtils";
import {
  UndoStack,
  detectSuggestionTrigger,
  handleKeyDownSuggestions,
  insertSuggestionLogic,
  isUndoShortcut,
  parseMergeTokenDrop,
} from "c/textInputUtils";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";

export default class PrimitiveRenderer extends LightningElement {
  @api node;
  @api sectionId;
  @api mergeTokens = [];

  @track showSuggestions = false;
  @track suggestions = [];
  @track suggestionMode = "";
  @track activeTokenPrefix = "";
  @track activeSuggestionIndex = -1;
  @track _activeInputElement = null;

  _undoStack = new UndoStack();
  @track _linkBaseStyle = "";

  connectedCallback() {
    getStyleByKey({ key: "link.base" })
      .then((style) => {
        this._linkBaseStyle = styleObjectToString(style || {});
      })
      .catch(() => {});
  }

  get isLink() {
    return this.node?.type === "link";
  }

  get isLineBreak() {
    return this.node?.type === "lineBreak";
  }

  get isPageBreak() {
    return this.node?.type === "pageBreak";
  }

  get computedStyle() {
    const nodeStyle = styleObjectToString(this.node?.style || {});
    if (!this.isLink) return nodeStyle;
    if (!this._linkBaseStyle) return nodeStyle;
    return nodeStyle ? `${this._linkBaseStyle}; ${nodeStyle}` : this._linkBaseStyle;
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
    // Delay close to allow click on suggestion
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.closeSuggestions();
    }, 200);
  }

  handleInlineLinkCursorChange(event) {
    if (!this.isLink) {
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

  handleLinkHrefChange(event) {
    const updatedNode = {
      ...this.node,
      href: event.target.value,
    };

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  closeSuggestions() {
    this.showSuggestions = false;
    this.suggestions = [];
    this.activeSuggestionIndex = -1;
  }
}