import { LightningElement, api, track } from "lwc";
import {
  buildFieldSuggestions,
  buildObjectSuggestions,
  isMergeToken,
  styleObjectToString,
} from "c/editorUtils";
import {
  detectSuggestionTrigger,
  handleKeyDownSuggestions,
  insertSuggestionLogic,
  parseMergeTokenDrop,
} from "c/textInputUtils";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";

export default class ListRenderer extends LightningElement {
  @api node;
  @api sectionId;
  @api mergeTokens = [];

  @track _pendingFocusIndex = null;
  @track _pendingCursorPosition = null;

  @track _listUlBaseStyle = "";
  @track _listOlBaseStyle = "";
  @track _listItemBaseStyle = "";

  @track showSuggestions = false;
  @track suggestions = [];
  @track suggestionMode = "";
  @track activeTokenPrefix = "";
  @track activeSuggestionIndex = -1;

  _activeInputElement = null;
  _activeItemIndex = null;

  connectedCallback() {
    Promise.all([
      getStyleByKey({ key: "list.ul" }),
      getStyleByKey({ key: "list.ol" }),
      getStyleByKey({ key: "list.li" }),
    ])
      .then(([ulStyle, olStyle, liStyle]) => {
        this._listUlBaseStyle = styleObjectToString(ulStyle || {});
        this._listOlBaseStyle = styleObjectToString(olStyle || {});
        this._listItemBaseStyle = styleObjectToString(liStyle || {});
      })
      .catch(() => {});
  }

  get listType() {
    const t = this.node?.listType;
    if (!t || t === "ul") return "ul";
    return "ol";
  }

  get listTypeOptions() {
    return [
      { label: "Bullets (•)", value: "ul" },
      { label: "Numbered (1. 2. 3.)", value: "ol" },
    ];
  }

  get computedStyle() {
    const baseStyle = this.listType === "ol" ? this._listOlBaseStyle : this._listUlBaseStyle;
    const nodeStyle = styleObjectToString(this.node?.style || {});
    const merged = baseStyle && nodeStyle
      ? `${baseStyle}; ${nodeStyle}`
      : baseStyle || nodeStyle;
    return merged ? `position: relative; ${merged}` : "position: relative";
  }

  get editableListItems() {
    const flat = this.getFlatItemsWithDepth();
    let olCounters = {};
    return flat.map((entry, index) => {
      const depth = entry.depth;
      Object.keys(olCounters).forEach((d) => {
        if (parseInt(d, 10) > depth) delete olCounters[d];
      });
      if (!(depth in olCounters)) olCounters[depth] = 0;
      olCounters[depth]++;
      const prefix =
        this.listType === "ul"
          ? depth === 0
            ? "•"
            : depth === 1
              ? "◦"
              : "▪"
          : `${olCounters[depth]}.`;
      return {
        id: `li_${this.node.id}_${index}`,
        index,
        depth,
        indentStyle: this._listItemBaseStyle
          ? `padding-left:${depth * 20}px; ${this._listItemBaseStyle}`
          : `padding-left:${depth * 20}px`,
        prefix,
        text: String(entry.text ?? ""),
      };
    });
  }

  getFlatItemsWithDepth(items, depth = 0) {
    const source =
      items !== undefined
        ? items
        : Array.isArray(this.node?.items)
          ? this.node.items
          : [];
    let result = [];
    for (const item of source) {
      const text =
        item && typeof item === "object"
          ? String(item.text ?? item.value ?? "")
          : String(item ?? "");
      result.push({ text, depth });
      const children = item?.children;
      if (Array.isArray(children) && children.length > 0) {
        result = result.concat(this.getFlatItemsWithDepth(children, depth + 1));
      }
    }
    if (result.length === 0 && depth === 0) {
      result.push({ text: "", depth: 0 });
    }
    return result;
  }

