import { LightningElement, api, track } from "lwc";

const MAX_CONDITIONS = 10;

// ===== Modes =====
const MODE_SELECT = "select"; // choose: use existing | create new | clone & edit
const MODE_USE_EXISTING = "use_existing"; // read-only — pick from dropdown
const MODE_CREATE = "create"; // write brand-new condition
const MODE_CLONE = "clone"; // clone an existing, then edit
const MODE_EDIT = "edit"; // edit an existing condition in place

// ===== Static option lists =====
const CONDITION_TYPE_OPTIONS = [
  { label: "All Conditions Are Met (AND)", value: "AND" },
  { label: "Any Condition Is Met (OR)", value: "OR" },
  { label: "Custom Condition Logic Is Met", value: "CUSTOM" },
];

const OPERATOR_OPTIONS = [
  { label: "Equals", value: "=" },
  { label: "Not Equals", value: "!=" },
  { label: "Greater Than", value: ">" },
  { label: "Less Than", value: "<" },
  { label: "Greater Than or Equal", value: ">=" },
  { label: "Less Than or Equal", value: "<=" },
  { label: "Contains", value: "contains" },
  { label: "Not Contains", value: "not contains" },
  { label: "In", value: "in" },
  { label: "Not In", value: "not in" },
  { label: "Is Null", value: "is null" },
  { label: "Is Not Null", value: "is not null" },
];

const TEXT_OPERATOR_OPTIONS = OPERATOR_OPTIONS.filter((o) =>
  [
    "=",
    "!=",
    "contains",
    "not contains",
    "in",
    "not in",
    "is null",
    "is not null",
  ].includes(o.value),
);
const NUMBER_OPERATOR_OPTIONS = OPERATOR_OPTIONS.filter((o) =>
  [
    "=",
    "!=",
    ">",
    "<",
    ">=",
    "<=",
    "in",
    "not in",
    "is null",
    "is not null",
  ].includes(o.value),
);
const BOOLEAN_OPERATOR_OPTIONS = OPERATOR_OPTIONS.filter((o) =>
  ["=", "!=", "is null", "is not null"].includes(o.value),
);

const MODE_OPTIONS = [
  { label: "Use Existing Condition", value: MODE_USE_EXISTING },
  { label: "Create New Condition", value: MODE_CREATE },
  { label: "Clone", value: MODE_CLONE },
];

// ===== Helpers =====
function clone(v) {
  return JSON.parse(JSON.stringify(v));
}

function makeCondition() {
  return { field: "", operator: "=", value: "" };
}

export default class VisibilityPanel extends LightningElement {
  // ===== Public API =====
  @api node;
  @api availableMergeTokens = [];
  @api globalConditions = [];
  @api conditionUsageCounts = {};

  // ===== State =====
  @track isModalOpen = false;
  modalZIndex = 9000;
  @track modalMode = MODE_SELECT;

  // Used by MODE_USE_EXISTING
  @track selectedExistingId = "";

  // Used by MODE_CLONE — tracks which condition was chosen in the "Clone From" dropdown
  @track selectedCloneSourceId = "";

  // Used by MODE_CREATE and MODE_CLONE (the editable draft)
  @track editorModel = null;

  // Inverse visibility — when true, condition=true hides the element
  @track inverseVisibility = false;

  // Multi-use warning — shown when editing a condition used in >1 place
  @track showMultiUseWarning = false;

  // Clone name step — shown inside conflict modal when user picks "Clone & Edit"
  @track showCloneNameStep = false;
  @track cloneLabel = "";

  // ===== Getters & Setters =====

  get _attachedConditionId() {
    return this.node?.visibility?.conditionId || null;
  }

  get hasVisibility() {
    return !!this._attachedConditionId;
  }

  get _attachedCondition() {
    if (!this._attachedConditionId) return null;
    return (
      (Array.isArray(this.globalConditions) ? this.globalConditions : []).find(
        (c) => c.id === this._attachedConditionId,
      ) || null
    );
  }

  get visibilityLabel() {
    return (
      this._attachedCondition?.label ||
      this._attachedConditionId ||
      "Visibility Condition"
    );
  }

  get visibilitySummary() {
    return this._buildSummary(this._attachedCondition);
  }

  get selectedExistingConditionSummary() {
    return this._buildSummary(this.selectedExistingCondition);
  }

