import { LightningElement, api, track } from "lwc";
import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";
import getAvailableObjects from "@salesforce/apex/DocIntentMetadataService.getAvailableObjects";
import getObjectFields from "@salesforce/apex/DocIntentMetadataService.getObjectFields";
import getChildRelationships from "@salesforce/apex/DocIntentMetadataService.getChildRelationships";
import getObjectsByRole from "@salesforce/apex/DocIntentMetadataService.getObjectsByRole";
import getParentRelationships from "@salesforce/apex/DocIntentMetadataService.getParentRelationships";

export default class ZeroExportDataSourceConfig extends LightningElement {
  @api recordScope = "Single";
  @api isReadOnly = false;
  @api showActivateButton = false;
  @api isActivating = false;

  @track objectOptions = [];
  @track dataSources = [];
  @track searchTerm = "";
  @track filteredObjectOptions = [];
  @track selectedSearchObject = "";
  @track editorDraft = null;
  @track editorKeyOptions = [];
  @track editorFieldSearch = "";
  @track editorOnlyMode = false;
  @track activeSelectedPath = null; // anchor for move up/down
  @track activeSelectedPaths = []; // multi-select set for the Selected panel
  _selectedShiftAnchor = null; // anchor for Shift+click range in Selected panel
  @track activeAvailablePath = null; // highlighted row in left (Available) panel
  @track activeAvailablePaths = [];

  _sourceConfig = null;
  _hasTemplateSelected = false;
  dataSourceCounter = 0;
  fieldCache = new Map();
  fieldTypeCache = new Map();
  @track childRelationshipOptions = [];

  // "Create New Data Source" panel state
  @track showNewDsPanel = false;
  @track newDsRole = ""; // 'ChildQuery' | 'Unrelated'
  @track newDsSearch = "";
  @track newDsObjects = []; // objects filtered by role
  @track newDsLoading = false;

  // "Add Child" panel state (inline, one open at a time)
  @track addChildForDsId = null;
  @track addChildRelationships = [];
  @track addChildLoading = false;
  @track addChildSearch = "";

  // Flag to skip re-initialization when we just emitted a local change.
  _skipNextInit = false;

  @api
  get sourceConfig() {
    return this._sourceConfig;
  }

  set sourceConfig(value) {
    this._sourceConfig = value || {};
    this.initializeFromConfig();
  }

  @api
  get hasTemplateSelected() {
    return this._hasTemplateSelected;
  }

  set hasTemplateSelected(value) {
    this._hasTemplateSelected = !!value;
    this.initializeFromConfig();
  }

  connectedCallback() {
    loadStyle(this, docIntentStyles).catch((e) => {
      console.error("dataSourceConfig: failed to load styles", e);
    });
    this.loadObjects();
    this.initializeFromConfig();
  }

  async loadObjects() {
    try {
      const objects = await getAvailableObjects();
      this.objectOptions = (objects || []).map((obj) => ({
        label: obj.label,
        value: obj.apiName,
      }));

      if ((this.searchTerm || "").trim()) {
        this.updateObjectSuggestions();
      }
    } catch (error) {
      this.objectOptions = [];
      console.error("Error loading objects:", error);
    }
  }

  /**
   * Load child relationships for the primary object.
   * These are the only objects allowed as additional data sources.
   */
  async loadChildRelationships(primaryObjectApiName) {
    if (!primaryObjectApiName) {
      this.childRelationshipOptions = [];
      return;
    }
    try {
      const rels = await getChildRelationships({
        objectApiName: primaryObjectApiName,
      });

      this.childRelationshipOptions = (rels || []).map((rel) => {
        const childLabel = this.extractChildLabel(rel.label, rel.childObject);
        return {
          value: rel.relationshipName,
          relationshipName: rel.relationshipName,
          label: childLabel,
          childObject: rel.childObject,
          field: rel.field,
        };
      });

      this.hydrateRelatedDataSourcesFromRelationships();

      if ((this.searchTerm || "").trim()) {
        this.updateObjectSuggestions();
      }
    } catch (error) {
      this.childRelationshipOptions = [];
      console.error("Error loading child relationships:", error);
    }
  }

  extractChildLabel(rawLabel, childObjectApiName) {
    const fallback = childObjectApiName || "Child Object";
    if (!rawLabel) {
      return fallback;
    }

    const normalized = String(rawLabel).trim();
    const parenIndex = normalized.indexOf(" (");
    if (parenIndex <= 0) {
      return normalized;
    }

    return normalized.slice(0, parenIndex).trim() || fallback;
  }

  normalizeRoleValue(role, relationshipName = "") {
    const value = String(role || "")
      .trim()
      .toLowerCase();
    if (
      value === "child" ||
      value === "childquery" ||
      value === "child query"
    ) {
      return "ChildQuery";
    }
    if (value === "primary") {
      return "Primary";
    }
    if (value === "unrelated") {
      return "Unrelated";
    }
    if (
      value === "parent" ||
      value === "parentlookup" ||
      value === "parent lookup"
    ) {
      return "ParentLookup";
    }
    if (value === "nestedchild" || value === "nested child") {
      return "NestedChild";
    }
    return relationshipName ? "ChildQuery" : "Unrelated";
  }

  toTemplateRoleValue(role, relationshipName = "") {
    return this.normalizeRoleValue(role, relationshipName);
  }

  getRoleLabel(role, relationshipName = "") {
    const normalized = this.normalizeRoleValue(role, relationshipName);
    if (normalized === "ChildQuery") {
      return "Child Query";
    }
    if (normalized === "Primary") {
      return "Primary";
    }
    if (normalized === "ParentLookup") {
      return "Parent Lookup";
    }
    if (normalized === "NestedChild") {
      return "Nested Child";
    }
    return "Unrelated";
  }

  resolveRelatedChildObject(relationshipName) {
    if (!relationshipName) {
      return "";
    }

    const match = this.childRelationshipOptions.find(
      (opt) => opt.relationshipName === relationshipName,
    );

    return match?.childObject || "";
  }

  hydrateRelatedDataSourcesFromRelationships() {
    if (!this.dataSources.length || !this.childRelationshipOptions.length) {
      return;
    }

    let changed = false;
    const nextDataSources = this.dataSources.map((ds) => {
      if (ds.type !== "related" || !ds.relationshipName) {
        return ds;
      }

      const resolvedChildObject = this.resolveRelatedChildObject(
        ds.relationshipName,
      );
      if (!resolvedChildObject || ds.objectApiName === resolvedChildObject) {
        return ds;
      }

      changed = true;
      return {
        ...ds,
        objectApiName: resolvedChildObject,
      };
    });

    if (!changed) {
      return;
    }

    this.dataSources = this.sanitizeDataSources(nextDataSources);

    if (this.editorDraft && this.editorDraft.type === "related") {
      const refreshed = nextDataSources.find(
        (ds) => ds.id === this.editorDraft.id,
      );
      if (refreshed) {
        this.editorDraft = {
          ...refreshed,
          selectedKeys: [...(refreshed.selectedKeys || [])],
        };
      }
    }
  }

