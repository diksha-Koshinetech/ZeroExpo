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
  formatType: "text", hAlign: "auto",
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
  @track _expandedColIndices = new Set();

  @track showSuggestions = false;
  @track suggestions = [];
  @track suggestionMode = "";
  @track activeTokenPrefix = "";
  @track activeSuggestionIndex = -1;
  @track _activeInputElement = null;

  _undoStack = new UndoStack();
  _resizingColIndex = null;
  _resizeStartX = 0;
  _resizeStartWidth = 0;
  _boundResizeMouseMove = null;
  _boundResizeMouseUp = null;
  _boundHandleOutsidePointerDown = null;
  _suppressNextExpand = false;

  connectedCallback() {
    this._boundHandleOutsidePointerDown = this._handleOutsidePointerDown.bind(this);
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.addEventListener("pointerdown", this._boundHandleOutsidePointerDown, { capture: true });
  }

  disconnectedCallback() {
    if (this._boundHandleOutsidePointerDown) {
      // eslint-disable-next-line @lwc/lwc/no-document-query
      document.removeEventListener("pointerdown", this._boundHandleOutsidePointerDown, { capture: true });
      this._boundHandleOutsidePointerDown = null;
    }
  }

  _handleOutsidePointerDown(event) {
    if (this._expandedColIndices.size === 0) {
      this._suppressNextExpand = false;
      return;
    }

    const thElements = this.template.querySelectorAll("th.tr-th");
    let clickedInsideExpanded = false;

    // Check if click landed inside any expanded <th> header
    this._expandedColIndices.forEach((colIdx) => {
      const th = thElements[colIdx];
      if (!(th instanceof HTMLElement)) return;
      const rect = th.getBoundingClientRect();
      if (
        event.clientX >= rect.left && event.clientX <= rect.right &&
        event.clientY >= rect.top && event.clientY <= rect.bottom
      ) {
        clickedInsideExpanded = true;
      }
    });

    // Allow clicks on body cells in the same expanded column (coordinate-based — event.target
    // is retargeted to the host element in LWC document listeners, so closest() won't work)
    if (!clickedInsideExpanded) {
      this._expandedColIndices.forEach((colIdx) => {
        const tds = this.template.querySelectorAll(`td[data-col-index="${colIdx}"]`);
        tds.forEach((td) => {
          if (!(td instanceof HTMLElement)) return;
          const rect = td.getBoundingClientRect();
          if (
            event.clientX >= rect.left && event.clientX <= rect.right &&
            event.clientY >= rect.top && event.clientY <= rect.bottom
          ) {
            clickedInsideExpanded = true;
          }
        });
      });
    }

    if (!clickedInsideExpanded) {
      this._expandedColIndices = new Set();
      this._suppressNextExpand = true;
    }
  }

  renderedCallback() {
    const cellValueMap = new Map();
    for (const row of (this.node?.children || [])) {
      for (const cell of (row.children || [])) {
        cellValueMap.set(cell.id, cell.value || "");
      }
    }
    this.template.querySelectorAll("textarea.tr-cell-textarea").forEach((ta) => {
      const expected = cellValueMap.get(ta.dataset.id) ?? "";
      // Only sync value when the textarea is not focused to avoid disrupting active input
      if (this.template.activeElement !== ta && ta.value !== expected) {
        ta.value = expected;
      }
    });
  }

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
    const align = c.hAlign === "auto"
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
          colorValue: row.style?.color || "#000000",
          bgColorValue: row.style?.["background-color"] || "#ffffff",
          children: row.children.map((cell, colIdx) => {
            const colCellConfig = this.node.columns?.[colIdx]?.cellConfig;
            const resolvedConfig = isHeader
              ? null
              : { ...(colCellConfig || {}), ...(cell.config || {}) };
            const colInputStyleOverrides = isHeader
              ? headerInputStyles
              : this._resolveCellConfigStyle(resolvedConfig);
            // Seed row-level color so it reaches the <input> — inputs don't inherit
            // CSS color from <tr> in browsers, but the PDF renderer applies it directly.
            const rowColorBase = (!isHeader && row.style?.color) ? { color: row.style.color } : {};
            const merged = { ...rowColorBase, ...colInputStyleOverrides, ...(cell.style || {}) };
            // Layout props (width, padding, background-color) belong on the th/td container,
            // not the textarea element — textarea must stay width:100% to fill its cell.
            const CONTAINER_PROPS = new Set(["width", "padding", "padding-top", "padding-right", "padding-bottom", "padding-left", "background-color", "vertical-align", "border"]);
            const containerStyle = {};
            const inputStyle = {};
            for (const [k, v] of Object.entries(merged)) {
              if (CONTAINER_PROPS.has(k)) containerStyle[k] = v;
              else inputStyle[k] = v;
            }
            // Apply configured column width to the cell container
            const colWidth = this.node.columns?.[colIdx]?.width;
            if (colWidth) containerStyle.width = colWidth;
            const isSelected = cell.id === this.selectedCellId;
            const isExpanded = this._expandedColIndices.has(colIdx);
            let thStyle = '';
            if (isExpanded) {
              thStyle = 'width: auto; min-width: max-content';
            } else if (colWidth) {
              thStyle = `width: ${colWidth}; min-width: ${colWidth}`;
            }
            const thClass = [
              isSelected ? "tr-th tr-col-selected" : "tr-th",
              isExpanded ? "tr-col-expanded" : "",
            ].filter(Boolean).join(" ");
            const tdClass = isSelected ? "tr-td tr-col-selected" : "tr-td";
            const baseThStyle = isHeader ? styleObjectToString(headerThStyles) : "";
            const computedThStyle = thStyle
              ? (baseThStyle ? `${baseThStyle}; ${thStyle}` : thStyle)
              : baseThStyle;
            return {
              ...cell,
              colIndex: colIdx,
              thClass,
              tdClass,
              computedContainerStyle: styleObjectToString(containerStyle),
              computedCellStyle: styleObjectToString(inputStyle),
              computedThStyle,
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

  get tableWrapClass() {
    return this._expandedColIndices.size > 0
      ? "tr-table-wrap overflow-x-auto overflow-y-visible"
      : "tr-table-wrap";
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
      // Auto-resize for browsers that don't support field-sizing:content
      if (inputEl.tagName === "TEXTAREA") {
        inputEl.style.height = "auto";
        inputEl.style.height = `${inputEl.scrollHeight}px`;
      }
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

    if (this._suppressNextExpand) {
      this._suppressNextExpand = false;
      this.dispatchEvent(
        new CustomEvent("columnselect", {
          detail: { nodeId: this.node.id, sectionId: this.sectionId, colIndex },
        }),
      );
      return;
    }

    // Expand this column — collapse only happens via outside click
    if (!this._expandedColIndices.has(colIndex)) {
      const next = new Set(this._expandedColIndices);
      next.add(colIndex);
      this._expandedColIndices = next;
    }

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

  handleResizeMouseDown(event) {
    event.preventDefault();
    event.stopPropagation();
    const colIndex = parseInt(event.currentTarget.dataset.colIndex, 10);
    if (isNaN(colIndex)) return;

    this._resizingColIndex = colIndex;
    this._resizeStartX = event.clientX;

    const th = event.currentTarget.closest("th");
    this._resizeStartWidth = th ? th.getBoundingClientRect().width : 100;

    this._boundResizeMouseMove = this._handleResizeMouseMove.bind(this);
    this._boundResizeMouseUp = this._handleResizeMouseUp.bind(this);
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.addEventListener("mousemove", this._boundResizeMouseMove);
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.addEventListener("mouseup", this._boundResizeMouseUp);
  }

  _handleResizeMouseMove(event) {
    if (this._resizingColIndex === null) return;
    const dx = event.clientX - this._resizeStartX;
    const newWidth = Math.max(60, this._resizeStartWidth + dx);
    const ths = this.template.querySelectorAll("th.tr-th");
    if (ths && ths[this._resizingColIndex]) {
      ths[this._resizingColIndex].style.width = `${newWidth}px`;
      ths[this._resizingColIndex].style.minWidth = `${newWidth}px`;
    }
  }

  _handleResizeMouseUp(event) {
    if (this._resizingColIndex === null) return;
    const dx = event.clientX - this._resizeStartX;
    const newWidth = Math.max(60, this._resizeStartWidth + dx);
    const colIndex = this._resizingColIndex;

    this._resizingColIndex = null;
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.removeEventListener("mousemove", this._boundResizeMouseMove);
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.removeEventListener("mouseup", this._boundResizeMouseUp);

    const columns = [...(this.node.columns || [])];
    while (columns.length <= colIndex) columns.push({});
    columns[colIndex] = { ...columns[colIndex], width: `${newWidth}px` };

    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: { ...this.node, columns }, sectionId: this.sectionId },
      }),
    );
  }

  closeSuggestions() {
    this.showSuggestions = false;
    this.suggestions = [];
    this.activeSuggestionIndex = -1;
  }
}