  // Modal getters

  get isModeSelect() {
    return this.modalMode === MODE_SELECT;
  }
  get isModeUseExisting() {
    return this.modalMode === MODE_USE_EXISTING;
  }
  get isModeCreate() {
    return this.modalMode === MODE_CREATE;
  }
  get isModeClone() {
    return this.modalMode === MODE_CLONE;
  }
  get isModeEdit() {
    return this.modalMode === MODE_EDIT;
  }
  get isEditorMode() {
    return this.isModeCreate || this.isModeClone || this.isModeEdit;
  }

  get modeOptions() {
    return MODE_OPTIONS;
  }

  get existingConditionOptions() {
    const base = [{ label: "-- Select a condition --", value: "" }];
    if (!Array.isArray(this.globalConditions)) return base;
    return [
      ...base,
      ...this.globalConditions.map((c) => ({
        label: c.label || c.id,
        value: c.id,
      })),
    ];
  }

  get hasExistingConditions() {
    return (
      Array.isArray(this.globalConditions) && this.globalConditions.length > 0
    );
  }

  get noExistingConditions() {
    return !this.hasExistingConditions;
  }

  get selectedExistingCondition() {
    if (!this.selectedExistingId) return null;
    return (
      (this.globalConditions || []).find(
        (c) => c.id === this.selectedExistingId,
      ) || null
    );
  }

  get existingConditionDropdownLabel() {
    if (!this.selectedExistingId) return "-- Select a condition --";
    const found = (this.globalConditions || []).find(
      (c) => c.id === this.selectedExistingId,
    );
    return found ? found.label || found.id : "-- Select a condition --";
  }

  get cloneSourceDropdownLabel() {
    if (!this.selectedCloneSourceId) return "-- Select a condition --";
    const found = (this.globalConditions || []).find(
      (c) => c.id === this.selectedCloneSourceId,
    );
    return found ? found.label || found.id : "-- Select a condition --";
  }

  get conditionTypeDropdownLabel() {
    const type = this.editorModel?.type || "AND";
    const opt = CONDITION_TYPE_OPTIONS.find((o) => o.value === type);
    return opt ? opt.label : "All Conditions Are Met (AND)";
  }

  // Editor getters

  get conditionTypeOptions() {
    return CONDITION_TYPE_OPTIONS;
  }

  get isCustomConditionType() {
    return this.editorModel?.type === "CUSTOM";
  }

  get fieldOptions() {
    const opts = [{ label: "Select Field...", value: "", type: null }];
    const tokens = Array.isArray(this.availableMergeTokens)
      ? this.availableMergeTokens
      : [];
    tokens.forEach((grp) => {
      const obj = String(grp?.objectName || "").trim();
      if (!obj) return;
      const fieldTypes = grp.fieldTypes || {};
      (Array.isArray(grp?.fields) ? grp.fields : []).forEach((f) => {
        const fld = String(f || "").trim();
        if (fld) {
          const fullPath = `${obj}.${fld}`;
          opts.push({
            label: fullPath,
            value: fullPath,
            type: fieldTypes[fld] || null,
          });
        }
      });
    });
    return opts;
  }

  get _conditions() {
    return Array.isArray(this.editorModel?.conditions)
      ? this.editorModel.conditions
      : [];
  }

  get editorRows() {
    return this._conditions.map((c, idx) => {
      const opOpts = this._optsForField(c.field);
      const fieldOpt = this.fieldOptions.find((o) => o.value === c.field);
      const opOpt = opOpts.find((o) => o.value === c.operator);
      return {
        ...c,
        displayIndex: idx + 1,
        valueAriaLabel: `Condition ${idx + 1} value${c.field ? ": " + c.field : ""}`,
        operatorOptions: opOpts,
        fieldDropdownLabel: fieldOpt ? fieldOpt.label : "Select Field...",
        operatorDropdownLabel: opOpt ? opOpt.label : "Equals",
        hideValue: c.operator === "is null" || c.operator === "is not null",
      };
    });
  }

  get isConditionLimitReached() {
    return this._conditions.length >= MAX_CONDITIONS;
  }

  get isSaveDisabled() {
    if (this.isModeUseExisting) return !this.selectedExistingId;
    return this._validationErrors().length > 0;
  }

