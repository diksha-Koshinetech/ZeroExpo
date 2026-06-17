import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const UNIT_TO_IN = {
  in: 1,
  mm: 1 / 25.4,
  cm: 1 / 2.54,
  pt: 1 / 72,
  px: 1 / 96,
};

// Convert a numeric CSS value from one unit to another, preserving 4 significant decimals.
function convertSide(value, fromUnit, toUnit) {
  const n = parseFloat(value);
  if (!value || isNaN(n) || fromUnit === toUnit) return value;
  return String(
    parseFloat(((n * UNIT_TO_IN[fromUnit]) / UNIT_TO_IN[toUnit]).toFixed(4)),
  );
}

const MODES = [
  { value: "uniform", label: "All" },
  { value: "vh", label: "V / H" },
  { value: "independent", label: "Sides" },
];

const BTN_BASE =
  "flex-1 px-2 py-1 border-none rounded-[5px] text-[11px] font-medium cursor-pointer transition-[background,color] duration-[130ms]";
const BTN_ACTIVE = "bg-white text-[#1664f5] shadow-[0_1px_3px_rgba(0,0,0,0.1)]";
const BTN_IDLE =
  "bg-transparent text-[#5f5e5b] hover:bg-white/60 hover:text-[#18181a]";

export default class MarginInputPanel extends LightningElement {
  @api mode = "uniform";
  @api top = "1";
  @api right = "1";
  @api bottom = "1";
  @api left = "1";
  @api unit = "in";
  @api errors = {};

  connectedCallback() {
    loadStyle(this, docIntentStyles);
  }

  get modes() {
    return MODES.map((m) => ({
      ...m,
      isActive: m.value === this.mode,
      btnClass: `${BTN_BASE} ${m.value === this.mode ? BTN_ACTIVE : BTN_IDLE}`,
    }));
  }

  get isUniform() {
    return this.mode === "uniform";
  }
  get isVH() {
    return this.mode === "vh";
  }
  get isIndependent() {
    return this.mode === "independent";
  }

  get uniformValue() {
    return this.top;
  }
  get verticalValue() {
    return this.top;
  }
  get horizontalValue() {
    return this.right;
  }

  get topError() {
    return (this.errors && this.errors.top) || "";
  }
  get rightError() {
    return (this.errors && this.errors.right) || "";
  }
  get bottomError() {
    return (this.errors && this.errors.bottom) || "";
  }
  get leftError() {
    return (this.errors && this.errors.left) || "";
  }
  get uniformError() {
    return (this.errors && this.errors.top) || "";
  }
  get verticalError() {
    return (this.errors && this.errors.top) || "";
  }
  get horizontalError() {
    return (this.errors && this.errors.right) || "";
  }

  handleModeChange(event) {
    const newMode = event.currentTarget.dataset.mode;
    if (newMode === this.mode) return;
    this.dispatchEvent(
      new CustomEvent("modechange", { detail: { mode: newMode } }),
    );
  }

  _emit(top, right, bottom, left, unit) {
    this.dispatchEvent(
      new CustomEvent("change", {
        detail: { top, right, bottom, left, unit },
      }),
    );
  }

  handleUniformChange(event) {
    const { numericValue, unit } = event.detail;
    this._emit(numericValue, numericValue, numericValue, numericValue, unit);
  }

  handleVerticalChange(event) {
    const { numericValue, unit } = event.detail;
    const right = convertSide(this.right, this.unit, unit);
    this._emit(numericValue, right, numericValue, right, unit);
  }

  handleHorizontalChange(event) {
    const { numericValue, unit } = event.detail;
    const top = convertSide(this.top, this.unit, unit);
    const bottom = convertSide(this.bottom, this.unit, unit);
    this._emit(top, numericValue, bottom, numericValue, unit);
  }

  handleTopChange(event) {
    const { numericValue, unit } = event.detail;
    const right = convertSide(this.right, this.unit, unit);
    const bottom = convertSide(this.bottom, this.unit, unit);
    const left = convertSide(this.left, this.unit, unit);
    this._emit(numericValue, right, bottom, left, unit);
  }

  handleRightChange(event) {
    const { numericValue, unit } = event.detail;
    const top = convertSide(this.top, this.unit, unit);
    const bottom = convertSide(this.bottom, this.unit, unit);
    const left = convertSide(this.left, this.unit, unit);
    this._emit(top, numericValue, bottom, left, unit);
  }

  handleBottomChange(event) {
    const { numericValue, unit } = event.detail;
    const top = convertSide(this.top, this.unit, unit);
    const right = convertSide(this.right, this.unit, unit);
    const left = convertSide(this.left, this.unit, unit);
    this._emit(top, right, numericValue, left, unit);
  }

  handleLeftChange(event) {
    const { numericValue, unit } = event.detail;
    const top = convertSide(this.top, this.unit, unit);
    const right = convertSide(this.right, this.unit, unit);
    const bottom = convertSide(this.bottom, this.unit, unit);
    this._emit(top, right, bottom, numericValue, unit);
  }
}