import { LightningElement, api } from "lwc";

export default class Select extends LightningElement {
  @api value = "";
  @api options = [];
  @api disabled = false;
  @api customClass = "";
  @api styleKey = "";
  @api styleValue = "";

  get computedClass() {
    return (
      this.customClass ||
      "w-full px-3 py-2 text-sm border border-gray-300 rounded focus:ring-2 focus:ring-blue-500 focus:border-blue-500"
    );
  }

  get optionsWithSelection() {
    if (!this.options) return [];
    return this.options.map((option) => ({
      ...option,
      selected: option.value === this.value,
    }));
  }

  // The browser's <select> ignores changes to the `selected` attribute on
  // <option> elements after initial render. Setting the DOM `value` property
  // imperatively on every render ensures the dropdown always reflects the
  // current value passed in from the parent, even when switching nodes.
  renderedCallback() {
    const selectEl = this.template.querySelector("select");
    const nextValue = this.value == null ? "" : String(this.value);
    if (selectEl && selectEl.value !== nextValue) {
      selectEl.value = nextValue;
    }
  }

  handleChange(event) {
    const selectedValue = event.target.value;

    this.dispatchEvent(
      new CustomEvent("change", {
        detail: {
          value: selectedValue,
          dataKey: this.styleKey,
        },
      }),
    );
  }
}