  get saveValidationError() {
    if (this.isModeUseExisting || !this.isEditorMode) return null;
    const errors = this._validationErrors();
    return errors.length ? errors[0] : null;
  }

  get saveButtonLabel() {
    if (this.isModeUseExisting) return "Attach Condition";
    if (this.isModeClone) return "Save as New Condition";
    if (this.isModeEdit) return "Save Changes";
    return "Save";
  }

  get modalTitle() {
    if (this.isModeSelect) return "Set Visibility Condition";
    if (this.isModeUseExisting) return "Use Existing Condition";
    if (this.isModeClone) return "Clone & Edit Condition";
    if (this.isModeEdit) return "Edit Condition";
    return "Create New Condition";
  }

  get showFooterSaveButton() {
    return !this.isModeSelect && !this.showMultiUseWarning;
  }

  get conditionName() {
    return String(this.editorModel?.label || "").trim() || "Condition";
  }

  get isCloneSaveDisabled() {
    const label = String(this.cloneLabel || "").trim();
    if (!label) return true;
    // Must not duplicate an existing condition name
    return (
      Array.isArray(this.globalConditions) ? this.globalConditions : []
    ).some(
      (c) =>
        String(c.label || "")
          .trim()
          .toLowerCase() === label.toLowerCase(),
    );
  }

  get cloneSaveError() {
    const label = String(this.cloneLabel || "").trim();
    if (!label) return "Please enter a name for the new condition.";
    const dup = (
      Array.isArray(this.globalConditions) ? this.globalConditions : []
    ).some(
      (c) =>
        String(c.label || "")
          .trim()
          .toLowerCase() === label.toLowerCase(),
    );
    if (dup)
      return "A condition with this name already exists. Please choose a different name.";
    return null;
  }

  // ===== Lifecycle =====

  disconnectedCallback() {
    this.isModalOpen = false;
  }

  // ===== Event Handlers =====

  handleAddClick() {
    this._openModal();
  }

  handleEditClick() {
    const attached = this._attachedCondition;
    if (attached) {
      this.modalMode = MODE_EDIT;
      this.selectedExistingId = "";
      this.editorModel = clone({ ...attached }); // keep id for in-place update
      this.inverseVisibility = this.node?.visibility?.inverse === true;
      this.showMultiUseWarning = false;
      this.isModalOpen = true;
    } else {
      this._openModal();
    }
  }

  handleDetachClick() {
    this._dispatchAction("detach");
  }

  // Mode selection

  handleModeSelect(event) {
    const mode = event.currentTarget.dataset.mode;
    this.modalMode = mode;
    this.selectedExistingId = "";
    this.editorModel = null;

    if (mode === MODE_CREATE || mode === MODE_CLONE) {
      this.editorModel = {
        label: "",
        type: "AND",
        logic: "",
        conditions: [makeCondition()],
      };
    }
  }

  handleBackToSelect() {
    this.modalMode = MODE_SELECT;
    this.selectedExistingId = "";
    this.selectedCloneSourceId = "";
    this.editorModel = null;
    this.inverseVisibility = false;
    this.showMultiUseWarning = false;
  }

  // Use existing

  handleExistingConditionChange(event) {
    this.selectedExistingId = event.detail?.value || event.target?.value || "";
  }

  // Clone & edit

  handleCloneConditionChange(event) {
    const id = event.detail?.value || event.target?.value || "";
    this.selectedCloneSourceId = id;
    const source = (this.globalConditions || []).find((c) => c.id === id);
    if (source) {
      this.editorModel = clone({
        ...source,
        label: `${source.label || "Condition"} (Copy)`,
      });
      // Remove the id so it's treated as a new condition draft
      delete this.editorModel.id;
    } else {
      this.editorModel = {
        label: "",
        type: "AND",
        logic: "",
        conditions: [makeCondition()],
      };
    }
  }

  // Inverse checkbox

  handleInverseChange(event) {
    this.inverseVisibility = event.detail?.checked ?? false;
  }

  // Editor fields

  handleLabelChange(event) {
    const value = event.detail?.value ?? event.target?.value ?? "";
    this.editorModel = { ...this.editorModel, label: value };
  }

  handleTypeChange(event) {
    this.editorModel = {
      ...this.editorModel,
      type: event.detail?.value || event.target?.value || "AND",
    };
  }

