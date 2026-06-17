import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const LABELS = {
  enabled: "Enable page numbers",
  position: "Position",
  format: "Format",
  startFrom: "Start from",
  headerLeft: "Header left",
  headerCenter: "Header center",
  headerRight: "Header right",
  footerLeft: "Footer left",
  footerCenter: "Footer center",
  footerRight: "Footer right",
  fmtNumber: "1",
  fmtPageX: "Page 1",
  fmtXofY: "1 / N",
  fmtPageXofY: "Page 1 of N",
  advancedNote:
    "Position is controlled by the custom header/footer in your template.",
};

const BTN_POS_BASE =
  "flex-1 px-[6px] py-[5px] text-[10px] font-medium rounded-[4px] border-none cursor-pointer transition-[background,color,box-shadow] duration-[120ms] leading-none";
const BTN_POS_ACTIVE =
  "bg-white text-[#1664f5] shadow-[0_1px_3px_rgba(0,0,0,0.12)]";
const BTN_POS_IDLE =
  "bg-transparent text-[#5f5e5b] hover:bg-white/70 hover:text-[#18181a]";
const BTN_POS_DISABLED = "bg-transparent text-[#c4c2be] cursor-not-allowed";

const BTN_FMT_BASE =
  "flex-1 px-2 py-[5px] text-[10px] font-medium rounded-[4px] border-none cursor-pointer transition-[background,color,box-shadow] duration-[120ms] leading-none whitespace-nowrap";
const BTN_FMT_ACTIVE =
  "bg-white text-[#1664f5] shadow-[0_1px_3px_rgba(0,0,0,0.12)]";
const BTN_FMT_IDLE =
  "bg-transparent text-[#5f5e5b] hover:bg-white/70 hover:text-[#18181a]";

export default class PageNumberingPanel extends LightningElement {
  // ===== Public API =====

  @api enabled = false;
  @api position = "footer-center";
  @api format = "page-x-of-y";
  @api startFrom = 1;
  @api advancedMode = false;

  // ===== State =====

  label = {
    enabled: LABELS.enabled,
    position: LABELS.position,
    format: LABELS.format,
    startFrom: LABELS.startFrom,
    advancedNote: LABELS.advancedNote,
  };

  // ===== Getters & Setters =====

  get showControls() {
    return this.enabled;
  }

  get positionDisabled() {
    return this.advancedMode;
  }

  get showAdvancedNote() {
    return this.advancedMode && this.enabled;
  }

  get headerPositions() {
    const pos = this.position;
    const disabled = this.positionDisabled;
    return [
      { value: "header-left", label: LABELS.headerLeft, key: "hl" },
      { value: "header-center", label: LABELS.headerCenter, key: "hc" },
      { value: "header-right", label: LABELS.headerRight, key: "hr" },
    ].map((o) => ({
      ...o,
      isActive: pos === o.value,
      btnClass: disabled
        ? `${BTN_POS_BASE} ${BTN_POS_DISABLED}`
        : pos === o.value
          ? `${BTN_POS_BASE} ${BTN_POS_ACTIVE}`
          : `${BTN_POS_BASE} ${BTN_POS_IDLE}`,
    }));
  }

  get footerPositions() {
    const pos = this.position;
    const disabled = this.positionDisabled;
    return [
      { value: "footer-left", label: LABELS.footerLeft, key: "fl" },
      { value: "footer-center", label: LABELS.footerCenter, key: "fc" },
      { value: "footer-right", label: LABELS.footerRight, key: "fr" },
    ].map((o) => ({
      ...o,
      isActive: pos === o.value,
      btnClass: disabled
        ? `${BTN_POS_BASE} ${BTN_POS_DISABLED}`
        : pos === o.value
          ? `${BTN_POS_BASE} ${BTN_POS_ACTIVE}`
          : `${BTN_POS_BASE} ${BTN_POS_IDLE}`,
    }));
  }

  get formats() {
    const fmt = this.format;
    return [
      { value: "1", label: LABELS.fmtNumber, key: "n" },
      { value: "page-x", label: LABELS.fmtPageX, key: "px" },
      { value: "x-of-y", label: LABELS.fmtXofY, key: "xy" },
      { value: "page-x-of-y", label: LABELS.fmtPageXofY, key: "pxy" },
    ].map((o) => ({
      ...o,
      isActive: fmt === o.value,
      btnClass:
        fmt === o.value
          ? `${BTN_FMT_BASE} ${BTN_FMT_ACTIVE}`
          : `${BTN_FMT_BASE} ${BTN_FMT_IDLE}`,
    }));
  }

  get startFromValue() {
    return this.startFrom ?? 1;
  }

  // ===== Lifecycle =====

  connectedCallback() {
    loadStyle(this, docIntentStyles);
  }

  // ===== Event Handlers =====

  handleToggle(event) {
    this._fireChange({ enabled: event.detail.checked });
  }

  handlePositionClick(event) {
    if (this.positionDisabled) return;
    const value = event.currentTarget.dataset.value;
    if (value && value !== this.position) {
      this._fireChange({ position: value });
    }
  }

  handleFormatClick(event) {
    const value = event.currentTarget.dataset.value;
    if (value && value !== this.format) {
      this._fireChange({ format: value });
    }
  }

  handleStartFromChange(event) {
    const raw = parseInt(event.target.value, 10);
    const val = isNaN(raw) || raw < 1 ? 1 : raw;
    this._fireChange({ startFrom: val });
  }

  // ===== Private Helpers =====

  _fireChange(patch) {
    this.dispatchEvent(
      new CustomEvent("change", {
        detail: {
          enabled: this.enabled,
          position: this.position,
          format: this.format,
          startFrom: this.startFrom,
          ...patch,
        },
      }),
    );
  }
}