  getSearchCandidates(hasPrimary) {
    if (hasPrimary) {
      return this.childRelationshipOptions.map((opt) => ({
        value: opt.relationshipName,
        label: `${opt.label} (${opt.childObject || "Unknown"})`,
        description: opt.field
          ? `Relationship: ${opt.relationshipName} | Field: ${opt.field}`
          : `Relationship: ${opt.relationshipName}`,
        relationshipName: opt.relationshipName,
        objectApiName: opt.childObject || "",
        searchText:
          `${opt.label || ""} ${opt.childObject || ""} ${opt.relationshipName || ""} ${opt.field || ""}`.toLowerCase(),
      }));
    }

    return this.objectOptions.map((opt) => ({
      value: opt.value,
      label: opt.label,
      description: opt.value,
      relationshipName: "",
      objectApiName: opt.value,
      searchText: `${opt.label || ""} ${opt.value || ""}`.toLowerCase(),
    }));
  }

  sanitizeDataSources(dataSources = []) {
    if (!Array.isArray(dataSources) || !dataSources.length) {
      return [];
    }

    const sanitized = [];
    let primaryAdded = false;
    const seenRelatedKeys = new Set();
    // Tracks ChildQuery relationships that have been claimed by a blank-tag source
    // (i.e., saved before tag support was introduced). Any subsequent source for
    // the same relationship is blocked, regardless of its tag, to prevent duplicate
    // SOQL queries being emitted for old templates.
    const blankTagChildQueryRelationships = new Set();

    dataSources.forEach((source) => {
      if (!source || typeof source !== "object") {
        return;
      }

      const type = source.type === "primary" ? "primary" : "related";

      if (type === "primary") {
        if (primaryAdded) {
          return;
        }

        const objectApiName = (source.objectApiName || "").trim();
        if (!objectApiName) {
          return;
        }

        sanitized.push({
          ...source,
          type: "primary",
          objectApiName,
          selectedKeys: [...(source.selectedKeys || [])],
        });
        primaryAdded = true;
        return;
      }

      const relationshipName = (source.relationshipName || "").trim();
      const objectApiName = (
        source.objectApiName ||
        source.childObject ||
        ""
      ).trim();
      const role = this.normalizeRoleValue(source.role, relationshipName);

      // Prevent accidental "Primary" rows from appearing in related list.
      if (role === "Primary") {
        return;
      }

      if (!relationshipName && !objectApiName) {
        return;
      }

      const tag = (source.tag || "").trim().toLowerCase();

      // Mirror the isDuplicateRelatedSource wildcard rule: a ChildQuery source
      // with a blank tag occupies the entire relationship slot, blocking any
      // later source for the same relationship regardless of its tag.
      if (role === "ChildQuery" && relationshipName) {
        const relKey = relationshipName.toLowerCase();
        if (blankTagChildQueryRelationships.has(relKey)) {
          return;
        }
        if (tag === "") {
          blankTagChildQueryRelationships.add(relKey);
        }
      }

      const dedupeKey = `${role.toLowerCase()}|${relationshipName.toLowerCase()}|${objectApiName.toLowerCase()}|${tag}`;
      if (seenRelatedKeys.has(dedupeKey)) {
        return;
      }
      seenRelatedKeys.add(dedupeKey);

      sanitized.push({
        ...source,
        type: "related",
        role,
        relationshipName,
        objectApiName,
        selectedKeys: [...(source.selectedKeys || [])],
      });
    });

    return sanitized;
  }

  @api
  closeEditorAfterSave(correctDataSource) {
    this.editorDraft = null;
    this.editorKeyOptions = [];
    this.editorOnlyMode = false;
    this.showNewDsPanel = false;
    this._skipNextInit = false;

    // If the parent passes the definitive post-save dataSource, apply it
    // immediately so we never render stale/duplicate state.
    if (correctDataSource && typeof correctDataSource === "object") {
      this._sourceConfig = correctDataSource;
    }

    // Force full rebuild from _sourceConfig so the list view is correct
    // the instant editorOnlyMode flips to false.
    this.initializeFromConfig();
  }

  initializeFromConfig() {
    // Skip re-initialization if we just emitted a local change to avoid race condition.
    if (this._skipNextInit) {
      this._skipNextInit = false;
      return;
    }

    if (!this._hasTemplateSelected) {
      this.dataSources = [];
      this.editorDraft = null;
      this.editorKeyOptions = [];
      this.editorOnlyMode = false;
      this.showNewDsPanel = false;
      this.searchTerm = "";
      this.filteredObjectOptions = [];
      this.selectedSearchObject = "";
      this.newDsRole = "";
      this.newDsSearch = "";
      this.newDsObjects = [];
      return;
    }

    const config = this._sourceConfig || {};
    const nextDataSources = [];

    if (config.primaryObject) {
      // Normalize primaryFields: support both string and {path, alias} formats
      const normalizedKeys = (config.primaryFields || []).map((f) => {
        if (typeof f === "string") {
          return f;
        }
        return f?.path || "";
      });
      nextDataSources.push({
        // Stable ID so editorDraft survives parent re-renders (no ID mismatch reset).
        id: `primary_${config.primaryObject}`,
        type: "primary",
        label: `Primary: ${config.primaryObject}`,
        objectApiName: config.primaryObject,
        selectedKeys: normalizedKeys,
        tag: config.primaryTag || "",
        filterClause: config.primaryFilterClause || "",
        orderByClause: config.primaryOrderByClause || "",
        limitClause: config.primaryLimitClause || null,
      });
    }

    (config.relatedSources || []).forEach((related) => {
      const relId =
        related.relationshipName ||
        related.childObject ||
        related.label ||
        "unknown";
      const relationshipName = related.relationshipName || "";
      const explicitChildObject = related.childObject || "";
      const resolvedChildObject =
        this.resolveRelatedChildObject(relationshipName);
      const normalizedRole = this.normalizeRoleValue(
        related.role,
        relationshipName,
      );

      // Defensive guard: a primary row must never be rendered as related.
      if (normalizedRole === "Primary") {
        return;
      }

      nextDataSources.push({
        // Stable ID keyed on relationship name.
        id: `related_${relId}`,
        type: "related",
        label: related.label || related.relationshipName || "Related Source",
        objectApiName:
          explicitChildObject || resolvedChildObject || relationshipName,
        // For NestedChild, relationshipName stores the lookup field API name.
        relationshipName,
        role: normalizedRole,
        selectedKeys: [...(related.fields || [])],
        tag: related.tag || "",
        filterClause: related.filterClause || "",
        orderByClause: related.orderByClause || "",
        limitClause: related.limitClause || null,
        // NestedChild-specific fields
        parentAlias: normalizedRole === "NestedChild" ? (related.parentAlias || "") : "",
        lookupField: normalizedRole === "NestedChild" ? relationshipName : "",
      });
    });

    this.dataSources = this.sanitizeDataSources(nextDataSources);
    this.updateObjectSuggestions();

    // Load child relationships when primary object is available
    const primary = nextDataSources.find((ds) => ds.type === "primary");
    if (primary && primary.objectApiName) {
      this.loadChildRelationships(primary.objectApiName);
    } else {
      this.childRelationshipOptions = [];
    }

    // Keep editor hidden by default. It opens only when user clicks Edit.
    if (
      !this.editorDraft ||
      !this.dataSources.some((ds) => ds.id === this.editorDraft.id)
    ) {
      this.editorDraft = null;
      this.editorKeyOptions = [];
      this.editorOnlyMode = false;
    }
  }

