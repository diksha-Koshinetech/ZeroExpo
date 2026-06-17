import { LightningElement, api } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

const IN_TO_PX = 96;
const MAX_W = 220;
const MAX_H = 300;

function parseCss(val) {
    if (!val) return 0;
    const s = String(val).trim();
    const num = parseFloat(s);
    if (isNaN(num)) return 0;
    if (s.endsWith("mm")) return (num / 25.4) * IN_TO_PX;
    if (s.endsWith("cm")) return (num / 2.54) * IN_TO_PX;
    if (s.endsWith("pt")) return (num / 72) * IN_TO_PX;
    if (s.endsWith("px")) return num;
    return num * IN_TO_PX; // default: in
}

export default class PagePreview extends LightningElement {
    connectedCallback() {
        loadStyle(this, docIntentStyles);
    }

    @api width = "8.5in";
    @api height = "11in";
    @api marginTop = "1in";
    @api marginRight = "1in";
    @api marginBottom = "1in";
    @api marginLeft = "1in";

    @api numberingEnabled = false;
    @api numberingPosition = "footer-center";
    @api numberingFormat = "page-x-of-y";
    @api numberingStartFrom = 1;

    get _wPx() { return parseCss(this.width) || parseCss("8.5in"); }
    get _hPx() { return parseCss(this.height) || parseCss("11in"); }

    get scale() {
        const sw = MAX_W / this._wPx;
        const sh = MAX_H / this._hPx;
        return Math.min(sw, sh, 1);
    }

    get pageStyle() {
        const w = this._wPx * this.scale;
        const h = this._hPx * this.scale;
        return `width:${w}px;height:${h}px;position:relative;`;
    }

    get printableStyle() {
        const wPx = this._wPx;
        const hPx = this._hPx;
        const t = ((parseCss(this.marginTop)    / hPx) * 100).toFixed(3);
        const r = ((parseCss(this.marginRight)  / wPx) * 100).toFixed(3);
        const b = ((parseCss(this.marginBottom) / hPx) * 100).toFixed(3);
        const l = ((parseCss(this.marginLeft)   / wPx) * 100).toFixed(3);
        return `position:absolute;top:${t}%;right:${r}%;bottom:${b}%;left:${l}%;`;
    }

    get showNumberingMarker() {
        return this.numberingEnabled;
    }

    get numberingMarkerText() {
        const n = this.numberingStartFrom || 1;
        switch (this.numberingFormat) {
            case "1":           return String(n);
            case "page-x":      return `Page ${n}`;
            case "x-of-y":      return `${n} / N`;
            case "page-x-of-y": return `Page ${n} of N`;
            default:            return String(n);
        }
    }

    get numberingMarkerClass() {
        const classMap = {
            "header-left":   "flex w-full h-full items-start justify-start",
            "header-center": "flex w-full h-full items-start justify-center",
            "header-right":  "flex w-full h-full items-start justify-end",
            "footer-left":   "flex w-full h-full items-end justify-start",
            "footer-center": "flex w-full h-full items-end justify-center",
            "footer-right":  "flex w-full h-full items-end justify-end",
        };
        return classMap[this.numberingPosition] || classMap["footer-center"];
    }

    get effectiveLabel() {
        const w = this.width || "?";
        const h = this.height || "?";
        return `${w} × ${h}`;
    }
}