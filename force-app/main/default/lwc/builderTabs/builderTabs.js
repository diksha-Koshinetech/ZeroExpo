import { LightningElement, api } from "lwc";

const VALID_VARIANTS = ["subnav", "panel"];

export default class BuilderTabs extends LightningElement {
    @api items = [];
    @api value = "";
    @api ariaLabel = "Tabs";

    @api
    get variant() { return this._variant; }
    set variant(v) {
        this._variant = VALID_VARIANTS.includes(v) ? v : "subnav";
    }
    _variant = "subnav";

    get containerClass() {
        return `tabs tabs--${this._variant}`;
    }

    get tabsForDisplay() {
        return (Array.isArray(this.items) ? this.items : [])
            .filter(item => item && item.value)
            .map(item => {
                const isActive = String(item.value) === String(this.value);
                return {
                    label: item.label || item.value,
                    value: item.value,
                    isActive,
                    isActiveString: isActive ? "true" : "false",
                    tabClass: `tab tab--${this._variant}${isActive ? " tab--active" : ""}`
                };
            });
    }

    handleTabClick(event) {
        const value = event.currentTarget.dataset.value;
        if (!value || String(value) === String(this.value)) return;
        this.dispatchEvent(new CustomEvent("change", {
            detail: { value },
        }));
    }
}