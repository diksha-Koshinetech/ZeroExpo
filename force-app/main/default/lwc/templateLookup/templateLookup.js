import { LightningElement, api, track } from "lwc";
import { debounce } from "c/editorUtils";

export default class TemplateLookup extends LightningElement {
  @api placeholder = "Search templates...";
  @api templates = [];

  _value = "";

  @api
  get value() {
    return this._value;
  }

  set value(newValue) {
    const nextValue = newValue || "";
    this._value = nextValue;
    this.internalValue = nextValue;
    if (!nextValue) {
      this.searchTerm = "";
    }
  }

  @track searchTerm = "";
  @track showDropdown = false;
  @track internalValue = "";
  @track focusedIndex = -1;

  // Debounce: filter templates 200ms after user stops typing
  _debouncedFilter = debounce((value) => {
    this.searchTerm = value;
    this.showDropdown = true;
  }, 200);

  connectedCallback() {
    this.internalValue = this.value;
  }

  get hasSelection() {
    return !!this.internalValue;
  }

  get displayValue() {
    if (this.internalValue) {
      const selected = this.templates.find(
        (t) => t.value === this.internalValue,
      );
      return selected ? selected.label : "";
    }
    return this.searchTerm;
  }

  get filteredTemplates() {
    const base = this.searchTerm
      ? this.templates.filter((t) =>
          t.label.toLowerCase().includes(this.searchTerm.toLowerCase()),
        )
      : this.templates;
    return base.map((t, i) => ({
      ...t,
      optionId: `tpl-opt-${i}`,
      isFocused: i === this.focusedIndex,
    }));
  }

  get hasResults() {
    return this.filteredTemplates.length > 0;
  }

  get ariaExpanded() {
    return String(this.showDropdown);
  }

  get activeDescendantId() {
    return this.focusedIndex >= 0 ? `tpl-opt-${this.focusedIndex}` : "";
  }

  handleSearchInput(event) {
    const nextValue = event.target.value ?? "";
    this.internalValue = "";
    this.focusedIndex = -1;
    this._debouncedFilter(nextValue);
  }

  handleFocus() {
    this.showDropdown = true;
  }

  handleBlur() {
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.showDropdown = false;
      this.focusedIndex = -1;
      if (!this.internalValue) {
        this.searchTerm = "";
        this._clearInputEl();
      }
    }, 200);
  }

  handleKeyDown(event) {
    if (!this.showDropdown) {
      if (event.key === "ArrowDown") {
        this.showDropdown = true;
      }
      return;
    }
    const items = this.filteredTemplates;
    if (event.key === "ArrowDown") {
      event.preventDefault();
      this.focusedIndex = Math.min(this.focusedIndex + 1, items.length - 1);
    } else if (event.key === "ArrowUp") {
      event.preventDefault();
      this.focusedIndex = Math.max(this.focusedIndex - 1, -1);
    } else if (event.key === "Enter") {
      event.preventDefault();
      if (this.focusedIndex >= 0 && items[this.focusedIndex]) {
        this._selectTemplate(items[this.focusedIndex]);
      }
    } else if (event.key === "Escape") {
      this.showDropdown = false;
      this.focusedIndex = -1;
    }
  }

  _selectTemplate(template) {
    this._value = template.value;
    this.internalValue = template.value;
    this.searchTerm = "";
    this.focusedIndex = -1;
    this.showDropdown = false;
    this._clearInputEl();
    this.dispatchEvent(
      new CustomEvent("change", { detail: { value: template.value } }),
    );
  }

  _clearInputEl() {
    if (this.refs.searchInput) this.refs.searchInput.value = "";
  }

  handleSelect(event) {
    const selectedValue = event.currentTarget.dataset.value;
    const selected = this.templates.find((t) => t.value === selectedValue);
    if (selected) {
      this._selectTemplate(selected);
    }
  }

  handleClearRequest(event) {
    event.preventDefault();
    event.stopPropagation();
    this.showDropdown = false;

    this.dispatchEvent(
      new CustomEvent("clearrequest", {
        detail: {
          value: this.internalValue,
        },
      }),
    );
  }

  @api
  clearSelection() {
    this._value = "";
    this.internalValue = "";
    this.searchTerm = "";
    this.focusedIndex = -1;
    this.showDropdown = false;
    this._clearInputEl();
  }
}