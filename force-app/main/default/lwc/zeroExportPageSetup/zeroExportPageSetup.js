import { LightningElement, api, track } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const CSS_DIM_RE = /^\d*\.?\d+$/;

const PRESET_DEFAULTS = {
  letter: { width: "8.5", height: "11", unit: "in" },
  a4: { width: "8.27", height: "11.69", unit: "in" },
  legal: { width: "8.5", height: "14", unit: "in" },
};

// Conversion factors to inches for each supported CSS unit
const UNIT_TO_IN = {
  in: 1,
  mm: 1 / 25.4,
  cm: 1 / 2.54,
  pt: 1 / 72,
  px: 1 / 96,
};

function validateDim(val) {
  return val === "" || CSS_DIM_RE.test(String(val));
}

// Convert a numeric CSS value from one unit to another, preserving 4 significant decimals.
function convertDim(value, fromUnit, toUnit) {
  const n = parseFloat(value);
  if (!value || isNaN(n) || fromUnit === toUnit) return value;
  const inVal = n * UNIT_TO_IN[fromUnit];
  const result = inVal / UNIT_TO_IN[toUnit];
  return String(parseFloat(result.toFixed(4)));
}

export default class ZeroExportPageSetup extends LightningElement {
  // ===== Public API =====

  @api templateVersionId = null;
  @api advancedMode = false;

  // ===== State =====
  @track preset = "letter";
  @track orientation = "portrait";

  @track widthValue = "8.5";
  @track heightValue = "11";
  @track dimUnit = "in";

  // tracks the orientation at last save/load to detect unsaved changes
  _savedOrientation = "portrait";

  @track marginMode = "uniform";
  @track margins = { top: "1", right: "1", bottom: "1", left: "1", unit: "in" };

  // per-mode margin cache
  _marginCache = {
    uniform: { top: "1", right: "1", bottom: "1", left: "1", unit: "in" },
    vh: { top: "1", right: "1", bottom: "1", left: "1", unit: "in" },
    independent: { top: "1", right: "1", bottom: "1", left: "1", unit: "in" },
  };

  @track pageNumbering = {
    enabled: false,
    position: "footer-center",
    format: "page-x-of-y",
    startFrom: 1,
  };

  @track errors = { width: "", height: "", margins: {} };

  labelPageNumbering = "Page Numbering";

  // ===== Getters & Setters =====
  get widthCss() {
    return this.widthValue ? `${this.widthValue}${this.dimUnit}` : "";
  }
  get heightCss() {
    return this.heightValue ? `${this.heightValue}${this.dimUnit}` : "";
  }
  get marginTopCss() {
    return this.margins.top ? `${this.margins.top}${this.margins.unit}` : "";
  }
  get marginRightCss() {
    return this.margins.right
      ? `${this.margins.right}${this.margins.unit}`
      : "";
  }
  get marginBottomCss() {
    return this.margins.bottom
      ? `${this.margins.bottom}${this.margins.unit}`
      : "";
  }
  get marginLeftCss() {
    return this.margins.left ? `${this.margins.left}${this.margins.unit}` : "";
  }

  get isCustomPreset() {
    return this.preset === "custom";
  }

  get orientationChanged() {
    return this.orientation !== this._savedOrientation;
  }

  // ===== Lifecycle =====
  connectedCallback() {
    loadStyle(this, docIntentStyles);
    // Signal readiness so the parent can call setPageSetup synchronously
    // after the component is in the DOM, avoiding Promise.resolve() race conditions.
    this.dispatchEvent(new CustomEvent("ready"));
  }

  // ===== Event Handlers =====

  handlePresetChange(event) {
    const { value } = event.detail;
    this.preset = value;
    if (value !== "custom") {
      const d = PRESET_DEFAULTS[value];
      const dims =
        this.orientation === "landscape"
          ? { width: d.height, height: d.width, unit: d.unit }
          : { width: d.width, height: d.height, unit: d.unit };
      this.widthValue = dims.width;
      this.heightValue = dims.height;
      this.dimUnit = dims.unit;
    }
    this._markDirty();
  }

  handleOrientationChange(event) {
    const newOrientation = event.detail.value;
    if (newOrientation === this.orientation) return;
    const tmp = this.widthValue;
    this.widthValue = this.heightValue;
    this.heightValue = tmp;
    this.orientation = newOrientation;
    this._markDirty();
  }

