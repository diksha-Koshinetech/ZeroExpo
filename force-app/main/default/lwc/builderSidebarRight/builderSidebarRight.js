import { LightningElement, api } from "lwc";

export default class BuilderSidebarRight extends LightningElement {
  @api selectedNode;
  @api selectedNodeId;
  @api propertiesPanelTab;
  @api propertiesTabVariant;
  @api mergeFieldsTabVariant;
  @api availableMergeTokens = [];
  @api globalConditions = [];
  @api conditionUsageCounts = {};
  searchTerm = "";
  selectedObject = "all";

  get isPropertiesTabActive() {
    return this.propertiesPanelTab === "properties";
  }

  get isMergeFieldsTabActive() {
    return this.propertiesPanelTab === "merge-fields";
  }

  get isVisibilityTabActive() {
    return this.propertiesPanelTab === "visibility";
  }

  get isTableColumn() {
    const t = this.selectedNode?.type;
    return t === "tableColumn" || t === "tableCell";
  }

  get panelTabItems() {
    return [
      { label: "Properties", value: "properties" },
      { label: "Fields", value: "merge-fields" },
      { label: "Visibility", value: "visibility" },
    ];
  }

  get propertiesTabClass() {
    return this.isPropertiesTabActive
      ? "builder-tab builder-tab-active"
      : "builder-tab";
  }

  get mergeFieldsTabClass() {
    return this.isMergeFieldsTabActive
      ? "builder-tab builder-tab-active"
      : "builder-tab";
  }

  get normalizedMergeGroups() {
    const groupedObjects = new Map();

    (this.availableMergeTokens || []).forEach((tokenGroup) => {
      const objectName = String(tokenGroup?.objectName || "").trim();
      if (!objectName) {
        return;
      }

      if (!groupedObjects.has(objectName)) {
        groupedObjects.set(objectName, new Set());
      }

      const objectFields = groupedObjects.get(objectName);
      (Array.isArray(tokenGroup?.fields) ? tokenGroup.fields : []).forEach(
        (fieldName) => {
          const normalizedFieldName = String(fieldName || "").trim();
          if (normalizedFieldName) {
            objectFields.add(normalizedFieldName);
          }
        },
      );
    });

    return Array.from(groupedObjects.entries()).map(
      ([objectName, fieldSet]) => ({
        objectName,
        fields: Array.from(fieldSet).map((fieldName) => ({
          key: `${objectName}.${fieldName}`,
          label: fieldName,
          token: `{{${objectName}.${fieldName}}}`,
        })),
      }),
    );
  }

  get mergeObjectNames() {
    return this.normalizedMergeGroups.map((group) => group.objectName);
  }

  get mergeObjectOptions() {
    return [
      { label: "All", value: "all" },
      ...this.mergeObjectNames.map((objectName) => ({
        label: objectName,
        value: objectName,
      })),
    ];
  }

  get mergeFieldGroupsForDisplay() {
    const filteredByObject =
      this.selectedObject === "all"
        ? this.normalizedMergeGroups
        : this.normalizedMergeGroups.filter(
            (group) => group.objectName === this.selectedObject,
          );

    const searchTerm = this.searchTerm.trim().toLowerCase();
    if (!searchTerm) {
      return filteredByObject;
    }

    return filteredByObject
      .map((group) => ({
        ...group,
        fields: group.fields.filter((field) => {
          const tokenText = String(field.token || "").toLowerCase();
          const fieldLabel = String(field.label || "").toLowerCase();
          return (
            fieldLabel.includes(searchTerm) || tokenText.includes(searchTerm)
          );
        }),
      }))
      .filter((group) => group.fields.length > 0);
  }

  get hasMergeFieldsForDisplay() {
    return this.mergeFieldGroupsForDisplay.length > 0;
  }

  dispatchTabChange(tab) {
    this.dispatchEvent(
      new CustomEvent("paneltabchange", {
        detail: { tab },
      }),
    );
  }

  handlePropertiesTabClick() {
    this.dispatchTabChange("properties");
  }

  handleMergeFieldsTabClick() {
    this.dispatchTabChange("merge-fields");
  }

  handleVisibilityTabClick() {
    this.dispatchTabChange("visibility");
  }

  handlePanelTabChange(event) {
    this.dispatchTabChange(
      event?.detail?.value || event?.currentTarget?.dataset?.tab || "properties",
    );
  }

  handleCloseClick() {
    this.dispatchEvent(
      new CustomEvent("closepanel", {
      }),
    );
  }

  handlePropertiesUpdate(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("propertiesupdate", {
        detail: event.detail,
      }),
    );
  }

  handleMergeFieldDragStart(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("mergefielddragstart", {
        detail: event.detail,
      }),
    );
  }

  handleMergeFieldDragEnd(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("mergefielddragend", {
        detail: event.detail,
      }),
    );
  }

  handleVisibilityUpdate(event) {
    event.stopPropagation();
    this.dispatchEvent(
      new CustomEvent("visibilityupdate", {
        detail: event.detail,
      }),
    );
  }

  handleMergeFieldSearchInput(event) {
    this.searchTerm = event?.detail?.value ?? event?.target?.value ?? "";
  }

  handleMergeObjectSelectChange(event) {
    this.selectedObject =
      event?.detail?.value || event?.target?.value || "all";
  }
}