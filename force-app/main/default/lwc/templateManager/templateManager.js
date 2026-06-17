import { LightningElement, api, track } from "lwc";

export default class TemplateManager extends LightningElement {
  @api templates = [];
  @api deactivatingTemplateId = null;

  @track searchTerm = "";
  @track filterObject = "";

  @track showSaveModal = false;
  @track templateName = "";
  @track templateDescription = "";
  @track editingTemplateId = null;

  // Versions modal state
  @track showVersionsModal = false;
  @track versionsModalTemplateId = null;
  @track versionsModalTemplateName = "";
  @track versionsForModal = [];
  @track isLoadingVersions = false;

  // Duplicate version picker state
  @track showDuplicateModal = false;
  @track duplicateModalTemplateName = "";
  @track duplicateModalTemplateId = null;
  @track versionsForDuplicate = [];
  @track isLoadingDuplicateVersions = false;
  // Duplicate step 2 — key input
  @track duplicateStep = 1; // 1 = version picker, 2 = key input
  @track duplicateSelectedVersionId = null;
  @track duplicateSelectedVersionName = "";
  @track duplicateNewKey = "";

  get hasTemplates() {
    return this.templates && this.templates.length > 0;
  }

  get filteredTemplates() {
    const term = (this.searchTerm || "").trim().toLowerCase();
    const obj = (this.filterObject || "").trim().toLowerCase();
    return (this.templates || [])
      .filter((t) => {
        const matchesSearch = !term ||
          (t.name || "").toLowerCase().includes(term) ||
          (t.description || "").toLowerCase().includes(term);
        const matchesObject = !obj ||
          (t.primaryObjectLabel || "").toLowerCase() === obj;
        return matchesSearch && matchesObject;
      })
      .map((t) => ({
        ...t,
        recordScopeClass: t.recordScope === "Multiple"
          ? "inline-block px-2 py-0.5 text-[0.72rem] font-semibold rounded-full bg-emerald-100 text-emerald-800"
          : "inline-block px-2 py-0.5 text-[0.72rem] font-semibold rounded-full bg-blue-100 text-blue-700",
        isActiveTemplate: t.isActive !== false,
        isDeactivating: t.id === this.deactivatingTemplateId,
      }));
  }

  get hasFilteredTemplates() {
    return this.filteredTemplates.length > 0;
  }

  get objectFilterLabel() {
    if (!this.filterObject) return "All Objects";
    const match = this.objectFilterOptions.find((o) => o.value === this.filterObject);
    return match ? match.label : "All Objects";
  }

  get objectFilterOptions() {
    const seen = new Set();
    const options = [];
    (this.templates || [])
      .map((t) => (t.primaryObjectLabel || "").trim())
      .filter((label) => {
        if (!label || seen.has(label)) return false;
        seen.add(label);
        return true;
      })
      .sort()
      .forEach((label) => options.push({ label, value: label.toLowerCase() }));
    return options;
  }

  handleSearchChange(event) {
    this.searchTerm = event.detail?.value ?? event.target?.value ?? "";
  }

  handleObjectFilterChange(event) {
    this.filterObject = event.detail?.value ?? event.target?.value ?? "";
  }

  get hasVersionsForModal() {
    return this.versionsForModal && this.versionsForModal.length > 0;
  }

  get hasVersionsForDuplicate() {
    return this.versionsForDuplicate && this.versionsForDuplicate.length > 0;
  }

  get isDuplicateStep1() {
    return this.duplicateStep === 1;
  }

  get isDuplicateStep2() {
    return this.duplicateStep === 2;
  }

  handleCreateNewTemplate() {
    this.dispatchEvent(new CustomEvent("createnew"));
  }

  handleLoadTemplate(event) {
    const templateId = event.currentTarget.dataset.id;
    this.dispatchEvent(
      new CustomEvent("load", {
        detail: { templateId },
      }),
    );
  }

  handleEditTemplate(event) {
    const templateId = event.currentTarget.dataset.id;
    this.dispatchEvent(
      new CustomEvent("edit", {
        detail: { templateId },
      }),
    );
  }

  async handleDuplicateTemplate(event) {
    const templateId = event.currentTarget.dataset.id;
    const template = (this.templates || []).find((t) => t.id === templateId);

    this.duplicateModalTemplateId = templateId;
    this.duplicateModalTemplateName = template?.name || "";
    this.versionsForDuplicate = [];
    this.isLoadingDuplicateVersions = true;
    this.showDuplicateModal = true;

    this.dispatchEvent(
      new CustomEvent("loadversionforduplicate", {
        detail: {
          templateId,
          templateRecordId: template?.templateRecordId,
        },
      }),
    );
  }

  @api
  setVersionsForDuplicate(versions) {
    this.versionsForDuplicate = (versions || []).map((v) => ({
      versionId: v.versionId,
      name: v.name,
      isActive: v.isActive,
    }));
    this.isLoadingDuplicateVersions = false;
  }

