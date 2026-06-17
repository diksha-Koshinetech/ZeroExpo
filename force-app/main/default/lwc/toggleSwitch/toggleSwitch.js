import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

export default class ToggleSwitch extends LightningElement {
    @api checked = false;
    @api disabled = false;
    @api label = "";
    @api name = "";
    @api size = "default"; // "default" | "small"

    connectedCallback() {
        loadStyle(this, docIntentStyles);
    }

    get trackClass() {
        const sizes = {
            default: "h-6 w-11",
            small:   "h-[18px] w-8",
        };
        const size = sizes[this.size] || sizes.default;
        const base = `inline-flex ${size} shrink-0 cursor-pointer items-center rounded-full border-2 border-transparent outline-none transition-colors duration-200 focus-visible:ring-2 focus-visible:ring-[#1664f5] focus-visible:ring-offset-2 disabled:cursor-not-allowed disabled:opacity-50`;
        return this.checked ? `${base} bg-[#1664f5]` : `${base} bg-[#d4d2ce]`;
    }

    get knobClass() {
        // default: h-5 w-5 (20px) knob, inner 40×20px → translate-x-5
        // small:   h-[14px] w-[14px] knob, inner 28×14px → translate-x-[14px]
        const sizes = {
            default: { knob: "h-5 w-5",           translate: "translate-x-5" },
            small:   { knob: "h-[14px] w-[14px]", translate: "translate-x-[14px]" },
        };
        const { knob, translate } = sizes[this.size] || sizes.default;
        const base = `pointer-events-none block ${knob} rounded-full bg-white shadow-lg transition-transform duration-200`;
        return this.checked ? `${base} ${translate}` : `${base} translate-x-0`;
    }

    get isChecked() {
        return !!this.checked;
    }

    handleClick() {
        if (this.disabled) return;
        this.dispatchEvent(new CustomEvent("change", {
            detail: { checked: !this.checked },
        }));
    }
}