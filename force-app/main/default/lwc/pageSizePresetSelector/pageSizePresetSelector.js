import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const PRESETS = [
    {
        value: "letter",
        label: "Letter",
        dimensions: "8.5 × 11 in",
        width: "8.5",
        height: "11",
        unit: "in",
        aspectRatio: 8.5 / 11,
    },
    {
        value: "a4",
        label: "A4",
        dimensions: "8.27 × 11.69 in",
        width: "8.27",
        height: "11.69",
        unit: "in",
        aspectRatio: 8.27 / 11.69,
    },
    {
        value: "legal",
        label: "Legal",
        dimensions: "8.5 × 14 in",
        width: "8.5",
        height: "14",
        unit: "in",
        aspectRatio: 8.5 / 14,
    },
    {
        value: "custom",
        label: "Custom",
        dimensions: "Enter dimensions",
        width: null,
        height: null,
        unit: "in",
        aspectRatio: 8.5 / 11,
    },
];

const CARD_BASE = "flex flex-col items-center gap-[6px] px-[6px] py-2 border rounded-lg cursor-pointer text-center transition-[border-color,background,box-shadow] duration-[130ms]";
const CARD_ACTIVE = "border-[#1664f5] bg-[#eef3ff] shadow-[0_0_0_3px_rgba(22,100,245,0.12)]";
const CARD_IDLE = "bg-[#f7f6f2] border-black/10 hover:border-[#1664f5] hover:bg-[#f0f4ff]";
const THUMB_ACTIVE = "border-[1.5px] border-[#1664f5] rounded-[2px] bg-white";
const THUMB_IDLE = "border-[1.5px] border-[#a5a39e] rounded-[2px] bg-white";

export default class PageSizePresetSelector extends LightningElement {
    @api value = "letter";

    connectedCallback() {
        loadStyle(this, docIntentStyles);
    }

    get presets() {
        return PRESETS.map((p) => {
            const isActive = p.value === this.value;
            const thumbW = p.value === "legal" ? 20 : p.value === "a4" ? 21 : 22;
            const thumbH = p.value === "legal" ? 32 : p.value === "a4" ? 30 : 28;
            return {
                ...p,
                isActive,
                cardClass: `${CARD_BASE} ${isActive ? CARD_ACTIVE : CARD_IDLE}`,
                thumbClass: isActive ? THUMB_ACTIVE : THUMB_IDLE,
                thumbStyle: `width:${thumbW}px;height:${thumbH}px`,
            };
        });
    }

    handleCardClick(event) {
        const val = event.currentTarget.dataset.value;
        if (val === this.value) return;
        const preset = PRESETS.find((p) => p.value === val);
        this.dispatchEvent(new CustomEvent("change", {
            detail: { value: val, preset },
        }));
    }
}