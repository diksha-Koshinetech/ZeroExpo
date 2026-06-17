import { LightningElement, api, track } from "lwc";
import {
  buildFieldSuggestions,
  buildObjectSuggestions,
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

const PURE_MERGE_FIELD_RE = /^\{\{([^{}]+)\}\}$/;

const DEFAULT_BODY_CELL_CONFIG = {
  formatType: "text", hAlignMode: "auto", hAlign: "left",
  vAlign: "middle", fontWeight: "normal", truncation: false,
};

function detectFormatType(value, fieldTypeMap) {
  const trimmed = String(value || "").trim();
  const match = trimmed.match(PURE_MERGE_FIELD_RE);
  if (!match) return "text";
  const fieldPath = match[1]; // e.g. "Account.Id"
  return (fieldTypeMap && fieldTypeMap[fieldPath]) || "text";
}

export default class TableRenderer extends LightningElement {
  @api node;
  @api sectionId;
  @api mergeTokens = [];
  @api fieldTypeMap = {};
  @track selectedCellId = null;

  @track showSuggestions = false;
  @track suggestions = [];
  @track suggestionMode = "";
  @track activeTokenPrefix = "";
  @track activeSuggestionIndex = -1;
  @track _activeInputElement = null;

  _undoStack = new UndoStack();

  // Styles applied to <th> element: background-color and vertical-align
  _resolveHeaderThStyle() {
    const h = this.node?.headerConfig || {};
    const styles = {};
    if (h.vAlign) styles["vertical-align"] = h.vAlign;
    if (h.bgColor) styles["background-color"] = h.bgColor;
    return styles;
  }

  // Styles applied to the <input> inside <th>: text-align, font-weight, and text color.
  // color must be on the <input> inline style so it overrides the .tr-th input[type="text"] CSS rule.
  _resolveHeaderInputStyle() {
    const h = this.node?.headerConfig || {};
    const styles = {};
    if (h.hAlign) styles["text-align"] = h.hAlign;
    if (h.fontWeight) styles["font-weight"] = h.fontWeight;
    if (h.textColor) styles.color = h.textColor;
    return styles;
  }

  _resolveCellConfigStyle(config) {
    if (!config) return {};
    const c = config;
    const styles = {};
    const align = c.hAlignMode === "auto"
      ? ({ text: "left", "number-currency": "right", number: "right", currency: "right", date: "center" }[c.formatType] || "left")
      : (c.hAlign || "left");
    styles["text-align"] = align;
    if (c.vAlign) styles["vertical-align"] = c.vAlign;
    if (c.fontWeight) styles["font-weight"] = c.fontWeight;
    if (c.truncation) {
      styles.overflow = "hidden";
      styles["text-overflow"] = "ellipsis";
      styles["white-space"] = "nowrap";
      styles["max-width"] = "0";
    }
    return styles;
  }

  get tableNodeWithStyles() {
    if (!this.node?.children) return this.node;
    const headerThStyles = this._resolveHeaderThStyle();
    const headerInputStyles = this._resolveHeaderInputStyle();

    return {
      ...this.node,
      children: this.node.children.map((row, rowIdx) => {
        const isHeader = rowIdx === 0;
        // Strip color/background-color from header <tr> style — those are now owned
        // by headerConfig and applied per-<th> via computedThStyle. Without stripping,
        // a previously-set row.style["background-color"] re-emerges as a ghost color
        // on the <tr> whenever headerConfig.bgColor is cleared.
        const rowStyleForRender = isHeader
          ? Object.fromEntries(
              Object.entries(row.style || {}).filter(
                ([k]) => k !== "color" && k !== "background-color"
              )
            )
          : (row.style || {});
        return {
          ...row,
          isHeader,
          computedRowStyle: styleObjectToString(rowStyleForRender),
          children: row.children.map((cell, colIdx) => {
            const colCellConfig = this.node.columns?.[colIdx]?.cellConfig;
            const resolvedConfig = isHeader
              ? null
              : { ...(colCellConfig || {}), ...(cell.config || {}) };
            const colInputStyleOverrides = isHeader
              ? headerInputStyles
              : this._resolveCellConfigStyle(resolvedConfig);
            const merged = { ...colInputStyleOverrides, ...(cell.style || {}) };
            // Layout props (width, padding, background-color) belong on the th/td container,
            // not the input element — input must stay width:100% to fill its cell.
            const CONTAINER_PROPS = new Set(["width", "padding", "padding-top", "padding-right", "padding-bottom", "padding-left", "background-color", "vertical-align", "border"]);
            const containerStyle = {};
            const inputStyle = {};
            for (const [k, v] of Object.entries(merged)) {
              if (CONTAINER_PROPS.has(k)) containerStyle[k] = v;
              else inputStyle[k] = v;
            }
            const isSelected = cell.id === this.selectedCellId;
            return {
              ...cell,
              colIndex: colIdx,
              thClass: isSelected ? "tr-th tr-col-selected" : "tr-th",
              tdClass: isSelected ? "tr-td tr-col-selected" : "tr-td",
              computedContainerStyle: styleObjectToString(containerStyle),
              computedCellStyle: styleObjectToString(inputStyle),
              computedThStyle: isHeader ? styleObjectToString({ ...containerStyle, ...headerThStyles }) : "",
            };
          }),
        };
      }),
    };
  }

  get tableHeaderRow() {
    if (this.node?.headerConfig?.showHeader === false) return null;
    const t = this.tableNodeWithStyles;
    return t?.children?.[0] || null;
  }

  get tableBodyRows() {
    const t = this.tableNodeWithStyles;
    const rows = t?.children;
    if (!rows || rows.length <= 1) return [];
    return rows.slice(1);
  }

  get tableComputedStyle() {
    const styleStr = styleObjectToString(this.node?.style || {});
    const baseStyles = "border-collapse: collapse; width: 100% !important";
    return styleStr
      ? `${baseStyles}; ${styleStr}`
      : `${baseStyles}; font-size: 0.875rem`;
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

  // tableRenderer-specific: resolves the cell by data-id, not by node.id
  fireValueChange(inputEl) {
    const cellId = inputEl?.dataset?.id;
    if (!cellId) {
      return;
    }

    const newValue = inputEl.value;
    const updatedNode = {
      ...this.node,
      children: this.node.children.map((row, rowIdx) => ({
        ...row,
        children: row.children.map((cell) => {
          if (cell.id !== cellId) return cell;
          if (rowIdx === 0) return { ...cell, value: newValue };
          const cfg = { ...DEFAULT_BODY_CELL_CONFIG, ...(cell.config || {}) };
          // Only auto-detect when no explicit format has been set (still at default "text").
          // Preserves manual Date/Number/Currency choices if the user edits a literal or token.
          const detectedFormat = cfg.formatType !== DEFAULT_BODY_CELL_CONFIG.formatType
            ? cfg.formatType
            : detectFormatType(newValue, this.fieldTypeMap);
          return { ...cell, value: newValue, config: { ...cfg, formatType: detectedFormat } };
        }),
      })),
    };

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      }),
    );
  }

  // tableRenderer-specific: key includes cell id when available
  getUndoFieldKey(inputEl) {
    if (inputEl?.dataset?.id) {
      return `cell:${inputEl.dataset.id}`;
    }
    return `node:${this.node.id}`;
  }

  handleKeyDown(event) {
    if (isUndoShortcut(event)) {
      const inputEl = event.target;
      if (
        inputEl instanceof HTMLInputElement ||
        inputEl instanceof HTMLTextAreaElement
      ) {
        const previousValue = this._undoStack.pop(
          this.getUndoFieldKey(inputEl),
        );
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
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.closeSuggestions();
    }, 200);
  }

  handleCellBlur(event) {
    const inputElement = event.target;

    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.closeSuggestions();
      this.fireValueChange(inputElement);
    }, 250);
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

    this._undoStack.push(
      this.getUndoFieldKey(inputEl),
      previousValue,
      nextValue,
    );
    this.fireValueChange(inputEl);
  }

  handleAddRow(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("addrow", {
        detail: { nodeId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleDeleteRow(event) {
    event.stopPropagation();
    const rowId = event.currentTarget.dataset.rowId;
    this.dispatchEvent(
      new CustomEvent("deleterow", {
        detail: { nodeId: this.node.id, rowId, sectionId: this.sectionId },
      }),
    );
  }

  handleAddColumn(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("addcolumn", {
        detail: { nodeId: this.node.id, sectionId: this.sectionId },
      }),
    );
  }

  handleColumnSelect(event) {
    event.stopPropagation();
    const colIndex = parseInt(event.currentTarget.dataset.colIndex, 10);
    if (isNaN(colIndex)) return;
    this.selectedCellId = event.currentTarget.dataset.cellId || null;
    this.dispatchEvent(
      new CustomEvent("columnselect", {
        detail: {
          nodeId: this.node.id,
          sectionId: this.sectionId,
          colIndex,
        },
      }),
    );
  }

  handleBodyCellSelect(event) {
    event.stopPropagation();
    const cellId = event.currentTarget.dataset.cellId;
    const colIndex = parseInt(event.currentTarget.dataset.colIndex, 10);
    if (!cellId) return;
    this.selectedCellId = cellId;
    let foundCell = null;
    for (const row of (this.node.children || []).slice(1)) {
      const cell = (row.children || []).find((c) => c.id === cellId);
      if (cell) { foundCell = cell; break; }
    }
    const detectedFormat = foundCell ? detectFormatType(foundCell.value, this.fieldTypeMap) : "text";
    const cellConfig = {
      ...DEFAULT_BODY_CELL_CONFIG,
      ...(foundCell?.config || {}),
      formatType: detectedFormat,
    };
    this.dispatchEvent(
      new CustomEvent("bodycellselect", {
        detail: {
          nodeId: this.node.id,
          sectionId: this.sectionId,
          cellId,
          colIndex,
          cellConfig,
        },
      }),
    );
  }

  handleDeleteColumn(event) {
    event.stopPropagation();
    const colIndex = parseInt(event.currentTarget.dataset.colIndex, 10);
    this.dispatchEvent(
      new CustomEvent("deletecolumn", {
        detail: { nodeId: this.node.id, colIndex, sectionId: this.sectionId },
      }),
    );
  }

  handleRowStyleChange(event) {
    event.stopPropagation();
    const rowId = event.currentTarget.dataset.rowId;
    const styleKey = event.currentTarget.dataset.styleKey;
    const value = event.currentTarget.value;

    const updatedNode = {
      ...this.node,
      children: this.node.children.map((row) => {
        if (row.id !== rowId) return row;
        const updatedStyle = { ...(row.style || {}), [styleKey]: value };
        return { ...row, style: updatedStyle };
      }),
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