import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const UNIT_OPTIONS = [
    { label: "in", value: "in" },
    { label: "mm", value: "mm" },
    { label: "pt", value: "pt" },
    { label: "cm", value: "cm" },
    { label: "px", value: "px" },
];

const CSS_DIMENSION_RE = /^\d*\.?\d+$/;

export default class LengthInput extends LightningElement {
    @api label = "";
    @api name = "";
    @api numericValue = "";
    @api unit = "in";
    @api disabled = false;
    @api error = "";

    connectedCallback() {
        loadStyle(this, docIntentStyles);
    }

    get unitOptions() {
        return UNIT_OPTIONS.map((o) => ({ ...o, selected: o.value === this.unit }));
    }

    get inputClass() {
        const base = "flex-1 min-w-0 border rounded-md bg-[#f7f6f2] text-[#18181a] text-xs px-2 py-[5px] min-h-[28px] outline-none transition-[border-color,box-shadow,background] duration-[130ms] focus:bg-white disabled:opacity-55 disabled:cursor-not-allowed";
        return this.error
            ? `${base} border-red-500 focus:border-red-500 focus:shadow-[0_0_0_3px_rgba(220,38,38,0.1)]`
            : `${base} border-black/[0.12] focus:border-[#1664f5] focus:shadow-[0_0_0_3px_rgba(22,100,245,0.1)]`;
    }

    get hasError() {
        return !!this.error;
    }

    handleNumericInput(event) {
        const raw = event.target.value;
        const isValid = raw === "" || CSS_DIMENSION_RE.test(raw);
        this.dispatchEvent(new CustomEvent("change", {
            detail: {
                numericValue: raw,
                unit: this.unit,
                cssValue: raw ? `${raw}${this.unit}` : "",
                valid: isValid,
                name: this.name,
            },
        }));
    }

    handleUnitChange(event) {
        const selectedUnit = event.target.value;
        const isValid = this.numericValue === "" || CSS_DIMENSION_RE.test(String(this.numericValue));
        this.dispatchEvent(new CustomEvent("change", {
            detail: {
                numericValue: this.numericValue,
                unit: selectedUnit,
                cssValue: this.numericValue ? `${this.numericValue}${selectedUnit}` : "",
                valid: isValid,
                name: this.name,
            },
        }));
    }
}