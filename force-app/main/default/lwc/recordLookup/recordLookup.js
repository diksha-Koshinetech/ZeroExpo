import { LightningElement, api, track } from "lwc";
import searchRecords from "@salesforce/apex/DocIntentMergeController.searchRecords";

export default class RecordLookup extends LightningElement {
  @api label = "Record";
  @api placeholder = "Type to search...";
  @api objectType = "Account";
  @api searchFields = [];
  @api customClass = "";

  @track searchResults = [];
  @track searchTerm = "";
  @track selectedRecordId = "";
  @track selectedLabel = "";
  @track isSearching = false;
  @track showDropdown = false;
  @track hasSearched = false;
  @track focusedIndex = -1;

  // Unique per-instance id so aria-controls works when multiple lookups exist on a page
  _listboxId = `lookup-listbox-${Math.random().toString(36).slice(2, 9)}`;

  debounceTimeout;
  _scrollTimer;

  get listboxId() {
    return this._listboxId;
  }

  get focusedOptionId() {
    if (this.focusedIndex >= 0 && this.searchResults[this.focusedIndex]) {
      return `option-${this.searchResults[this.focusedIndex].id}`;
    }
    return "";
  }

  get hasResults() {
    return this.searchResults.length > 0;
  }

  get hasSelection() {
    return !!this.selectedRecordId;
  }

  get searchResultsForDisplay() {
    return this.searchResults.map((r, i) => {
      const isFocused = i === this.focusedIndex;
      return {
        ...r,
        index: i,
        optionId: `option-${r.id}`,
        isFocused,
        // aria-selected=true marks the keyboard-active option per WAI-ARIA combobox pattern
        isSelected: isFocused,
        computedClass: isFocused
          ? "lookup-option lookup-option-focused"
          : "lookup-option",
      };
    });
  }

  handleSearchInput(event) {
    const searchValue = event.detail?.value ?? event.target?.value ?? "";
    this.searchTerm = searchValue;
    this.focusedIndex = -1;

    clearTimeout(this.debounceTimeout);

    if (!searchValue || searchValue.length < 2) {
      this.searchResults = [];
      this.showDropdown = false;
      this.hasSearched = false;
      return;
    }

    this.isSearching = true;
    this.showDropdown = true;

    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this.debounceTimeout = setTimeout(() => {
      this.performSearch(searchValue);
    }, 300);
  }

  handleFocus() {
    if (this.searchResults.length > 0) {
      this.showDropdown = true;
    }
  }

  handleKeyDown(event) {
    if (!this.showDropdown || !this.hasResults) return;
    const { key } = event;
    if (key === "ArrowDown") {
      event.preventDefault();
      this.focusedIndex =
        this.focusedIndex < this.searchResults.length - 1
          ? this.focusedIndex + 1
          : 0;
      this._scrollFocusedIntoView();
    } else if (key === "ArrowUp") {
      event.preventDefault();
      this.focusedIndex =
        this.focusedIndex > 0
          ? this.focusedIndex - 1
          : this.searchResults.length - 1;
      this._scrollFocusedIntoView();
    } else if (key === "Enter") {
      event.preventDefault();
      if (this.focusedIndex >= 0) {
        this._selectByIndex(this.focusedIndex);
      }
    } else if (key === "Escape") {
      this.showDropdown = false;
      this.focusedIndex = -1;
    }
  }

  _scrollFocusedIntoView() {
    clearTimeout(this._scrollTimer);
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this._scrollTimer = setTimeout(() => {
      const el = this.template.querySelector(
        `[data-index="${this.focusedIndex}"]`,
      );
      if (el) el.scrollIntoView({ block: "nearest" });
    }, 0);
  }

  _selectByIndex(index) {
    const selected = this.searchResults[index];
    if (!selected) return;
    this.selectedRecordId = selected.id;
    this.selectedLabel = selected.subtitle
      ? `${selected.label} • ${selected.subtitle}`
      : selected.label;
    this.searchTerm = "";
    this.searchResults = [];
    this.showDropdown = false;
    this.hasSearched = false;
    this.focusedIndex = -1;
    this.dispatchEvent(
      new CustomEvent("recordselect", {
        detail: { recordId: selected.id, objectType: this.objectType },
      }),
    );
  }

  async performSearch(searchValue) {
    if (!searchValue || searchValue.length < 2) {
      this.searchResults = [];
      this.isSearching = false;
      this.showDropdown = false;
      return;
    }

    try {
      const results = await searchRecords({
        objectApiName: this.objectType,
        searchTerm: searchValue,
        searchFields: this.searchFields,
      });

      this.searchResults = results.map((record) => ({
        id: record.id,
        label: record.label,
        subtitle: record.subtitle || "",
      }));
      this.hasSearched = true;
    } catch (error) {
      console.error("Search error:", error);
      this.searchResults = [];
      this.hasSearched = true;
    }

    this.focusedIndex = -1;
    this.isSearching = false;
    this.showDropdown = true;
  }

  handleOptionClick(event) {
    const recordId = event.currentTarget.dataset.recordId;
    const index = this.searchResults.findIndex((r) => r.id === recordId);
    if (index >= 0) {
      this._selectByIndex(index);
    }
  }

  handleOptionMouseEnter(event) {
    this.focusedIndex = parseInt(event.currentTarget.dataset.index, 10);
  }

  handleClearClick() {
    this.selectedRecordId = "";
    this.selectedLabel = "";
    this.searchTerm = "";
    this.searchResults = [];
    this.showDropdown = false;
    this.hasSearched = false;
    this.focusedIndex = -1;
    this.dispatchEvent(
      new CustomEvent("recordselect", {
        detail: { recordId: null, objectType: this.objectType },
      }),
    );
  }

  @api
  clearSelection() {
    this.selectedRecordId = "";
    this.selectedLabel = "";
    this.searchResults = [];
    this.searchTerm = "";
    this.showDropdown = false;
    this.hasSearched = false;
    this.focusedIndex = -1;
  }

  connectedCallback() {
    this._closeHandler = () => {
      this.showDropdown = false;
      this.focusedIndex = -1;
    };
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.addEventListener("click", this._closeHandler);
  }

  disconnectedCallback() {
    // eslint-disable-next-line @lwc/lwc/no-document-query
    document.removeEventListener("click", this._closeHandler);
    clearTimeout(this._scrollTimer);
  }

  renderedCallback() {
    const container = this.template.querySelector(".lookup-container");
    if (container && !container._listenerAdded) {
      container.addEventListener("click", (e) => {
        e.stopPropagation();
      });
      container._listenerAdded = true;
    }
  }
}