  handleWidthChange(event) {
    const { numericValue, unit } = event.detail;
    if (unit !== this.dimUnit) {
      // Unit changed — convert the other dimension so it stays semantically correct
      this.heightValue = convertDim(this.heightValue, this.dimUnit, unit);
    }
    this.widthValue = numericValue;
    this.dimUnit = unit;
    if (this.preset !== "custom") {
      this.preset = "custom";
    }
    this.errors = {
      ...this.errors,
      width: validateDim(numericValue) ? "" : "Enter a valid number",
    };
    this._markDirty();
  }

  handleHeightChange(event) {
    const { numericValue, unit } = event.detail;
    if (unit !== this.dimUnit) {
      // Unit changed — convert the other dimension so it stays semantically correct
      this.widthValue = convertDim(this.widthValue, this.dimUnit, unit);
    }
    this.heightValue = numericValue;
    this.dimUnit = unit;
    if (this.preset !== "custom") {
      this.preset = "custom";
    }
    this.errors = {
      ...this.errors,
      height: validateDim(numericValue) ? "" : "Enter a valid number",
    };
    this._markDirty();
  }

  handleMarginModeChange(event) {
    const newMode = event.detail.mode;
    // Save current values into cache before switching
    this._marginCache[this.marginMode] = { ...this.margins };
    this.marginMode = newMode;
    // Restore from cache if previously entered
    this.margins = { ...this._marginCache[newMode] };
    this._markDirty();
  }

  handleMarginChange(event) {
    const { top, right, bottom, left, unit } = event.detail;
    this.margins = { top, right, bottom, left, unit };
    this._marginCache[this.marginMode] = { ...this.margins };
    this._markDirty();
  }

  handlePageNumberingChange(event) {
    const { enabled, position, format, startFrom } = event.detail;
    this.pageNumbering = { enabled, position, format, startFrom };
    this._markDirty();
  }

  // ===== Public Methods =====

  @api
  setPageSetup(json) {
    if (!json) return;
    try {
      const data = typeof json === "string" ? JSON.parse(json) : json;
      this._applyPersistedState(data);
    } catch (e) {
      // malformed JSON — start fresh
    }
  }

  // ===== Private Helpers =====

  _markDirty() {
    const payload = this._buildPayload();
    this.dispatchEvent(
      new CustomEvent("pagesetupchange", {
        detail: {
          pageSetupJson: payload,
          orientationChanged: this.orientationChanged,
        },
      }),
    );
  }

  _buildPayload() {
    return JSON.stringify({
      preset: this.preset,
      orientation: this.orientation,
      width: this.widthCss,
      height: this.heightCss,
      margins: {
        mode: this.marginMode,
        top: this.marginTopCss,
        right: this.marginRightCss,
        bottom: this.marginBottomCss,
        left: this.marginLeftCss,
      },
      pageNumbering: { ...this.pageNumbering },
    });
  }

  _applyPersistedState(data) {
    if (data.preset) this.preset = data.preset;
    if (data.orientation) {
      this.orientation = data.orientation;
      this._savedOrientation = data.orientation;
    }
    if (data.width) {
      const { num, unit } = this._splitCss(data.width);
      this.widthValue = num;
      this.dimUnit = unit;
    }
    if (data.height) {
      const { num } = this._splitCss(data.height);
      this.heightValue = num;
    }
    if (data.pageNumbering) {
      const pn = data.pageNumbering;
      this.pageNumbering = {
        enabled: pn.enabled ?? false,
        position: pn.position || "footer-center",
        format: pn.format || "page-x-of-y",
        startFrom: pn.startFrom ?? 1,
      };
    }
    if (data.margins) {
      const m = data.margins;
      const { num: topNum, unit: mUnit } = this._splitCss(m.top || "1in");
      this.marginMode = m.mode || "uniform";
      this.margins = {
        top: topNum,
        right: this._splitCss(m.right || "1in").num,
        bottom: this._splitCss(m.bottom || "1in").num,
        left: this._splitCss(m.left || "1in").num,
        unit: mUnit,
      };
      this._marginCache[this.marginMode] = { ...this.margins };
    }
  }

  _splitCss(val) {
    const s = String(val).trim();
    const match = s.match(/^(\d*\.?\d+)(in|mm|pt|cm|px)$/);
    if (match) return { num: match[1], unit: match[2] };
    return { num: s.replace(/[^\d.]/g, ""), unit: "in" };
  }
}