  handleDuplicateVersionSelect(event) {
    const versionId = event.currentTarget.dataset.versionId;
    const ver = this.versionsForDuplicate.find((v) => v.versionId === versionId);
    this.duplicateSelectedVersionId = versionId;
    this.duplicateSelectedVersionName = ver?.name || versionId;
    this.duplicateNewKey = `${this.duplicateModalTemplateId}_copy`;
    this.duplicateStep = 2;
  }

  handleDuplicateKeyChange(event) {
    this.duplicateNewKey = event.target.value;
  }

  handleDuplicateBackToVersions() {
    this.duplicateStep = 1;
    this.duplicateSelectedVersionId = null;
    this.duplicateSelectedVersionName = "";
    this.duplicateNewKey = "";
  }

  handleConfirmDuplicate() {
    const key = (this.duplicateNewKey || "").trim();
    if (!key) {
      return;
    }
    this.showDuplicateModal = false;
    this.duplicateStep = 1;
    this.dispatchEvent(
      new CustomEvent("duplicate", {
        detail: {
          templateId: this.duplicateModalTemplateId,
          versionId: this.duplicateSelectedVersionId,
          key,
        },
      }),
    );
    this.duplicateSelectedVersionId = null;
    this.duplicateSelectedVersionName = "";
    this.duplicateNewKey = "";
  }

  handleCloseDuplicateModal() {
    this.showDuplicateModal = false;
    this.duplicateStep = 1;
    this.duplicateSelectedVersionId = null;
    this.duplicateSelectedVersionName = "";
    this.duplicateNewKey = "";
  }

  handleDuplicateModalClick(event) {
    event.stopPropagation();
  }

  handleDeactivateTemplate(event) {
    const templateId = event.currentTarget.dataset.id;
    this.dispatchEvent(
      new CustomEvent("deactivate", {
        detail: { templateId },
      }),
    );
  }


  async handleVersionsClick(event) {
    const templateId = event.currentTarget.dataset.id;
    const template = (this.templates || []).find((t) => t.id === templateId);

    this.versionsModalTemplateId = templateId;
    this.versionsModalTemplateName = template?.name || "";
    this.versionsForModal = [];
    this.isLoadingVersions = true;
    this.showVersionsModal = true;

    this.dispatchEvent(
      new CustomEvent("loadversions", {
        detail: {
          templateId,
          templateRecordId: template?.templateRecordId,
        },
      }),
    );
  }

  @api
  setVersionsForModal(versions) {
    this.versionsForModal = (versions || []).map((v) => ({
      versionId: v.versionId,
      name: v.name,
      isActive: v.isActive,
      deleteButtonVariant: v.isActive ? "secondary" : "ghost",
      deleteButtonTitle: v.isActive
        ? "Cannot delete the active version — activate another first"
        : "Delete this version",
    }));
    this.isLoadingVersions = false;
  }

  handleDeleteVersionClick(event) {
    const versionId = event.currentTarget?.dataset?.versionId;
    const isActive = event.currentTarget?.dataset?.isActive === "true";

    if (isActive) {
      return;
    }

    if (!versionId) {
      return;
    }

    this.dispatchEvent(
      new CustomEvent("deleteversion", {
        detail: {
          versionId,
          templateId: this.versionsModalTemplateId,
        },
      }),
    );
  }

  @api
  removeVersionFromModal(versionId) {
    this.versionsForModal = this.versionsForModal.filter(
      (v) => v.versionId !== versionId,
    );
  }

  handleCloseVersionsModal(event) {
    if (event.target === event.currentTarget) {
      this.showVersionsModal = false;
    }
  }

  handleVersionsModalClick(event) {
    event.stopPropagation();
  }


  @api
  showSaveTemplateModal(currentName = "", currentDescription = "") {
    this.templateName = currentName;
    this.templateDescription = currentDescription;
    this.showSaveModal = true;
  }

  handleCloseSaveModal(event) {
    if (event.target === event.currentTarget) {
      this.showSaveModal = false;
      this.templateName = "";
      this.templateDescription = "";
    }
  }

  handleModalClick(event) {
    event.stopPropagation();
  }

  handleTemplateNameChange(event) {
    this.templateName = event.target.value;
  }

  handleTemplateDescriptionChange(event) {
    this.templateDescription = event.target.value;
  }

  handleConfirmSave() {
    /* eslint-disable no-alert */
    if (!this.templateName.trim()) {
      window.alert("Please enter a template name");
      return;
    }
    /* eslint-enable no-alert */

    this.dispatchEvent(
      new CustomEvent("save", {
        detail: {
          name: this.templateName.trim(),
          description: this.templateDescription.trim(),
        },
      }),
    );

    this.showSaveModal = false;
    this.templateName = "";
    this.templateDescription = "";
  }
}