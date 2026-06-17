import { LightningElement, api } from "lwc";
import getAvailableObjects from "@salesforce/apex/DocIntentMetadataService.getAvailableObjects";

export default class SaveTemplateModal extends LightningElement {
  // ===== Public API =====

  @api defaultName = "";
  @api defaultKey = "";
  @api defaultDescription = "";
  @api defaultCategory = "";
  @api categoryOptions = [];

  // ===== State =====

  _isOpen = false;
  disableUpdateCurrent = false;
  disableUpdateCurrentReason = "(Disabled for active version)";

  templateName = "";
  templateKey = "";
  category = "";
  description = "";
  primaryObject = "";
  recordScope = "Single";
  primaryObjectInputValue = "";
  objectOptions = [];
  showPrimaryObjectSuggestions = false;
  isExistingTemplate = false;
  selectedVersionOption = "update";
  isKeyManuallyEdited = false;

  // ===== Getters & Setters =====

  get isUpdateVersion() {
    return this.selectedVersionOption === "update";
  }

  get isCloneVersion() {
    return this.selectedVersionOption === "clone";
  }

  get isUpdateOptionDisabled() {
    return !!this.disableUpdateCurrent;
  }

  get updateOptionDisabledReason() {
    return this.disableUpdateCurrentReason || "(Disabled for active version)";
  }

  get isTemplateMetadataLocked() {
    return !!this.isExistingTemplate;
  }

  get filteredPrimaryObjectOptions() {
    const options = this.objectOptions || [];
    const term = (this.primaryObjectInputValue || "").trim().toLowerCase();

    if (!term) {
      return options.slice(0, 25);
    }

    return options
      .filter((opt) => {
        const label = (opt.label || "").toLowerCase();
        const value = (opt.value || "").toLowerCase();
        return label.includes(term) || value.includes(term);
      })
      .slice(0, 25);
  }

  get hasPrimaryObjectSuggestions() {
    return this.filteredPrimaryObjectOptions.length > 0;
  }

  get isOpen() {
    return this._isOpen;
  }

  get isInvalid() {
    return (
      !this.templateName ||
      !this.templateKey ||
      !this.category ||
      !this.primaryObject
    );
  }

  get recordScopeOptions() {
    return [
      { label: "Single", value: "Single" },
      { label: "Multiple", value: "Multiple" },
    ];
  }

  get normalizedCategoryOptions() {
    const options = Array.isArray(this.categoryOptions)
      ? this.categoryOptions.filter((opt) => opt && opt.value)
      : [];

    return [{ label: "Select category", value: "" }, ...options];
  }

  // ===== Lifecycle =====

  connectedCallback() {
    this.templateName = this.defaultName;
    this.templateKey = this.defaultKey;
    this.category = this.defaultCategory;
    this.description = this.defaultDescription;
    this.loadObjects();
  }

  // ===== Event Handlers =====

  handleNameChange(event) {
    this.templateName = event.target.value;
    if (!this.isKeyManuallyEdited && !this.isExistingTemplate) {
      this.templateKey = this.buildAutoTemplateKey();
    }
  }

  handleKeyChange(event) {
    this.templateKey = event.target.value;
    this.isKeyManuallyEdited = true;
  }

  handleDescriptionChange(event) {
    this.description = event.target.value;
  }

  handleRecordScopeChange(event) {
    this.recordScope = event.detail?.value ?? event.target?.value ?? "Single";
  }

  handleCategoryChange(event) {
    this.category = event.detail?.value ?? event.target?.value ?? "";
    if (!this.isKeyManuallyEdited && !this.isExistingTemplate) {
      this.templateKey = this.buildAutoTemplateKey();
    }
  }

  handlePrimaryObjectInput(event) {
    if (this.isTemplateMetadataLocked) {
      return;
    }
    this.primaryObjectInputValue = event.target.value || "";
    this.showPrimaryObjectSuggestions = true;

    // Prevent browser native autocomplete dropdown from interfering with
    // the custom suggestion panel.
    event.target.setAttribute("autocomplete", "new-password");

    const exactMatch = this.findPrimaryObjectMatch(
      this.primaryObjectInputValue,
    );
    this.primaryObject = exactMatch ? exactMatch.value : "";
  }

  handlePrimaryObjectFocus() {
    if (this.isTemplateMetadataLocked) {
      return;
    }
    this.showPrimaryObjectSuggestions = true;
  }

  handlePrimaryObjectBlur() {
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    setTimeout(() => {
      this.showPrimaryObjectSuggestions = false;

      const exactMatch = this.findPrimaryObjectMatch(
        this.primaryObjectInputValue,
      );
      if (exactMatch) {
        this.primaryObject = exactMatch.value;
        this.primaryObjectInputValue = exactMatch.label;
        return;
      }

      // Keep input text visible, but require a valid selection to enable save.
      this.primaryObject = "";
    }, 150);
  }

