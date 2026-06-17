import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const BTN_BASE = "flex flex-col items-center gap-[5px] flex-1 px-2 py-[10px] border rounded-lg bg-[#f7f6f2] cursor-pointer font-[inherit] transition-[border-color,background,box-shadow] duration-[130ms]";
const BTN_ACTIVE = "border-[#1664f5] !bg-[#eef3ff] shadow-[0_0_0_3px_rgba(22,100,245,0.12)] text-[#1664f5]";
const BTN_IDLE = "border-black/10 text-[#5f5e5b] hover:border-[#1664f5] hover:bg-[#f0f4ff] hover:text-[#1664f5]";

export default class OrientationToggle extends LightningElement {
    @api value = "portrait";

    connectedCallback() {
        loadStyle(this, docIntentStyles);
    }

    get isPortrait() {
        return this.value === "portrait";
    }

    get isLandscape() {
        return this.value === "landscape";
    }

    get portraitClass() {
        return `${BTN_BASE} ${this.isPortrait ? BTN_ACTIVE : BTN_IDLE}`;
    }

    get landscapeClass() {
        return `${BTN_BASE} ${this.isLandscape ? BTN_ACTIVE : BTN_IDLE}`;
    }

    handlePortrait() {
        if (this.isPortrait) return;
        this.dispatchEvent(new CustomEvent("change", { detail: { value: "portrait" } }));
    }

    handleLandscape() {
        if (this.isLandscape) return;
        this.dispatchEvent(new CustomEvent("change", { detail: { value: "landscape" } }));
    }
}