  handleLogicChange(event) {
    const value = event.detail?.value ?? event.target?.value ?? "";
    this.editorModel = { ...this.editorModel, logic: value };
  }

  handleAddCondition() {
    if (this.isConditionLimitReached) return;
    this._setConditions([...this._conditions, makeCondition()]);
  }

  handleDeleteCondition(event) {
    const idx = Number(event.currentTarget.dataset.index);
    let next = this._conditions.filter((_, i) => i !== idx);
    if (!next.length) next = [makeCondition()];
    this._setConditions(next);
  }

  handleConditionFieldChange(event) {
    const idx = Number(event.currentTarget.dataset.index);
    const field = event.detail?.value || event.target.value || "";
    const opts = this._optsForField(field);
    this._setConditions(
      this._conditions.map((c, i) => {
        if (i !== idx) return c;
        return {
          ...c,
          field,
          operator: opts.some((o) => o.value === c.operator) ? c.operator : "=",
        };
      }),
    );
  }

  handleConditionOperatorChange(event) {
    const idx = Number(event.currentTarget.dataset.index);
    const op = event.detail?.value || event.target.value || "=";
    this._setConditions(
      this._conditions.map((c, i) => {
        if (i !== idx) return c;
        const next = { ...c, operator: op };
        if (op === "is null" || op === "is not null") next.value = true;
        return next;
      }),
    );
  }

  handleConditionValueChange(event) {
    const idx = Number(event.currentTarget.dataset.index);
    const value = event.detail?.value ?? event.target?.value ?? "";
    this._setConditions(
      this._conditions.map((c, i) => (i !== idx ? c : { ...c, value })),
    );
  }

  // Modal footer

  handleSave() {
    if (this.isSaveDisabled) return;

    if (this.isModeUseExisting) {
      this._dispatchAction("attach", {
        conditionId: this.selectedExistingId,
        inverse: this.inverseVisibility,
      });
      this._closeModal();
    } else if (this.isModeEdit) {
      const usageCount =
        (this.conditionUsageCounts || {})[this.editorModel?.id] || 0;
      if (usageCount > 1) {
        this.showMultiUseWarning = true;
        return; // stay in modal — user must choose an action
      }
      this._dispatchAction("update", {
        condition: this._buildConditionPayload(true),
        inverse: this.inverseVisibility,
      });
      this._closeModal();
    } else if (this.isEditorMode) {
      const action = this.isModeClone ? "clone" : "create";
      this._dispatchAction(action, {
        condition: this._buildConditionPayload(false),
        inverse: this.inverseVisibility,
      });
      this._closeModal();
    }
  }

  // Multi-use warning

  handleWarningContinue() {
    // Update the condition globally — affects all nodes that reference it
    this._dispatchAction("update", {
      condition: this._buildConditionPayload(true),
      inverse: this.inverseVisibility,
    });
    this._closeModal();
  }

  handleWarningClone() {
    // Transition to the name-input step inside the conflict modal
    this.cloneLabel = "";
    this.showCloneNameStep = true;
  }

  handleCloneNameChange(event) {
    this.cloneLabel = event.detail?.value ?? event.target?.value ?? "";
  }

  handleCloneNameConfirm() {
    if (this.isCloneSaveDisabled) return;
    const payload = this._buildConditionPayload(false); // no original id
    payload.label = String(this.cloneLabel).trim();
    this._dispatchAction("clone", {
      condition: payload,
      inverse: this.inverseVisibility,
    });
    this._closeModal();
  }

  handleCloneNameBack() {
    // Go back to the warning step
    this.showCloneNameStep = false;
    this.cloneLabel = "";
  }

  handleWarningCancel() {
    // Cancel → discard all changes and close completely
    this._closeModal();
  }

  handleCancel() {
    this._closeModal();
  }

  // ===== Private Helpers =====

  _openModal() {
    this.modalMode = MODE_SELECT;
    this.selectedExistingId = "";
    this.editorModel = null;
    this.isModalOpen = true;
  }