  handlePrimaryObjectSuggestionSelect(event) {
    if (this.isTemplateMetadataLocked) {
      return;
    }
    const value = event.currentTarget.dataset.value || "";
    const label = event.currentTarget.dataset.label || value;

    this.primaryObject = value;
    this.primaryObjectInputValue = label;
    this.showPrimaryObjectSuggestions = false;
  }

  handleVersionOptionChange(event) {
    const selected = event.detail?.value || event.target?.value || "update";
    if (selected === "update" && this.isUpdateOptionDisabled) {
      return;
    }
    this.selectedVersionOption = selected;
  }

  handleSave() {
    if (this.isInvalid) {
      return;
    }

    this.dispatchEvent(
      new CustomEvent("save", {
        detail: this.buildSaveDetail("save"),
      }),
    );

    this.close();
  }

  handleSaveAndActivate() {
    if (this.isInvalid) {
      return;
    }

    if (!this.isExistingTemplate) {
      return;
    }

    this.dispatchEvent(
      new CustomEvent("save", {
        detail: this.buildSaveDetail("save_and_activate"),
      }),
    );

    this.close();
  }

  handleCancel() {
    this.dispatchEvent(new CustomEvent("cancel"));
    this.close();
  }

  // ===== Public Methods =====

  @api
  open(
    name = "",
    key = "",
    description = "",
    isExisting = false,
    primaryObject = "",
    disableUpdateCurrent = false,
    recordScope = "Single",
    disableUpdateCurrentReason = "(Disabled for active version)",
  ) {
    this.templateName = name;
    this.templateKey = key;
    this.category = this.defaultCategory;
    this.description = description;
    this.primaryObject = primaryObject;
    this.recordScope = recordScope || "Single";
    this.syncPrimaryObjectInputFromValue();
    this.isExistingTemplate = isExisting;
    this.disableUpdateCurrent = !!disableUpdateCurrent;
    this.disableUpdateCurrentReason =
      disableUpdateCurrentReason || "(Disabled for active version)";
    this.selectedVersionOption = this.isExistingTemplate
      ? this.isUpdateOptionDisabled
        ? "clone"
        : "update"
      : "clone";
    this.isKeyManuallyEdited = isExisting || !!key;
    this.showPrimaryObjectSuggestions = false;
    this._isOpen = true;
  }

  @api
  close() {
    this.showPrimaryObjectSuggestions = false;
    this._isOpen = false;
  }

  // ===== Private Helpers =====

  async loadObjects() {
    try {
      const objects = await getAvailableObjects();
      this.objectOptions = (objects || []).map((obj) => ({
        label: obj.label,
        value: obj.apiName,
      }));
      this.syncPrimaryObjectInputFromValue();
    } catch (error) {
      this.objectOptions = [];
      // eslint-disable-next-line no-console
      console.error("Error loading objects for save template modal:", error);
    }
  }

  buildAutoTemplateKey() {
    const sanitize = (value) =>
      (value || "")
        .replace(/[^a-zA-Z0-9\s_]/g, "")
        .trim()
        .replace(/\s+/g, "_");

    const namePart = sanitize(this.templateName);
    const categoryPart = sanitize(this.category);

    if (!namePart && !categoryPart) {
      return "";
    }
    if (!categoryPart) {
      return namePart;
    }
    if (!namePart) {
      return categoryPart;
    }
    return `${namePart}_${categoryPart}`;
  }

  findPrimaryObjectMatch(inputValue) {
    const normalized = (inputValue || "").trim().toLowerCase();
    if (!normalized) {
      return null;
    }

    return (
      (this.objectOptions || []).find(
        (opt) =>
          (opt.label || "").toLowerCase() === normalized ||
          (opt.value || "").toLowerCase() === normalized,
      ) || null
    );
  }

  syncPrimaryObjectInputFromValue() {
    if (!this.primaryObject) {
      this.primaryObjectInputValue = "";
      return;
    }

    const match = (this.objectOptions || []).find(
      (opt) => opt.value === this.primaryObject,
    );
    this.primaryObjectInputValue = match ? match.label : this.primaryObject;
  }

  buildSaveDetail(saveAction) {
    return {
      name: this.templateName,
      key: this.templateKey,
      category: this.category,
      description: this.description,
      primaryObject: this.primaryObject,
      recordScope: this.recordScope,
      versionOption: this.selectedVersionOption,
      saveAction,
    };
  }
}