  generateDataSourceId() {
    this.dataSourceCounter += 1;
    return `ds_${this.dataSourceCounter}`;
  }

  async openEditor(dataSourceId) {
    const selected = this.dataSources.find((ds) => ds.id === dataSourceId);
    if (!selected) {
      this.editorDraft = null;
      this.editorKeyOptions = [];
      this.editorOnlyMode = false;
      return;
    }

    const resolvedObjectApiName =
      selected.type === "related"
        ? this.resolveRelatedChildObject(selected.relationshipName) ||
          selected.objectApiName
        : selected.objectApiName;

    this.editorDraft = {
      ...selected,
      objectApiName: resolvedObjectApiName,
      selectedKeys: [...(selected.selectedKeys || [])],
    };
    this.editorFieldSearch = "";
    this.activeSelectedPath = null;
    this.activeSelectedPaths = [];
    this._selectedShiftAnchor = null;
    this.activeAvailablePath = null;
    this.activeAvailablePaths = [];

    // Default tag to the API name if the user has not yet customised it
    if (resolvedObjectApiName) {
      const currentTag = (this.editorDraft.tag || "").trim();
      const singularLabel = (selected.label || "").trim();
      const isDefaultTag =
        !currentTag ||
        currentTag === singularLabel ||
        currentTag.toLowerCase() === resolvedObjectApiName.toLowerCase();
      if (isDefaultTag) {
        this.editorDraft = { ...this.editorDraft, tag: resolvedObjectApiName };
      }
    }

    await this.loadKeysForObject(this.editorDraft.objectApiName);
  }

  async loadKeysForObject(objectApiName) {
    if (!objectApiName) {
      this.editorKeyOptions = [];
      return;
    }

    if (this.fieldCache.has(objectApiName)) {
      this.editorKeyOptions = this.fieldCache.get(objectApiName);
      return;
    }

    try {
      const fields = await getObjectFields({ objectApiName });
      const typeMap = {};
      const options = (fields || []).map((field) => {
        typeMap[field.apiName] = field.type;
        return {
          label: `${field.label} (${field.apiName})`,
          value: field.apiName,
        };
      });

      this.fieldTypeCache.set(objectApiName, typeMap);
      this.fieldCache.set(objectApiName, options);
      this.editorKeyOptions = options;
    } catch (error) {
      this.editorKeyOptions = [];
      console.error("Error loading object fields:", error);
    }
  }

  handleSearchChange(event) {
    let value = "";

    if (event.detail && event.detail.value !== undefined) {
      value = event.detail.value;
    } else if (event.target && event.target.value !== undefined) {
      value = event.target.value;
    }

    this.searchTerm = value || "";
    this.selectedSearchObject = "";
    this.updateObjectSuggestions();
  }

  handleSearchFocus() {
    this.updateObjectSuggestions();
  }

  handleSelectSearchObject(event) {
    const selectedValue = event.currentTarget.dataset.value;
    const selected = this.filteredObjectOptions.find(
      (opt) => opt.value === selectedValue,
    );
    if (!selected) {
      return;
    }

    this.selectedSearchObject = selected.value;
    this.searchTerm = selected.label;
    this.filteredObjectOptions = [];
  }

  updateObjectSuggestions() {
    const term = (this.searchTerm || "").trim().toLowerCase();
    if (!term) {
      this.filteredObjectOptions = [];
      return;
    }

    const hasPrimary = this.dataSources.some((ds) => ds.type === "primary");
    const candidates = this.getSearchCandidates(hasPrimary);

    this.filteredObjectOptions = candidates
      .filter((opt) => opt.searchText.includes(term))
      .slice(0, 8);
  }

  clearSearchSelection() {
    this.searchTerm = "";
    this.selectedSearchObject = "";
    this.filteredObjectOptions = [];
  }

  handleAddDataSource() {
    const hasPrimary = this.dataSources.some((ds) => ds.type === "primary");
    const candidates = this.getSearchCandidates(hasPrimary);
    let selectedCandidate = candidates.find(
      (opt) => opt.value === this.selectedSearchObject,
    );

    if (!selectedCandidate && (this.searchTerm || "").trim()) {
      const term = this.searchTerm.trim().toLowerCase();
      selectedCandidate = candidates.find((opt) =>
        opt.searchText.includes(term),
      );
    }

    if (!selectedCandidate) {
      return;
    }

    const dsType = hasPrimary ? "related" : "primary";
    const duplicate = hasPrimary
      ? this.dataSources.find(
          (ds) =>
            ds.type === "related" &&
            ds.relationshipName === selectedCandidate.relationshipName,
        )
      : this.dataSources.find(
          (ds) =>
            ds.type === "primary" &&
            ds.objectApiName === selectedCandidate.objectApiName,
        );

    if (duplicate) {
      this.openEditor(duplicate.id);
      this.editorOnlyMode = true;
      this.clearSearchSelection();
      return;
    }

    const dsObjectKey = hasPrimary
      ? selectedCandidate.relationshipName
      : selectedCandidate.objectApiName;
    const newDataSourceId =
      dsType === "primary"
        ? `primary_${dsObjectKey}`
        : `related_${dsObjectKey}`;

    const added = {
      id: newDataSourceId,
      type: dsType,
      label:
        dsType === "primary"
          ? `Primary: ${selectedCandidate.label}`
          : selectedCandidate.label,
      objectApiName: selectedCandidate.objectApiName,
      relationshipName:
        dsType === "related" ? selectedCandidate.relationshipName : "",
      selectedKeys: [],
    };

    const nextDataSources = this.sanitizeDataSources([
      ...this.dataSources,
      added,
    ]);
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
    this.openEditor(newDataSourceId);
    this.editorOnlyMode = true;
    this.clearSearchSelection();

    // Load child relationships if this is the first (primary) source
    if (!hasPrimary && selectedCandidate.objectApiName) {
      this.loadChildRelationships(selectedCandidate.objectApiName);
    }
  }

