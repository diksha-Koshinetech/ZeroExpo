import { LightningElement, api } from "lwc";
import { debounce } from "c/editorUtils";

export default class MergeFiledsPanel extends LightningElement {
  @api searchTerm = "";
  @api selectedObject = "all";
  @api mergeObjectOptions = [];
  @api mergeFieldGroupsForDisplay = [];
  @api hasMergeFieldsForDisplay = false;

  // Debounce: dispatch searchinput 250ms after user stops typing
  _debouncedSearch = debounce((value) => {
    this.dispatchEvent(
      new CustomEvent("searchinput", {
        detail: { value },
      }),
    );
  }, 250);

  handleSearchInput(event) {
    this._debouncedSearch(event.detail?.value ?? event.target.value ?? "");
  }

  handleObjectChange(event) {
    this.dispatchEvent(
      new CustomEvent("objectchange", {
        detail: { value: event.detail?.value || event.target.value || "all" },
      }),
    );
  }

  handleMergeFieldDragStart(event) {
    const token = event.currentTarget.dataset.token;
    if (!token) {
      return;
    }

    event.dataTransfer.effectAllowed = "copy";
    event.dataTransfer.setData("text/plain", token);

    this.dispatchEvent(
      new CustomEvent("mergefielddragstart", {
        detail: { token },
      }),
    );
  }

  handleMergeFieldDragEnd() {
    this.dispatchEvent(
      new CustomEvent("mergefielddragend", {
      }),
    );
  }
}