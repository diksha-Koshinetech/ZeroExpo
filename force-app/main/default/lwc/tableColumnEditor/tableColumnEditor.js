import { LightningElement, api } from "lwc";

const AUTO_ALIGN = {
  text: "left",
  "number-currency": "right",
  number: "right",
  currency: "right",
  date: "center",
};

const DEFAULT_CELL = {
  formatType: "text",
  hAlignMode: "auto",
  hAlign: "left",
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

  get cellFormatType()  { return this._cell.formatType; }
  get cellHAlignMode()  { return this._cell.hAlignMode; }
  get cellHAlign()      { return this._cell.hAlign; }
  get cellVAlign()      { return this._cell.vAlign; }
  get cellFontWeight()  { return this._cell.fontWeight; }
  get cellTruncation()  { return this._cell.truncation; }
  get cellAlignIsAuto() { return this._cell.hAlignMode === "auto"; }

  get hAlignOptions() {
    return [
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

  get hAlignModeOptions() {
    return [
      { label: "Auto",   value: "auto"   },
      { label: "Manual", value: "manual" },
    ];
  }

  _emit(cellConfig) {
    const n = this.node;
    if (!n) return;
    const base = { id: n.id, tableNodeId: n.tableNodeId, sectionId: n.sectionId, cellConfig };
    const detail = n.type === "tableCell"
      ? { ...base, type: "tableCell", cellId: n.cellId }
      : { ...base, type: "tableColumn", colIndex: n.colIndex };
    this.dispatchEvent(new CustomEvent("update", { detail }));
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
    if (key === "formatType" && nextCell.hAlignMode === "auto") {
      nextCell.hAlign = AUTO_ALIGN[value] || "left";
    }

    this._emit(nextCell);
  }
}