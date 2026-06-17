import { LightningElement, api } from "lwc";


const DEFAULT_CELL = {
  formatType: "text",
  hAlign: "auto",
  vAlign: "middle",
  fontWeight: "normal",
  truncation: false,
};

export default class TableColumnEditor extends LightningElement {
  @api node;

  get columnLabel() {
    if (this.node?.type === "tableCell") return "Cell";
    return `Column ${(this.node?.colIndex ?? 0) + 1}`;
  }

  // Normalize legacy formatType values from old data (number/currency/percent → number-currency)
  _normalizeFormatType(formatType) {
    if (formatType === "number" || formatType === "currency" || formatType === "percent") {
      return "number-currency";
    }
    return formatType || "text";
  }

  get _cell() {
    const raw = { ...DEFAULT_CELL, ...(this.node?.cellConfig || {}) };
    return { ...raw, formatType: this._normalizeFormatType(raw.formatType) };
  }

  get columnWidth()    { return this.node?.width || ""; }
  get cellFormatType() { return this._cell.formatType; }
  get cellHAlign()     { return this._cell.hAlign; }
  get cellVAlign()     { return this._cell.vAlign; }
  get cellFontWeight() { return this._cell.fontWeight; }
  get cellTruncation() { return this._cell.truncation; }

  get hAlignOptions() {
    return [
      { label: "Auto",   value: "auto"   },
      { label: "Left",   value: "left"   },
      { label: "Center", value: "center" },
      { label: "Right",  value: "right"  },
    ];
  }

  get vAlignOptions() {
    return [
      { label: "Top",    value: "top"    },
      { label: "Middle", value: "middle" },
      { label: "Bottom", value: "bottom" },
    ];
  }

  get fontWeightOptions() {
    return [
      { label: "Normal", value: "normal" },
      { label: "Bold",   value: "bold"   },
    ];
  }

  get formatTypeOptions() {
    return [
      { label: "Text",            value: "text"            },
      { label: "Number/Currency", value: "number-currency" },
      { label: "Date",            value: "date"            },
    ];
  }



  _emit(cellConfig, width) {
    const n = this.node;
    if (!n) return;
    const resolvedWidth = width !== undefined ? width : (n.width || "");
    const base = { id: n.id, tableNodeId: n.tableNodeId, sectionId: n.sectionId, cellConfig, width: resolvedWidth };
    const detail = n.type === "tableCell"
      ? { ...base, type: "tableCell", cellId: n.cellId, colIndex: n.colIndex }
      : { ...base, type: "tableColumn", colIndex: n.colIndex };
    this.dispatchEvent(new CustomEvent("update", { detail }));
  }

  handleWidthChange(event) {
    const value = event.detail?.value ?? event.target?.value ?? "";
    this._emit(this._cell, value);
  }

  handleChange(event) {
    const key   = event.target.dataset.key;
    const value = event.detail?.value ?? event.target.value;
    this._applyChange(key, value);
  }

  handleTruncationChange(event) {
    const checked = event.detail?.checked ?? event.target?.checked ?? false;
    this._applyChange("truncation", checked);
  }

  _applyChange(key, value) {
    const currentCell = { ...DEFAULT_CELL, ...(this.node?.cellConfig || {}) };

    const stored = currentCell[key];
    if (String(value ?? "") === String(stored ?? "")) return;

    const nextCell = { ...currentCell, [key]: value };
    // When format type changes and hAlign is auto, resolve the auto alignment
    if (key === "formatType" && nextCell.hAlign === "auto") {
      nextCell.hAlign = "auto";
    }

    this._emit(nextCell);
  }
}