  handleListTypeChange(event) {
    const selectedType = event.detail?.value || event.target?.value || "ul";
    const updatedNode = {
      ...this.node,
      listType: selectedType === "ol" ? "ol" : "ul",
    };
    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  handleListItemInput(event) {
    const index = parseInt(event.currentTarget.dataset.index, 10);
    if (!Number.isFinite(index)) return;

    const inputEl = event.currentTarget;
    const value = inputEl.value;
    const cursorPos = inputEl.selectionStart;

    this._activeInputElement = inputEl;
    this._activeItemIndex = index;

    const flat = this.getFlatItemsWithDepth().slice();
    flat[index] = { ...flat[index], text: value };
    this.dispatchListUpdate(flat);

    const trigger = detectSuggestionTrigger(value, cursorPos);
    if (!trigger.mode) {
      this.closeSuggestions();
      return;
    }
    if (trigger.mode === "object") {
      this.suggestionMode = "object";
      this.activeTokenPrefix = trigger.tokenText;
      this._buildObjectSuggestions(trigger.prefix);
    } else {
      this.suggestionMode = "field";
      this.activeTokenPrefix = trigger.tokenText;
      this._buildFieldSuggestions(trigger.objectName, trigger.fieldPrefix);
    }
  }

  handleListItemKeyDown(event) {
    const index = parseInt(event.currentTarget.dataset.index, 10);
    if (!Number.isFinite(index)) return;

    // Suggestion navigation intercepts arrow/enter/escape before list-item key handling
    if (this.showSuggestions) {
      const result = handleKeyDownSuggestions(
        event,
        this.activeSuggestionIndex,
        this.suggestions.length,
      );
      if (result.type === "arrowDown" || result.type === "arrowUp") {
        event.preventDefault();
        this.activeSuggestionIndex = result.newIndex;
        return;
      }
      if (result.type === "select") {
        event.preventDefault();
        const selected = this.suggestions[this.activeSuggestionIndex];
        this._insertSuggestion(index, event.currentTarget, selected.value, selected.type);
        return;
      }
      if (result.type === "escape") {
        this.closeSuggestions();
        return;
      }
    }

    const flat = this.getFlatItemsWithDepth().slice();

    if (event.key === "ArrowUp") {
      if (index > 0) {
        event.preventDefault();
        this._pendingFocusIndex = index - 1;
        this.renderedCallback();
      }
      return;
    }

    if (event.key === "ArrowDown") {
      if (index < flat.length - 1) {
        event.preventDefault();
        this._pendingFocusIndex = index + 1;
        this.renderedCallback();
      }
      return;
    }

    if (event.key === "Tab" && !event.shiftKey) {
      event.preventDefault();
      if (index > 0) {
        const maxAllowed = Math.min(flat[index - 1].depth + 1, 3);
        if (flat[index].depth < maxAllowed) {
          flat[index] = { ...flat[index], depth: flat[index].depth + 1 };
          this._pendingFocusIndex = index;
          this.dispatchListUpdate(flat);
        }
      }
      return;
    }

    if (event.key === "Tab" && event.shiftKey) {
      event.preventDefault();
      if (flat[index].depth > 0) {
        flat[index] = { ...flat[index], depth: flat[index].depth - 1 };
        this._pendingFocusIndex = index;
        this.dispatchListUpdate(flat);
      }
      return;
    }

    if (event.key === "Enter" && !event.shiftKey) {
      event.preventDefault();
      flat[index] = { ...flat[index], text: event.currentTarget.value };
      flat.splice(index + 1, 0, { text: "", depth: flat[index].depth });
      this._pendingFocusIndex = index + 1;
      this.dispatchListUpdate(flat);
      return;
    }

    if (event.key === "Enter" && event.shiftKey) {
      event.preventDefault();
      flat[index] = { ...flat[index], text: event.currentTarget.value };
      const parentDepth = Math.max(0, flat[index].depth - 1);
      flat.splice(index + 1, 0, { text: "", depth: parentDepth });
      this._pendingFocusIndex = index + 1;
      this.dispatchListUpdate(flat);
      return;
    }

    if (event.key === "Backspace" && event.currentTarget.value === "") {
      event.preventDefault();
      if (flat.length === 1) return;
      flat.splice(index, 1);
      this._pendingFocusIndex = Math.max(0, index - 1);
      this.dispatchListUpdate(flat);
    }
  }

  handleListItemBlur() {
    // Delay to allow mousedown on suggestion item to fire before blur closes dropdown
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      if (document?.documentElement?.dataset?.mergeTokenDragging === "true") return;
      this.closeSuggestions();
    }, 200);
  }

  handleSuggestionClick(event) {
    event.preventDefault();
    event.stopPropagation();
    const selectedValue = event.currentTarget.dataset.value;
    const selectedType = event.currentTarget.dataset.type;
    if (this._activeInputElement == null || this._activeItemIndex == null) return;
    this._insertSuggestion(this._activeItemIndex, this._activeInputElement, selectedValue, selectedType);
  }

  _insertSuggestion(index, inputEl, selectedValue, selectedType) {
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
      this._buildFieldSuggestions(selectedValue, "");
    }

    const flat = this.getFlatItemsWithDepth().slice();
    flat[index] = { ...flat[index], text: newText };
    this.dispatchListUpdate(flat);
  }

  _buildObjectSuggestions(prefix) {
    const filtered = buildObjectSuggestions(this.mergeTokens, prefix);
    if (filtered.length > 0) {
      this.suggestions = filtered;
      this.showSuggestions = true;
      this.activeSuggestionIndex = 0;
    } else {
      this.closeSuggestions();
    }
  }

  _buildFieldSuggestions(objectName, fieldPrefix) {
    const filtered = buildFieldSuggestions(this.mergeTokens, objectName, fieldPrefix);
    if (filtered.length > 0) {
      this.suggestions = filtered;
      this.showSuggestions = true;
      this.activeSuggestionIndex = 0;
    } else {
      this.closeSuggestions();
    }
  }

  closeSuggestions() {
    this.showSuggestions = false;
    this.suggestions = [];
    this.activeSuggestionIndex = -1;
  }

  rebuildItemTree(flat) {
    const rootItems = [];
    const stack = [{ items: rootItems, depth: -1 }];

    for (const entry of flat) {
      const depth = Math.max(0, entry.depth);
      while (stack.length > 1 && stack[stack.length - 1].depth >= depth) {
        stack.pop();
      }
      const node = { text: String(entry.text ?? ""), children: [] };
      stack[stack.length - 1].items.push(node);
      stack.push({ items: node.children, depth });
    }

    return rootItems.length > 0 ? rootItems : [{ text: "", children: [] }];
  }

  dispatchListUpdate(flatOrItems) {
    const isFlat =
      Array.isArray(flatOrItems) &&
      flatOrItems.length > 0 &&
      typeof flatOrItems[0].depth === "number";

    const treeItems = isFlat
      ? this.rebuildItemTree(flatOrItems)
      : flatOrItems.map((t) => ({ text: String(t ?? ""), children: [] }));

    const updatedNode = { ...this.node, items: treeItems };
    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  renderedCallback() {
    if (this._pendingFocusIndex === null) {
      return;
    }

    const targetIndex = this._pendingFocusIndex;
    const targetCursorPosition = this._pendingCursorPosition;
    this._pendingFocusIndex = null;
    this._pendingCursorPosition = null;

    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      const inputs = this.template.querySelectorAll(".list-item-input");
      let targetInput = Array.from(inputs || []).find(
        (input) => parseInt(input.dataset.index, 10) === targetIndex,
      );

      if (!targetInput && inputs && inputs.length > 0) {
        targetInput = inputs[Math.min(targetIndex, inputs.length - 1)];
      }

      if (!targetInput) {
        return;
      }

      targetInput.focus();
      const len = targetInput.value.length;
      const cursorPosition = Number.isInteger(targetCursorPosition)
        ? Math.max(0, Math.min(targetCursorPosition, len))
        : len;
      targetInput.setSelectionRange(cursorPosition, cursorPosition);
    }, 0);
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

    const index = parseInt(inputEl.dataset.index, 10);
    if (!Number.isFinite(index)) {
      return;
    }

    const flat = this.getFlatItemsWithDepth().slice();
    const currentItem = flat[index] || { text: "", depth: 0 };
    const previousValue = String(currentItem.text ?? "");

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

    flat[index] = { ...currentItem, text: nextValue };
    this._pendingFocusIndex = index;
    this._pendingCursorPosition = insertionStart + droppedText.length;
    this.dispatchListUpdate(flat);
  }
}