  _buildConditionPayload(includeId) {
    const m = this.editorModel;
    const payload = {
      label: String(m.label || "").trim(),
      type: m.type,
      logic: m.type === "CUSTOM" ? String(m.logic || "").trim() : "",
      conditions: this._conditions
        .filter(
          (c) =>
            String(c.field || "").trim() && String(c.operator || "").trim(),
        )
        .map((c, i) => ({
          id: String(c.id || i + 1),
          field: String(c.field).trim(),
          operator: String(c.operator).trim(),
          value:
            c.operator === "is null" || c.operator === "is not null"
              ? true
              : c.value,
        })),
    };
    if (includeId && m.id) payload.id = m.id;
    return payload;
  }

  _closeModal() {
    this.isModalOpen = false;
    this.modalMode = MODE_SELECT;
    this.selectedExistingId = "";
    this.selectedCloneSourceId = "";
    this.editorModel = null;
    this.inverseVisibility = false;
    this.showMultiUseWarning = false;
    this.showCloneNameStep = false;
    this.cloneLabel = "";
  }

  _dispatchAction(action, extra = {}) {
    this.dispatchEvent(
      new CustomEvent("visibilityupdate", {
        detail: { action, ...extra },
      }),
    );
  }

  _setConditions(conditions) {
    const renumbered = conditions.map((c, i) => ({ ...c, id: String(i + 1) }));
    this.editorModel = { ...this.editorModel, conditions: renumbered };
  }

  _optsForField(fieldPath) {
    const path = String(fieldPath || "");
    if (!path) return OPERATOR_OPTIONS;
    const match = this.fieldOptions.find((o) => o.value === path);
    return this._optsForType(match?.type);
  }

  _optsForType(type) {
    const t = String(type || "").toUpperCase();
    if (
      [
        "CURRENCY",
        "DOUBLE",
        "INTEGER",
        "LONG",
        "PERCENT",
        "DATE",
        "DATETIME",
      ].includes(t)
    ) {
      return NUMBER_OPERATOR_OPTIONS;
    }
    if (t === "BOOLEAN") return BOOLEAN_OPERATOR_OPTIONS;
    if (
      [
        "STRING",
        "TEXTAREA",
        "EMAIL",
        "URL",
        "PHONE",
        "PICKLIST",
        "MULTIPICKLIST",
        "COMBOBOX",
        "REFERENCE",
        "ID",
      ].includes(t)
    ) {
      return TEXT_OPERATOR_OPTIONS;
    }
    return OPERATOR_OPTIONS;
  }

  _validationErrors() {
    const m = this.editorModel;
    if (!m) return ["Not initialized."];
    const errors = [];
    const label = String(m.label || "").trim();
    if (!label) {
      errors.push("Condition Name is required.");
    } else {
      const isDuplicate = (
        Array.isArray(this.globalConditions) ? this.globalConditions : []
      ).some(
        (c) =>
          String(c.label || "")
            .trim()
            .toLowerCase() === label.toLowerCase() && c.id !== m.id,
      );
      if (isDuplicate)
        errors.push(
          "Condition name already exists. Please enter a unique condition name.",
        );
    }
    const filled = this._conditions.filter((c) => String(c.field || "").trim());
    if (!filled.length) errors.push("Add at least one condition.");
    filled.forEach((c, i) => {
      if (!String(c.operator || "").trim())
        errors.push(`Row ${i + 1}: Operator required.`);
      if (
        c.operator !== "is null" &&
        c.operator !== "is not null" &&
        String(c.value || "").trim() === ""
      ) {
        errors.push(`Row ${i + 1}: Value required.`);
      }
    });
    if (m.type === "CUSTOM" && !String(m.logic || "").trim()) {
      errors.push("Custom logic expression is required.");
    }
    return errors;
  }

  _buildSummary(vis) {
    if (!vis) return "Not configured";
    const conditions = Array.isArray(vis.conditions) ? vis.conditions : [];
    if (!conditions.length) return "No conditions";
    const pieces = conditions.map((c) => {
      const op = String(c.operator || "").toLowerCase();
      if (op === "is null") return `${c.field} is null`;
      if (op === "is not null") return `${c.field} is not null`;
      const val = Array.isArray(c.value) ? c.value.join(", ") : c.value;
      return `${c.field} ${c.operator} ${val}`;
    });
    if (vis.type === "OR") return pieces.join(" OR ");
    if (vis.type === "CUSTOM" && String(vis.logic || "").trim())
      return `Logic: ${String(vis.logic).trim()}`;
    return pieces.join(" AND ");
  }
}