  handleEditDataSource(event) {
    const dataSourceId = event.currentTarget.dataset.id;
    this.openEditor(dataSourceId);
    this.editorOnlyMode = true;
  }

  handleRemoveDataSource(event) {
    const dataSourceId = event.currentTarget.dataset.id;
    const removedDataSource = this.dataSources.find(
      (ds) => ds.id === dataSourceId,
    );
    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.filter((ds) => ds.id !== dataSourceId),
    );
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);

    if (this._hasTemplateSelected && removedDataSource?.type === "related") {
      // Persist unlink immediately for selected templates.
      this.dispatchEvent(
        new CustomEvent("save", {
          detail: {
            dataSource: this.buildDataSourcePayload(nextDataSources),
            autoPersist: true,
            stayOnTab: true,
            action: "remove-related",
          },
        }),
      );
    }

    if (!nextDataSources.length) {
      this.editorDraft = null;
      this.editorKeyOptions = [];
      this.editorOnlyMode = false;
      return;
    }

    if (this.editorDraft && this.editorDraft.id === dataSourceId) {
      this.editorDraft = null;
      this.editorKeyOptions = [];
      this.editorOnlyMode = false;
    }
  }

  handleEditorLabelChange(event) {
    if (!this.editorDraft) return;
    const newLabel = event.detail.value || "";
    this.editorDraft = {
      ...this.editorDraft,
      label: newLabel,
    };

    // Sync label change to dataSources and parent.
    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) {
          return ds;
        }
        return {
          ...this.editorDraft,
        };
      }),
    );
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
  }


  _updateEditorDraftField(field, value) {
    if (!this.editorDraft) return;
    this.editorDraft = { ...this.editorDraft, [field]: value };
    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) {
          return ds;
        }
        return { ...this.editorDraft };
      }),
    );
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
  }

  handleTagChange(event) {
    this._updateEditorDraftField("tag", event.detail.value || "");
  }

  handleFilterClauseChange(event) {
    this._updateEditorDraftField("filterClause", event.detail.value || "");
  }

  handleOrderByChange(event) {
    this._updateEditorDraftField("orderByClause", event.detail.value || "");
  }

  handleLimitChange(event) {
    const val = event.detail.value;
    this._updateEditorDraftField(
      "limitClause",
      val !== "" && val != null ? parseInt(val, 10) : null,
    );
  }

  async handleEditorObjectChange(event) {
    if (!this.editorDraft) return;
    if (this.editorDraft.type === "related") {
      return;
    }

    const objectApiName = event.detail.value || "";
    this.editorDraft = {
      ...this.editorDraft,
      objectApiName,
      selectedKeys: [],
    };
    await this.loadKeysForObject(objectApiName);

    // Immediately sync object change to dataSources and parent.
    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) {
          return ds;
        }
        return {
          ...this.editorDraft,
        };
      }),
    );
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
  }

  handleEditorKeysChange(event) {
    if (!this.editorDraft) return;
    const newKeys = [...(event.detail.value || [])];

    this.editorDraft = {
      ...this.editorDraft,
      selectedKeys: newKeys,
    };

    // Immediately sync keys to dataSources and parent to prevent state loss on re-render.
    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) {
          return ds;
        }
        return {
          ...this.editorDraft,
          selectedKeys: newKeys,
        };
      }),
    );
    this.dataSources = nextDataSources;

    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
  }

  handleEditorFieldSearchChange(event) {
    this.editorFieldSearch = event.detail.value || "";
  }

  // nestedFieldSelector integration (primary object editor only)

  /**
   * Fired when the user clicks (highlights) a field in the left panel.
   * Tracks which field is pending transfer — does NOT yet add to selectedKeys.
   */
  handleFieldHighlighted(event) {
    const explicitPaths = Array.isArray(event.detail?.paths)
      ? event.detail.paths.filter((p) => !!p)
      : [];
    const fallbackPath = event.detail?.path || null;
    const nextPaths = explicitPaths.length
      ? [...new Set(explicitPaths)]
      : fallbackPath
        ? [fallbackPath]
        : [];

    this.activeAvailablePaths = nextPaths;
    this.activeAvailablePath = nextPaths.length
      ? nextPaths[nextPaths.length - 1]
      : null;
    // Also clear any right-panel highlight so only one side is active at a time.
    this.activeSelectedPath = null;
    this.activeSelectedPaths = [];
    this._selectedShiftAnchor = null;
  }

  /**
   * → button: move highlighted available field into selectedKeys
   */
  handleAddAvailableField() {
    if (!this.editorDraft) return;

    const selectedPaths = (this.activeAvailablePaths || []).length
      ? this.activeAvailablePaths
      : this.activeAvailablePath
        ? [this.activeAvailablePath]
        : [];
    if (!selectedPaths.length) return;

    const existing = new Set(this.editorDraft.selectedKeys || []);
    const pathsToAdd = selectedPaths.filter((path) => !existing.has(path));
    if (!pathsToAdd.length) return;

    const newKeys = [...(this.editorDraft.selectedKeys || []), ...pathsToAdd];
    this.activeAvailablePath = null;
    this.activeAvailablePaths = [];

    // Tell the child selector to clear its highlight
    const selector = this.template.querySelector("c-nested-field-selector");
    if (selector) selector.clearHighlight();

    this._applyEditorKeys(newKeys);
  }

  /**
   * Clicking a row in the Selected Fields panel highlights it (single-select).
   * Also clears any left-panel highlight so only one side is active.
   */
  handleSelectedFieldClick(event) {
    const path = event.currentTarget.dataset.path;
    const isCtrl = event.ctrlKey || event.metaKey;
    const isShift = event.shiftKey;
    this.activeAvailablePath = null;
    this.activeAvailablePaths = [];

    const allPaths = (this.editorDraft?.selectedKeys || []);

    if (isShift && this._selectedShiftAnchor && allPaths.includes(this._selectedShiftAnchor)) {
      const anchorIdx = allPaths.indexOf(this._selectedShiftAnchor);
      const targetIdx = allPaths.indexOf(path);
      const [from, to] = anchorIdx < targetIdx
        ? [anchorIdx, targetIdx]
        : [targetIdx, anchorIdx];
      const rangeSet = new Set(isCtrl ? this.activeSelectedPaths : []);
      for (let i = from; i <= to; i++) rangeSet.add(allPaths[i]);
      this.activeSelectedPaths = [...rangeSet];
      this.activeSelectedPath = path;
    } else if (isCtrl) {
      const current = new Set(this.activeSelectedPaths);
      if (current.has(path)) {
        current.delete(path);
      } else {
        current.add(path);
      }
      this.activeSelectedPaths = [...current];
      this.activeSelectedPath = this.activeSelectedPaths.length
        ? this.activeSelectedPaths[this.activeSelectedPaths.length - 1]
        : null;
      this._selectedShiftAnchor = path;
    } else {
      const isSoleSelection =
        this.activeSelectedPaths.length === 1 && this.activeSelectedPaths[0] === path;
      this.activeSelectedPaths = isSoleSelection ? [] : [path];
      this.activeSelectedPath = isSoleSelection ? null : path;
      this._selectedShiftAnchor = isSoleSelection ? null : path;
    }
  }

  /**
   * ← button: remove highlighted selected field, sending it back to available.
   */
  handleRemoveSelectedField() {
    if (!this.editorDraft || !this.activeSelectedPaths.length) return;
    const toRemove = new Set(this.activeSelectedPaths);
    const newKeys = (this.editorDraft.selectedKeys || []).filter(
      (k) => !toRemove.has(k),
    );
    this.activeSelectedPath = null;
    this.activeSelectedPaths = [];
    this._selectedShiftAnchor = null;
    this._applyEditorKeys(newKeys);
  }

  handleMoveSelectedUp() {
    if (!this.editorDraft || !this.activeSelectedPath) return;
    const keys = [...(this.editorDraft.selectedKeys || [])];
    const idx = keys.indexOf(this.activeSelectedPath);
    if (idx <= 0) return;
    [keys[idx - 1], keys[idx]] = [keys[idx], keys[idx - 1]];
    this._applyEditorKeys(keys);
  }

  handleMoveSelectedDown() {
    if (!this.editorDraft || !this.activeSelectedPath) return;
    const keys = [...(this.editorDraft.selectedKeys || [])];
    const idx = keys.indexOf(this.activeSelectedPath);
    if (idx < 0 || idx >= keys.length - 1) return;
    [keys[idx + 1], keys[idx]] = [keys[idx], keys[idx + 1]];
    this._applyEditorKeys(keys);
  }

  /**
   * Shared helper: apply new selectedKeys to editorDraft, sync dataSources, emit.
   */
  _applyEditorKeys(newKeys) {
    this.editorDraft = {
      ...this.editorDraft,
      selectedKeys: newKeys,
    };

    const nextDataSources = this.sanitizeDataSources(
      this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) return ds;
        return { ...this.editorDraft, selectedKeys: newKeys };
      }),
    );
    this.dataSources = nextDataSources;
    this._skipNextInit = true;
    this.emitDataSourceChange(nextDataSources);
  }

  handleBackToList() {
    this.editorDraft = null;
    this.editorKeyOptions = [];
    this.editorFieldSearch = "";
    this.editorOnlyMode = false;
    this.showNewDsPanel = false;
    this.activeSelectedPath = null;
    this.activeSelectedPaths = [];
    this._selectedShiftAnchor = null;
    this.activeAvailablePath = null;
    this.activeAvailablePaths = [];
  }

  handleFooterClear() {
    this.dispatchEvent(new CustomEvent("templateclear"));
  }

  handleFooterSave() {
    this.dispatchEvent(new CustomEvent("templatesave"));
  }

  handleFooterActivate() {
    this.dispatchEvent(new CustomEvent("templateactivate"));
  }

  @api
  getCurrentDataSourceConfig() {
    let nextDataSources = this.dataSources;

    // Include in-progress editor draft even when Apply Changes was not clicked.
    if (this.editorDraft) {
      nextDataSources = this.dataSources.map((ds) => {
        if (ds.id !== this.editorDraft.id) {
          return ds;
        }

        return {
          ...this.editorDraft,
          selectedKeys: [...(this.editorDraft.selectedKeys || [])],
        };
      });
    }

    return this.buildDataSourcePayload(nextDataSources);
  }

  buildDataSourcePayload(dataSources = this.dataSources) {
    const sanitizedDataSources = this.sanitizeDataSources(dataSources);

    if (!sanitizedDataSources.length) {
      return {
        primaryObject: "",
        primaryFields: [],
        relatedSources: [],
      };
    }

    const primary =
      sanitizedDataSources.find((ds) => ds.type === "primary") ||
      sanitizedDataSources[0];
    const related = sanitizedDataSources.filter((ds) => ds.type === "related");

    // Build primaryFields as {path, alias} objects
    const primaryFields = (primary.selectedKeys || []).map((key) => ({
      path: key,
      alias: key.includes(".") ? key.replace(/\./g, "_") : key,
    }));
    const primaryFieldTypeMap =
      this.fieldTypeCache.get(primary.objectApiName) || {};

    const payload = {
      primaryObject: primary.objectApiName || "",
      primaryTag: primary.tag || null,
      primaryFilterClause: primary.filterClause || null,
      primaryOrderByClause: primary.orderByClause || null,
      primaryLimitClause: primary.limitClause
        ? parseInt(primary.limitClause, 10)
        : null,
      primaryFields,
      primaryFieldTypeMap,
      relatedSources: related
        .map((ds) => {
          const role = this.toTemplateRoleValue(ds.role, ds.relationshipName);
          const row = {
            label: ds.label || "",
            // For NestedChild, lookupField is stored in relationshipName slot (→ RelationshipName__c).
            relationshipName: role === "NestedChild"
              ? (ds.lookupField || ds.relationshipName || "")
              : (ds.relationshipName || ""),
            childObject: ds.objectApiName || "",
            role,
            fields: [...(ds.selectedKeys || [])],
            fieldTypeMap: this.fieldTypeCache.get(ds.objectApiName) || {},
            tag: ds.tag || null,
            filterClause: ds.filterClause || null,
            orderByClause: ds.orderByClause || null,
            limitClause: ds.limitClause ? parseInt(ds.limitClause, 10) : null,
          };
          if (role === "NestedChild") {
            row.parentAlias = ds.parentAlias || "";
          }
          return row;
        })
        .filter((row) => !!row.relationshipName || !!row.childObject),
    };

    return payload;
  }

  emitDataSourceChange(dataSources = this.dataSources) {
    const dataSource = this.buildDataSourcePayload(dataSources);
    this.dispatchEvent(
      new CustomEvent("datasourcechange", {
        detail: { dataSource },
      }),
    );
  }

  get filteredDataSources() {
    const term = (this.searchTerm || "").trim().toLowerCase();
    const activeId = this.editorDraft?.id;

    const visible = !term
      ? this.dataSources
      : this.dataSources.filter((ds) => {
          const haystack =
            `${ds.label || ""} ${ds.objectApiName || ""} ${(ds.selectedKeys || []).join(" ")}`.toLowerCase();
          return haystack.includes(term);
        });

    return visible.map((ds) => ({
      ...ds,
      objectLabel:
        ds.type === "related"
          ? `${ds.objectApiName || "Child Object"}${ds.relationshipName ? ` (Relationship: ${ds.relationshipName})` : ""}`
          : ds.objectApiName || "Object not selected",
      keyCountLabel: `${(ds.selectedKeys || []).length} field${
        (ds.selectedKeys || []).length === 1 ? "" : "s"
      }`,
      rowClass:
        ds.id === activeId
          ? "border border-blue-300 bg-blue-50 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4"
          : "bg-white border border-gray-100 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4",
    }));
  }

  get hasFilteredDataSources() {
    return this.filteredDataSources.length > 0;
  }

  get hasObjectSuggestions() {
    return this.filteredObjectOptions.length > 0;
  }

  get hasEditorSelection() {
    return !!this.editorDraft;
  }

  get isEditorObjectDisabled() {
    return this.editorDraft?.type === "related";
  }

  get filteredEditorKeyOptions() {
    const options = this.editorKeyOptions || [];
    const term = (this.editorFieldSearch || "").trim().toLowerCase();
    if (!term) {
      return options;
    }

    const selected = new Set(this.editorDraft?.selectedKeys || []);
    return options.filter((opt) => {
      if (selected.has(opt.value)) {
        return true;
      }

      const label = String(opt.label || "").toLowerCase();
      const value = String(opt.value || "").toLowerCase();
      return label.includes(term) || value.includes(term);
    });
  }

  /**
   * Items displayed in the "Selected Fields" panel for the primary editor.
   * Resolves a user-friendly label from the field cache (or falls back to the path).
   */
  get selectedKeyItems() {
    const keys = this.editorDraft?.selectedKeys || [];
    // Build a label lookup from editorKeyOptions (flat list cached for current object).
    // For cross-object paths (e.g. Account.Name) the cache won't have an entry;
    // fall back to the path itself as label.
    const labelMap = new Map(
      (this.editorKeyOptions || []).map((o) => [o.value, o.label]),
    );
    const activeSet = new Set(this.activeSelectedPaths);
    return keys.map((path) => {
      const isActive = activeSet.has(path);
      return {
        path,
        label: labelMap.get(path) || path,
        isActive,
        rowClass: isActive
          ? "nfs-selected-item nfs-selected-item-active"
          : "nfs-selected-item",
      };
    });
  }

  get hasSelectedKeys() {
    return (this.editorDraft?.selectedKeys || []).length > 0;
  }

  get isMoveUpDisabled() {
    if (!this.activeSelectedPath) return true;
    const keys = this.editorDraft?.selectedKeys || [];
    return keys.indexOf(this.activeSelectedPath) <= 0;
  }

  get isMoveDownDisabled() {
    if (!this.activeSelectedPath) return true;
    const keys = this.editorDraft?.selectedKeys || [];
    const idx = keys.indexOf(this.activeSelectedPath);
    return idx < 0 || idx >= keys.length - 1;
  }

   /** → button: disabled when no available field is highlighted */
  get isAddDisabled() {
    return (this.activeAvailablePaths || []).length === 0;
  }

  /** ← button: disabled when no selected field is highlighted */
  get isRemoveDisabled() {
    return !this.activeSelectedPaths.length;
  }

  get isMultipleScope() {
    return this.recordScope === "Multiple";
  }


  get showListPanel() {
    return !this.showEditorPanel;
  }

  get showEditorPanel() {
    return this.editorOnlyMode || !!this.editorDraft;
  }

  get primaryDataSource() {
    return this.dataSources.find((ds) => ds.type === "primary");
  }

  get primaryObjectLabel() {
    const primary = this.primaryDataSource;
    return primary ? primary.objectApiName : "";
  }

  get primarySelectedKeys() {
    const primary = this.primaryDataSource;
    return primary ? primary.selectedKeys || [] : [];
  }

  get relatedDataSourcesFormatted() {
    const related = this.dataSources.filter((ds) => ds.type !== "primary");
    const activeId = this.editorDraft?.id;

    return related.map((ds) => ({
      ...ds,
      roleLabel: this.getRoleLabel(ds.role, ds.relationshipName),
      objectLabel: `${ds.objectApiName || "Child Object"}${ds.relationshipName ? ` (Relationship: ${ds.relationshipName})` : ""}`,
      keyCountLabel: `${(ds.selectedKeys || []).length} field${
        (ds.selectedKeys || []).length === 1 ? "" : "s"
      }`,
      queryAlias: this.isMultipleScope ? (ds.tag || "") : (ds.relationshipName || ""),
      hasQueryAlias: this.isMultipleScope ? !!(ds.tag || "").trim() : !!ds.relationshipName,
      rowClass:
        ds.id === activeId
          ? "border border-blue-300 bg-blue-50 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4"
          : "bg-white border border-gray-100 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4",
    }));
  }

  get hasRelatedDataSources() {
    return this.relatedDataSourcesFormatted.length > 0;
  }

  _getDsAlias(ds) {
    // tag maps to Alias__c (the canonical alias used by DocIntentQueryPlanner).
    // relationshipName maps to RelationshipName__c (the SF relationship or lookup field).
    // Always prefer tag so NestedChild.parentAlias matches the stored Alias__c.
    return ds.tag || ds.relationshipName || "";
  }

  get treeOrderedRelatedDataSources() {
    const related = this.dataSources.filter((ds) => ds.type !== "primary");
    const activeId = this.editorDraft?.id;

    const roots = related.filter(
      (ds) => ds.role !== "NestedChild" || !ds.parentAlias,
    );
    const nestedChildren = related.filter(
      (ds) => ds.role === "NestedChild" && !!ds.parentAlias,
    );

    const childrenByParentAlias = new Map();
    nestedChildren.forEach((ds) => {
      const key = (ds.parentAlias || "").toLowerCase();
      if (!childrenByParentAlias.has(key)) {
        childrenByParentAlias.set(key, []);
      }
      childrenByParentAlias.get(key).push(ds);
    });

    const ordered = [];

    const addWithChildren = (ds, depth) => {
      ordered.push({ ...ds, _depth: depth });
      const alias = this._getDsAlias(ds).toLowerCase();
      const children = childrenByParentAlias.get(alias) || [];
      childrenByParentAlias.delete(alias);
      children.forEach((child) => addWithChildren(child, depth + 1));
    };

    roots.forEach((ds) => addWithChildren(ds, 0));

    // Orphaned nested children (parent removed)
    childrenByParentAlias.forEach((children) => {
      children.forEach((ds) => ordered.push({ ...ds, _depth: 1 }));
    });

    return ordered.map((ds) => ({
      ...ds,
      roleLabel: this.getRoleLabel(ds.role, ds.relationshipName),
      objectLabel:
        ds.role === "NestedChild"
          ? `${ds.objectApiName || "Child Object"}${ds.lookupField ? ` (via ${ds.lookupField})` : ""}`
          : `${ds.objectApiName || "Child Object"}${ds.relationshipName ? ` (Relationship: ${ds.relationshipName})` : ""}`,
      keyCountLabel: `${(ds.selectedKeys || []).length} field${
        (ds.selectedKeys || []).length === 1 ? "" : "s"
      }`,
      // For NestedChild, relationshipName holds the lookup field — always use tag for the alias badge.
      queryAlias:
        ds.role === "NestedChild"
          ? (ds.tag || "")
          : this.isMultipleScope
            ? (ds.tag || "")
            : (ds.relationshipName || ""),
      hasQueryAlias:
        ds.role === "NestedChild"
          ? !!(ds.tag || "").trim()
          : this.isMultipleScope
            ? !!(ds.tag || "").trim()
            : !!ds.relationshipName,
      indentStyle: ds._depth > 0 ? `margin-left:${ds._depth * 24}px` : "",
      isAddChildOpen: ds.id === this.addChildForDsId,
      isAddChildDisabled: ds._depth >= 4,
      rowClass:
        ds.id === activeId
          ? "border border-blue-300 bg-blue-50 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4"
          : "bg-white border border-gray-100 rounded-2xl shadow-sm px-4 py-3 flex items-start justify-between gap-4",
    }));
  }

  get filteredAddChildRelationships() {
    const term = (this.addChildSearch || "").trim().toLowerCase();
    if (!term) return this.addChildRelationships;
    return this.addChildRelationships.filter(
      (r) =>
        (r.label || "").toLowerCase().includes(term) ||
        (r.apiName || "").toLowerCase().includes(term) ||
        (r.lookupField || "").toLowerCase().includes(term),
    );
  }

  get hasAddChildResults() {
    return this.filteredAddChildRelationships.length > 0;
  }

  get showAddChildSearchPrompt() {
    return (
      !!this.addChildForDsId &&
      !this.addChildLoading &&
      !this.addChildRelationships.length &&
      !(this.addChildSearch || "").trim()
    );
  }

  get showAddChildNoResults() {
    return (
      !!this.addChildForDsId &&
      !this.addChildLoading &&
      !!(this.addChildSearch || "").trim() &&
      !this.hasAddChildResults
    );
  }

  handleAddChild(event) {
    event.stopPropagation();
    const id = event.currentTarget.dataset.id;
    if (this.addChildForDsId === id) {
      this.addChildForDsId = null;
      return;
    }
    this.addChildForDsId = id;
    this.addChildSearch = "";
    this.addChildRelationships = [];
    const ds = this.dataSources.find((d) => d.id === id);
    if (ds && ds.objectApiName) {
      this.loadAddChildRelationships(ds.objectApiName);
    }
  }

  async loadAddChildRelationships(objectApiName) {
    this.addChildLoading = true;
    try {
      const rels = await getChildRelationships({ objectApiName });
      this.addChildRelationships = (rels || [])
        .filter((rel) => !!rel.childObject)
        .map((rel) => ({
          label: this.extractChildLabel(rel.label, rel.childObject),
          apiName: String(rel.childObject),
          relationshipName: rel.relationshipName || "",
          lookupField: rel.field || "",
        }));
    } catch (e) {
      this.addChildRelationships = [];
      console.error("Error loading child relationships:", e);
    } finally {
      this.addChildLoading = false;
    }
  }

  handleAddChildSearchChange(event) {
    let value = "";
    if (event.detail && event.detail.value !== undefined) {
      value = event.detail.value;
    } else if (event.target && event.target.value !== undefined) {
      value = event.target.value;
    }
    this.addChildSearch = value || "";
  }

  handleCancelAddChild() {
    this.addChildForDsId = null;
    this.addChildSearch = "";
    this.addChildRelationships = [];
  }

  handleConfirmAddChild(event) {
    event.preventDefault();
    const parentDsId = this.addChildForDsId;
    const apiName = event.currentTarget.dataset.apiName;
    const label = event.currentTarget.dataset.label;
    const lookupField = event.currentTarget.dataset.lookupField || "";
    // Use the Salesforce relationship name (e.g. "OpportunityLineItems") as the default
    // alias/tag so merge tokens like {{OpportunityLineItems.Name}} work immediately.
    const sfRelationshipName = event.currentTarget.dataset.relationshipName || "";

    const parentDs = this.dataSources.find((d) => d.id === parentDsId);
    if (!parentDs || !apiName) return;

    const parentAlias = this._getDsAlias(parentDs);
    if (!parentAlias) return;

    const defaultTag = sfRelationshipName || apiName;

    this.dataSourceCounter += 1;
    const newDs = {
      id: `ds_${Date.now()}_${this.dataSourceCounter}`,
      label: label || apiName,
      objectApiName: apiName,
      selectedKeys: [],
      type: "related",
      role: "NestedChild",
      // lookupField is stored in relationshipName so it gets saved to RelationshipName__c.
      relationshipName: lookupField,
      lookupField,
      parentAlias,
      tag: defaultTag,
      filterClause: "",
      orderByClause: "",
      limitClause: null,
    };

    this.dataSources = this.sanitizeDataSources([...this.dataSources, newDs]);
    this._skipNextInit = true;
    this.emitDataSourceChange();

    this.addChildForDsId = null;
    this.addChildSearch = "";
    this.addChildRelationships = [];

    this.openEditor(newDs.id);
  }

  get isEditorPrimary() {
    return this.editorDraft?.type === "primary";
  }

  get isEditorNestedChild() {
    return this.normalizeRoleValue(this.editorDraft?.role) === "NestedChild";
  }

  // Create New Data Source panel

  get roleOptions() {
    return [
      { label: "-- Select Role --", value: "" },
      { label: "Child Query", value: "ChildQuery" },
      { label: "Unrelated", value: "Unrelated" },
    ];
  }

  get newDsRoleSelected() {
    return !!this.newDsRole;
  }

  get hasNewDsSearchTerm() {
    return !!(this.newDsSearch || "").trim();
  }

  get filteredNewDsObjects() {
    const term = (this.newDsSearch || "").trim().toLowerCase();
    if (!term) return [];
    // Spread into fresh plain objects so Locker Service (Aura .app context) does
    // not attempt a second proxy wrap on already-proxied @track items, which
    // causes "Invalid value used as weak map key" during for:each rendering.
    return this.newDsObjects
      .filter(
        (o) =>
          (o.label || "").toLowerCase().includes(term) ||
          (o.apiName || "").toLowerCase().includes(term),
      )
      .map((o) => ({ ...o }));
  }

  get hasNewDsResults() {
    return this.filteredNewDsObjects.length > 0;
  }

  get showNewDsSearchPrompt() {
    return (
      this.newDsRoleSelected && !this.newDsLoading && !this.hasNewDsSearchTerm
    );
  }

  get showNewDsNoResults() {
    return (
      this.newDsRoleSelected &&
      !this.newDsLoading &&
      this.hasNewDsSearchTerm &&
      !this.hasNewDsResults
    );
  }

  handleCreateNewDataSource() {
    this.showNewDsPanel = !this.showNewDsPanel;
    if (this.showNewDsPanel) {
      // Reset panel
      this.newDsRole = "";
      this.newDsSearch = "";
      this.newDsObjects = [];
    }
  }

  handleNewDsRoleChange(event) {
    this.newDsRole = event.detail.value;
    this.newDsSearch = "";
    this.newDsObjects = [];
    if (!this.newDsRole) {
      return;
    }
    this.loadObjectsByRole(this.newDsRole);
  }

  async loadObjectsByRole(role) {
    const primaryDs = this.dataSources.find((ds) => ds.type === "primary");
    if (!primaryDs || !primaryDs.objectApiName) {
      this.newDsObjects = [];
      return;
    }
    const normalizedRole = this.normalizeRoleValue(role);
    this.newDsLoading = true;
    try {
      if (normalizedRole === "ChildQuery") {
        const rels = await getChildRelationships({
          objectApiName: primaryDs.objectApiName,
        });
        this.newDsObjects = (rels || [])
          .filter((rel) => !!rel.childObject) // skip relationships with no resolvable child object
          .map((rel) => ({
            label: this.extractChildLabel(rel.label, rel.childObject),
            apiName: String(rel.childObject),           // guaranteed non-null by filter above
            relationshipName: rel.relationshipName || "", // Salesforce returns null for some system relationships; null causes WeakMap.set(null) crash in LWC reactive engine (typeof null === "object")
            role: "ChildQuery",
            roleLabel: this.getRoleLabel("ChildQuery", rel.relationshipName),
          }));
        return;
      }

      if (normalizedRole === "ParentLookup") {
        const rels = await getParentRelationships({
          objectApiName: primaryDs.objectApiName,
        });
        // getParentRelationships returns RelationshipOption list with the correct SOQL
        // relationship name (e.g. 'Account' for standard lookup, 'Contact__r' for custom).
        // Standard objects do not use __r; isCustom on the referenced object is not used
        // here because getRelationshipName() already returns the correct SOQL name.
        this.newDsObjects = (rels || [])
          .filter((rel) => !!rel.relationshipName && !!rel.childObject)
          .map((rel) => ({
            label: this.extractChildLabel(rel.label, rel.childObject),
            apiName: String(rel.childObject),
            relationshipName: rel.relationshipName || "",
            role: "ParentLookup",
            roleLabel: this.getRoleLabel("ParentLookup", rel.relationshipName),
          }));
        return;
      }

      const objects = await getObjectsByRole({
        primaryObjectApiName: primaryDs.objectApiName,
        role: normalizedRole,
      });
      this.newDsObjects = (objects || []).map((o) => ({
        label: o.label || "",        // guard null - WeakMap crash if left as null
        apiName: o.apiName || "",    // guard null
        relationshipName: "",
        role: "Unrelated",
        roleLabel: this.getRoleLabel("Unrelated"),
        isCustom: !!o.isCustom,      // coerce to boolean primitive
      }));
    } catch (error) {
      this.newDsObjects = [];
      console.error("Error loading objects by role:", error);
    } finally {
      this.newDsLoading = false;
    }
  }

  handleNewDsSearchChange(event) {
    let value = "";
    if (event.detail && event.detail.value !== undefined) {
      value = event.detail.value;
    } else if (event.target && event.target.value !== undefined) {
      value = event.target.value;
    }
    this.newDsSearch = value || "";
  }

  handleAddNewDs(event) {
    event.preventDefault();
    const apiName = event.currentTarget.dataset.apiName;
    const label = event.currentTarget.dataset.label;
    const relationshipName = event.currentTarget.dataset.relationshipName || "";
    const role = this.normalizeRoleValue(this.newDsRole, relationshipName);
    if (!apiName) return;

    // Check if already added (tag distinguishes multiple queries on the same relationship).
    // For ChildQuery the meaningful identifier is the relationship name, not the child object,
    // so use relationshipName as the default tag. For Unrelated, fall back to apiName.
    const defaultTag = role === "ChildQuery" ? relationshipName : apiName;
    const alreadyExists = this.isDuplicateRelatedSource(
      apiName,
      relationshipName,
      role,
      defaultTag,
    );
    if (alreadyExists) return;

    this.dataSourceCounter += 1;
    const newDs = {
      id: `ds_${Date.now()}_${this.dataSourceCounter}`,
      label: label || apiName,
      objectApiName: apiName,
      selectedKeys: [],
      type: "related",
      role,
      relationshipName,
      tag: defaultTag,
      filterClause: "",
      orderByClause: "",
      limitClause: null,
    };

    this.dataSources = this.sanitizeDataSources([...this.dataSources, newDs]);
    this._skipNextInit = true;
    this.emitDataSourceChange();

    // Immediately open editor for the new data source
    this.openEditor(newDs.id);

    // Close the panel
    this.showNewDsPanel = false;
  }

  isDuplicateRelatedSource(objectApiName, relationshipName, role, tag) {
    const normalizedRole = this.normalizeRoleValue(role, relationshipName);
    const normalizedTag = (tag || "").trim().toLowerCase();
    return this.dataSources.some((ds) => {
      if (ds.type !== "related") {
        return false;
      }

      const dsRole = this.normalizeRoleValue(ds.role, ds.relationshipName);
      const dsTag = (ds.tag || "").trim().toLowerCase();
      if (normalizedRole === "ChildQuery") {
        return (
          dsRole === "ChildQuery" &&
          ds.relationshipName === relationshipName &&
          !!relationshipName &&
          // A blank stored tag means the source was saved before tag support was introduced.
          // Treat it as a wildcard: any attempt to re-add the same relationship is blocked,
          // regardless of the incoming tag, to prevent duplicate queries on old templates.
          (dsTag === normalizedTag || dsTag === "")
        );
      }

      return (
        dsRole === normalizedRole &&
        ds.objectApiName === objectApiName &&
        dsTag === normalizedTag
      );
    });
  }
}