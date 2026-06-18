/**
 * DocIntent Visual Document Builder
 *
 * A drag-and-drop builder for creating structured documents (invoices, contracts, quotes, etc.)
 * that can be exported to PDF using the DocIntent engine.
 *
 * Features:
 * - LocalStorage persistence (auto-save on all changes)
 * - Drag-and-drop from sidebar to add elements at any position
 * - Up/Down buttons for reordering elements
 * - Properties panel for styling elements
 * - Real-time PDF preview generation
 *
 * Element Types:
 * - Section: Container for related content (block-level)
 * - Heading: Document/section titles with H1-H6 levels
 * - Paragraph: Block-level text content with margins
 * - Text: Inline text spans for emphasis (bold, italic, colored text within paragraphs/cells)
 * - Table: Structured tabular data with rows and cells
 * - Grid: Multi-column layout block for structured visual placement
 * - Image: Inline image node rendered as <img>
 */
import { LightningElement, api, track } from "lwc";

import { loadStyle } from "lightning/platformResourceLoader";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";
import saveTemplateImagesApex from "@salesforce/apex/ZeroExportImageService.saveTemplateImages";
import jsonToPdf from "@salesforce/apex/DocIntentJsonParser.jsonToPdf";
import getRecordDataByVersion from "@salesforce/apex/DocIntentMergeController.getRecordDataByVersion";
import getDataByQueryPlan from "@salesforce/apex/ZeroExportQueryController.getDataByQueryPlan";
import mergeTemplate from "@salesforce/apex/DocIntentMergeController.mergeTemplate";
import getObjectFields from "@salesforce/apex/DocIntentMetadataService.getObjectFields";
import resolveBuilderAppUrl from "@salesforce/apex/DocIntentMetadataService.resolveBuilderAppUrl";
import {
  errorUtils,
  templateService,
  templateVersionService,
} from "c/dataService";
import {
  GRID_DEFAULT_GAP,
  buildDefaultGridColumns,
  normalizeGridColumns,
  normalizeGridNode,
} from "c/gridUtils";
import { dnd } from "./dnd";
import { nodeHandler } from "./nodeHandler";
import { tableHandler } from "./tableHandler";
import { versionSelector } from "./versionSelector";
import { templateHandler } from "./templateHandler";

import {
  getRecordLabel,
  getTabButtonVariant,
  isTabActive,
  withVersionDropdownClasses,
} from "c/builderUiStateUtils";
import { serializeToPdfCss } from "c/editorUtils";

const STORAGE_KEY = "docintent_template";
const LEGACY_DEFAULT_IMAGE_URL = "https://example.com/image.png";
const DEFAULT_IMAGE_URL = "https://placehold.co/640x360/png?text=Image";
const INLINE_LINK_PLACEHOLDER_REGEX = /\[(.*?)\]/g;
const DOCUMENT_BASE_STYLE_ORDER = [
  "font-family",
  "font-size",
  "color",
  "margin",
  "padding",
];
const TEMPLATE_CATEGORY_OPTIONS = ["Invoice", "Contract", "Quote", "Others"];
const PREVIEW_AUTO_REFRESH_DELAY_MS = 1000;
const LABEL_AUTO_REFRESH = "Auto Refresh";
const LABEL_AUTO_REFRESH_ON_TITLE =
  "Auto Refresh: On — preview updates automatically when the document changes. Click to disable.";
const LABEL_AUTO_REFRESH_OFF_TITLE =
  "Auto Refresh: Off — preview only updates when you click Preview. Click to enable.";

function styleMapToCss(styleMap, orderedKeys = []) {
  if (!styleMap || typeof styleMap !== "object") {
    return "";
  }

  const keysInOrder = [];
  const seen = new Set();

  orderedKeys.forEach((key) => {
    if (Object.prototype.hasOwnProperty.call(styleMap, key)) {
      keysInOrder.push(key);
      seen.add(key);
    }
  });

  Object.keys(styleMap).forEach((key) => {
    if (!seen.has(key)) {
      keysInOrder.push(key);
    }
  });

  return keysInOrder
    .map((key) => {
      const value = styleMap[key];
      if (value === null || value === undefined || value === "") {
        return "";
      }
      return `${key}: ${value}`;
    })
    .filter(Boolean)
    .join("; ");
}

// Walks the serialized schema tree and stamps _css onto every styled node that doesn't
// have spacing (spacing requires parseSpacing() in the backend and can't be pre-flattened).
// This lets the backend skip parseStyle() entirely and use DocIntentStyle.fromCss() instead.
function precomputeCssForPdf(nodes) {
  if (!Array.isArray(nodes)) return;
  for (const node of nodes) {
    if (node.style && !node._css && !node.style.spacing) {
      const css = serializeToPdfCss(node.style);
      if (css) node._css = css;
    }
    if (Array.isArray(node.children)) {
      precomputeCssForPdf(node.children);
    }
  }
}

export default class ZeroExportBuilder extends LightningElement {
  // Read-only mode configuration (used when embedded in user-mode editor wrapper)
  @api readOnlyMode = false;
  @api initialDocumentNodes = null;
  @api templateContext = null;
  @api recordContext = null;
  @api overrideModeTemplateName = "";
  @api overrideRecordLabel = "";

  @track documentNodes = [];
  @track selectedNode = null;
  @track propertiesPanelTab = "properties";
  @track selectedSection = null;
  @track selectedTemplate = null;
  @track selectedCategory = "";
  @track selectedRecord = null;
  @track recordData = null;
  @track templates = [];
  @track activeTab = "editor";
  @track pageSetupJson = null;
  _pageSetupOrientationChanged = false;
  @track pendingDataSource = {
    primaryObject: "",
    primaryFields: [],
    relatedSources: [],
  };
  @track showUnsavedTemplateChangeModal = false;
  @track showActivateUnsavedModal = false;
  _activateAfterSave = false;
  @track _deactivatingTemplateId = null;
  @track showDeleteSectionModal = false;
  @track showImageUploadModal = false;
  @track _imageUploadCount = 0;
  @track imageUploadTemplateId = null;
  _imageUploadNodeId = null;
  _imageUploadSectionId = null;
  @track errorModalVisible = false;
  @track errorModalTitle = "Error";
  @track errorModalMessage = "";

  // Versions state - delegated to versionSelector
  @track versionState = versionSelector.initializeVersionState();

  // Global conditions registry — shared across all nodes in the template
  @track globalConditions = [];

  draggedType = null;
  draggedMergeFieldToken = null;
  nodeCounter = 0;
  stylesLoaded = false;
  documentBasePreviewStyle = "";
  _pendingDataSourceForSave = null;
  _savedTemplateSignatures = {};
  _pendingSectionDeleteId = null;
  _previewWindow = null;
  _previewAutoRefreshTimer = null;
  _boundHandleOutsideClick = null;
  _lastDocumentNodesRef = null;
  _autoRefreshEnabled = false;
  @track _fieldTypeByObject = {};
  _fieldTypeMap = {};
  // Tracks in-flight getObjectFields calls keyed by apiName so concurrent
  // _loadFieldTypes() invocations reuse the same Promise instead of duplicating Apex calls.
  _fieldTypeFetching = new Map();
  // Restore-from-localStorage state — cleared once _restoreTemplateSelection completes
  _restoredTemplateId = null;
  _restoredVersionId = null;
  _restoredSavedSignature = null;
  _restoredDataSource = null;
  _isRestoringSelection = false;

  get selectedVersionLabel() {
    return versionSelector.getSelectedVersionLabel(
      this.versionState.templateVersions,
      this.versionState.selectedVersionId,
    );
  }

  get isSelectedVersionActive() {
    return versionSelector.isSelectedVersionActive(
      this.versionState.templateVersions,
      this.versionState.selectedVersionId,
      this.currentTemplate?.versionId || null,
    );
  }

  get showActivateButton() {
    return versionSelector.shouldShowActivateButton(
      this.versionState.selectedVersionId,
      this.isSelectedVersionActive,
    );
  }

  get showActiveVersionBadge() {
    return (
      !!this.versionState.selectedVersionId &&
      this.isSelectedVersionActive &&
      !this.isActivating
    );
  }

  get hasUnsavedTemplateChanges() {
    return this.hasUnsavedChangesForCurrentTemplate();
  }

  get saveIndicatorLabel() {
    return this.hasUnsavedTemplateChanges ? "Unsaved" : "Saved";
  }

  get saveIndicatorVariant() {
    return this.hasUnsavedTemplateChanges ? "warning" : "neutral";
  }

  get saveIndicatorClass() {
    return this.hasUnsavedTemplateChanges
      ? "builder-save-indicator builder-save-indicator-unsaved"
      : "builder-save-indicator";
  }

  get saveIndicatorDotClass() {
    return this.hasUnsavedTemplateChanges
      ? "builder-save-dot builder-save-dot-unsaved"
      : "builder-save-dot";
  }

  // Version UI bindings
  get templateVersions() {
    return this.versionState.templateVersions;
  }

  get isVersionDropdownOpen() {
    return this.versionState.isVersionDropdownOpen;
  }

  get isActivating() {
    return this.versionState.isActivating;
  }

  toggleVersionDropdown() {
    this.versionState = versionSelector.toggleVersionDropdown(
      this.versionState,
    );
  }

  get hasOpenPreviewTab() {
    return !!(this._previewWindow && !this._previewWindow.closed);
  }

  get autoRefreshLabel() {
    return LABEL_AUTO_REFRESH;
  }

  get autoRefreshTitle() {
    return this._autoRefreshEnabled
      ? LABEL_AUTO_REFRESH_ON_TITLE
      : LABEL_AUTO_REFRESH_OFF_TITLE;
  }

  handleToggleAutoRefresh(event) {
    this._autoRefreshEnabled = event.detail.checked;
    if (!this._autoRefreshEnabled && this._previewAutoRefreshTimer) {
      clearTimeout(this._previewAutoRefreshTimer);
      this._previewAutoRefreshTimer = null;
    }
  }

  handleVersionButtonClick(event) {
    event.stopPropagation();
    this.toggleVersionDropdown();
  }

  closeVersionDropdown() {
    this.versionState = versionSelector.closeVersionDropdown(this.versionState);
  }

  connectedCallback() {
    if (!this._boundHandleOutsideClick) {
      this._boundHandleOutsideClick = this.handleOutsideClick.bind(this);
      document.addEventListener("click", this._boundHandleOutsideClick);
    }

    // Load Tailwind CSS from static resource
    if (!this.stylesLoaded) {
      loadStyle(this, docIntentStyles)
        .then(() => {
          this.stylesLoaded = true;
        })
        .catch((error) => {
          console.error("Error loading styles:", error);
        });
    }

    // Initialize templates
    this.initializeTemplates();
    this.loadDocumentBasePreviewStyle();

    // If in read-only mode, initialize from provided props (wrapper component scenario)
    if (this.readOnlyMode && this.initialDocumentNodes) {
      this.initializeFromProps();
      return;
    }

    // Load from localStorage if available
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved) {
      try {
        const parsed = JSON.parse(saved);
        // Support both old format (raw array) and new format ({ nodes, conditions })
        const rawNodes = Array.isArray(parsed) ? parsed : parsed.nodes || [];
        const rawConditions = Array.isArray(parsed)
          ? []
          : parsed.conditions || [];

        const hydratedNodes = this.hydrateBuilderNodes(rawNodes);

        // Legacy migration
        // Old snapshots may store inline visibility objects directly on nodes
        // (e.g. { conditions: [...], type: "AND" }) without a conditionId.
        // Lift these into globalConditions so they remain editable in the
        // new UI instead of being silently treated as "no condition".
        const migratedConditions = [...rawConditions.filter((c) => c && c.id)];

        const migrateVisibility = (node) => {
          const v = node && node.visibility;
          if (
            v &&
            typeof v === "object" &&
            !v.conditionId &&
            Array.isArray(v.conditions) &&
            v.conditions.length > 0
          ) {
            const newId = `cond_migrated_${Date.now()}_${Math.random()
              .toString(36)
              .slice(2, 7)}`;
            const label = v.label || "Migrated condition";
            migratedConditions.push({ id: newId, label, ...v });
            node.visibility = { conditionId: newId };
          }
          if (Array.isArray(node.children)) {
            node.children.forEach((child) => migrateVisibility(child));
          }
        };
        hydratedNodes.forEach((section) => migrateVisibility(section));
        // End migration

        // Deep clone all nodes to ensure no shared references
        this.documentNodes = hydratedNodes.map((section) =>
          this.deepCloneNode(section),
        );

        this.globalConditions = migratedConditions;

        if (!Array.isArray(parsed) && parsed.pageSetupJson) {
          this.pageSetupJson = parsed.pageSetupJson;
        }

        if (this.documentNodes.length > 0) {
          this.selectedSection = this.documentNodes[0];
          // Update nodeCounter to avoid ID collisions
          const maxId = this.findMaxNodeId(this.documentNodes);
          this.nodeCounter = maxId + 1;
        }

        // Restore template and version selection immediately so the UI never
        // shows an empty selection on refresh. The version dropdown items are
        // populated later (async) once the template list loads, but the
        // selected IDs are set here so there is no visible flash.
        if (!Array.isArray(parsed) && parsed.templateId) {
          this.selectedTemplate = parsed.templateId;
          this._restoredTemplateId = parsed.templateId;
          this._restoredVersionId = parsed.versionId || null;
          this._restoredSavedSignature = parsed.savedSignature || null;
          this._restoredDataSource = parsed.dataSource || null;
          // Suppress the saved/unsaved indicator until _restoreTemplateSelection
          // sets the correct server-saved baseline. Without this guard the
          // indicator compares against an auto-baseline built with emptyDataSource()
          // (templates list is still empty at this point).
          this._isRestoringSelection = true;
          if (parsed.versionId) {
            this.versionState = {
              ...this.versionState,
              selectedVersionId: parsed.versionId,
            };
          }
        }
      } catch (error) {
        console.error("Error loading from localStorage:", error);
        this.initializeDefaultSection();
      }
    } else {
      this.initializeDefaultSection();
    }
  }

  disconnectedCallback() {
    // Clear any pending preview refresh timer to prevent callbacks after teardown
    if (this._previewAutoRefreshTimer) {
      clearTimeout(this._previewAutoRefreshTimer);
      this._previewAutoRefreshTimer = null;
    }

    if (this._boundHandleOutsideClick) {
      document.removeEventListener("click", this._boundHandleOutsideClick);
      this._boundHandleOutsideClick = null;
    }
  }

  /**
   * Initialize builder from props when embedded in read-only mode (e.g., user-mode editor wrapper).
   * Sets document nodes, template context, and record context from parent component.
   */
  initializeFromProps() {
    if (this.initialDocumentNodes && Array.isArray(this.initialDocumentNodes)) {
      const hydratedNodes = this.hydrateBuilderNodes(this.initialDocumentNodes);

      // Reassign fresh IDs to all nodes
      this.nodeCounter = 0;
      this.documentNodes = hydratedNodes.map((node) => {
        const cloned = this.deepCloneNode(node);
        return this.reassignNodeIds(cloned);
      });

      if (this.documentNodes.length > 0) {
        this.selectedSection = this.documentNodes[0];
      }
    } else {
      this.initializeDefaultSection();
    }

    // Apply template context if provided
    if (this.templateContext) {
      this.versionState.selectedVersionId =
        this.templateContext.versionId || null;
      if (this.templateContext.dataSource) {
        this.pendingDataSource = { ...this.templateContext.dataSource };
      }
    }

    // Apply record context if provided
    if (this.recordContext) {
      this.recordData = this.recordContext;
      this.selectedRecord = {
        id: this.overrideRecordLabel || "Record",
        label: this.overrideRecordLabel || "Record",
      };
    }
  }

  initializeTemplates() {
    this.refreshTemplatesFromServer();
  }

  renderedCallback() {
    if (!this._autoRefreshEnabled) return;
    if (!this.hasOpenPreviewTab) return;
    // Only proceed when documentNodes reference has actually changed
    const changed = this.documentNodes !== this._lastDocumentNodesRef;
    if (!changed) return;
    this._lastDocumentNodesRef = this.documentNodes;
    // Debounce: cancel any pending refresh, schedule a new one
    if (this._previewAutoRefreshTimer) {
      clearTimeout(this._previewAutoRefreshTimer);
    }
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    this._previewAutoRefreshTimer = setTimeout(() => {
      this._previewAutoRefreshTimer = null;
      if (this.hasOpenPreviewTab) {
        this._openOrRefreshPreview({ focusTab: false });
      }
    }, PREVIEW_AUTO_REFRESH_DELAY_MS);
  }

  async loadDocumentBasePreviewStyle() {
    try {
      const baseStyle = await getStyleByKey({ key: "document.base" });
      this.documentBasePreviewStyle = styleMapToCss(
        baseStyle,
        DOCUMENT_BASE_STYLE_ORDER,
      );
    } catch (error) {
      console.error("Error loading document base preview style:", error);
      this.documentBasePreviewStyle = "";
    }
  }

  /**
   * Show error modal with title and message
   * @param {string} title - Error title
   * @param {string} message - Error message
   */
  showError(title, message) {
    this.errorModalTitle = title;
    this.errorModalMessage = message;
    this.errorModalVisible = true;
  }

  /**
   * Close error modal
   */
  handleErrorModalClose() {
    this.errorModalVisible = false;
    this.errorModalTitle = "Error";
    this.errorModalMessage = "";
  }

  /**
   * Hydrate nodes from version body
   * Called by versionSelector when version is selected
   */
  async hydrateAndApplyVersionNodes(versionId, body) {
    // Clear stale record data — new version may have different TDS fields
    this.recordData = null;

    try {
      if (body) {
        const parsed = JSON.parse(body);
        const hydratedNodes = this.hydrateBuilderNodes(parsed.nodes || []);
        this.nodeCounter = 0;
        this.documentNodes = hydratedNodes.map((node) => {
          const cloned = this.deepCloneNode(node);
          return this.reassignNodeIds(cloned);
        });
        this.globalConditions = Array.isArray(parsed.conditions)
          ? parsed.conditions.filter((c) => c && c.id)
          : [];
        const newDataSource = this.normalizeDataSource(parsed.dataSource || {});
        const template = this.currentTemplate;
        if (template) {
          template.dataSource = newDataSource;
        }

        // Restore page setup state from the saved schema so the Page Setup
        // tab reflects the version's configuration and PDF generation uses it.
        if (parsed.pageSetup) {
          this.pageSetupJson = this._parserFormatToUiJson(parsed.pageSetup);
          const psComp = this.template.querySelector(
            "c-zero-export-page-setup",
          );
          if (psComp) {
            psComp.setPageSetup(this.pageSetupJson);
          }
        } else {
          this.pageSetupJson = null;
        }

        if (this.documentNodes.length === 0) {
          this.initializeDefaultSection();
        } else {
          this.selectedSection = this.documentNodes[0] || null;
          this.selectedNode = null;
          this.saveToStorage();
        }
      }
    } catch (err) {
      console.error("Error hydrating version", err);
    }
  }

  async selectVersion(versionId, closeDropdown = true) {
    this.versionState = await versionSelector.selectVersion(
      this.versionState,
      versionId,
      closeDropdown,
      (selectedVersionId, body) =>
        this.hydrateAndApplyVersionNodes(selectedVersionId, body),
    );
    // saveToStorage() inside hydrateAndApplyVersionNodes fires before
    // this.versionState is assigned, so it captures the previous version ID.
    // Re-save now that versionState holds the correct selectedVersionId.
    this.saveToStorage();
    // The freshly-loaded content is the server-saved state for this version.
    // Reset the baseline so the indicator correctly reflects "Saved" after load.
    this.markTemplateSavedSignature(this.selectedTemplate);
  }

  async handleVersionSelect(event) {
    await this.selectVersion(event.currentTarget.dataset.id, true);
  }

  async handleVersionDropdownChange(event) {
    await this.selectVersion(event.detail.value, true);
  }

  get templateVersionsAsDropdownOptions() {
    return (this.versionState.templateVersions || []).map((v) => ({
      value: v.versionId,
      label: v.name,
      description: v.description || "",
      badge: v.isActive ? "Active" : "",
      badgeVariant: "success",
      itemClass: `dropdown-item${v.versionId === this.versionState.selectedVersionId ? " dropdown-item--selected" : ""}`,
    }));
  }

  async handleActivateVersion() {
    if (this.hasUnsavedChangesForCurrentTemplate()) {
      this.showActivateUnsavedModal = true;
      return;
    }
    await this._doActivateVersion();
  }

  handleCancelActivateUnsaved() {
    this.showActivateUnsavedModal = false;
  }

  async handleDiscardAndActivate() {
    this.showActivateUnsavedModal = false;
    await this._doActivateVersion();
  }

  async handleSaveAndActivate() {
    this.showActivateUnsavedModal = false;
    const t = this.currentTemplate;
    await this.saveCurrentTemplate(
      t?.name || "",
      t?.templateKey || "",
      t?.description || "",
      this.isSelectedVersionActive ? "clone" : "update",
      true,
      t?.dataSource?.primaryObject || t?.templateType || "",
      t?.category || "",
      null,
      t?.recordScope || "Single",
    );
  }

  async _doActivateVersion() {
    try {
      const currentTemplate = this.currentTemplate;
      this.versionState = await versionSelector.handleActivateVersion(
        this.versionState,
        currentTemplate?.templateRecordId,
        async (versionId) => {
          await this.selectVersion(versionId, false);
          this.markTemplateSavedSignature(this.selectedTemplate);
          this.saveToStorage();
        },
      );

      // autoActivateParentTemplates fires server-side when a version is activated,
      // updating Template__c.IsActive__c. Refresh the template summary list so the
      // Template Manager shows the correct active state and Deactivate button
      // immediately without requiring a page reload.
      // Re-mark the signature after refresh so the stripped summary dataSource
      // (primaryFields: []) doesn't make the editor appear dirty.
      await this.refreshTemplatesFromServer();
      this.markTemplateSavedSignature(this.selectedTemplate);
      this.saveToStorage();
    } catch (error) {
      console.error("Error activating version:", error);
      this.versionState = { ...this.versionState, isActivating: false };
      const errorMessage = this.getErrorMessage(error, "Unknown error occurred");
      this.showError(
        "Activate Version Failed",
        `Failed to activate version:\n\n${errorMessage}`,
      );
    }
  }

  get selectedNodeId() {
    return this.selectedNode?.id || "";
  }

  sectionStyleToString(styleObj) {
    if (!styleObj || typeof styleObj !== "object") return "";
    return Object.entries(styleObj)
      .map(([key, value]) => {
        if (key === "bold" || key === "italic" || key === "underline")
          return "";
        if (value && typeof value === "string") return `${key}: ${value}`;
        return "";
      })
      .filter(Boolean)
      .join("; ");
  }

  get sectionNodesForDisplay() {
    return nodeHandler.buildSectionNodesForDisplay(
      this.documentNodes,
      this.selectedNode?.id,
      this.documentBasePreviewStyle,
      (styleObj) => this.sectionStyleToString(styleObj),
    );
  }

  get templateOptions() {
    const sourceTemplates = this.filteredTemplates;
    return [
      { label: "-- Create New --", value: "" },
      ...sourceTemplates.map((t) => ({
        label: t.category ? `${t.name}-${t.category}` : t.name,
        value: t.id,
      })),
    ];
  }

  get filteredTemplates() {
    return this.templates;
  }

  get templatesForManager() {
    return this.filteredTemplates;
  }

  get saveTemplateCategoryOptions() {
    return TEMPLATE_CATEGORY_OPTIONS.map((category) => ({
      label: category,
      value: category,
    }));
  }

  get defaultTemplateCategory() {
    return this.currentTemplate?.category || this.selectedCategory || "";
  }

  get showRecordSelector() {
    // Show record selector if we have a template OR if we're in override mode
    return !!this.currentTemplate || this.isOverrideMode;
  }

  get recordLabel() {
    return getRecordLabel(this.selectedRecord);
  }

  get isEditorTab() {
    return isTabActive(this.activeTab, "editor");
  }

  get isDataSourceTab() {
    return isTabActive(this.activeTab, "datasource");
  }

  get isTemplatesTab() {
    return isTabActive(this.activeTab, "templates");
  }

  get isPageSetupTab() {
    return isTabActive(this.activeTab, "pageSetup");
  }

  get hasTemplateSelected() {
    return !!this.selectedTemplate;
  }

  get currentTemplate() {
    if (!this.selectedTemplate) {
      return null;
    }
    return this.templates.find((t) => t.id === this.selectedTemplate);
  }

  get currentTemplateRecordId() {
    return this.currentTemplate?.templateRecordId || null;
  }

  get currentVersionId() {
    return this.versionState?.selectedVersionId || null;
  }

  get currentRecordScope() {
    return this.currentTemplate?.recordScope || "Single";
  }

  get currentDataSource() {
    const template = this.currentTemplate;
    if (template?.dataSource) {
      return this.normalizeDataSource(template.dataSource);
    }

    if (!template && this.pendingDataSource) {
      return this.normalizeDataSource(this.pendingDataSource);
    }

    if (template?.templateType) {
      return this.normalizeDataSource({
        primaryObject: template.templateType,
        primaryFields: [],
        relatedSources: [],
      });
    }

    return this.emptyDataSource();
  }

  get primaryObjectSearchFields() {
    const primaryFields = this.currentDataSource?.primaryFields;
    if (!Array.isArray(primaryFields)) {
      return [];
    }

    return primaryFields
      .map((field) => {
        if (typeof field === "string") {
          return field;
        }

        return field?.path || "";
      })
      .filter(Boolean);
  }

  emptyDataSource() {
    return {
      primaryObject: "",
      primaryFields: [],
      relatedSources: [],
    };
  }

  normalizeDataSource(dataSource) {
    if (!dataSource || typeof dataSource !== "object") {
      return this.emptyDataSource();
    }

    const normalizedPrimaryFields = Array.isArray(dataSource.primaryFields)
      ? dataSource.primaryFields
          .map((field) => {
            if (typeof field === "string") {
              return { path: field, alias: field };
            }
            if (field && typeof field === "object" && field.path) {
              return {
                path: field.path,
                alias: field.alias || field.path,
              };
            }
            return null;
          })
          .filter(Boolean)
      : [];

    const normalizedRelatedSources = Array.isArray(dataSource.relatedSources)
      ? dataSource.relatedSources.map((source) => {
          const row = {
            label: source?.label || "",
            tag: source?.tag || null,
            relationshipName: source?.relationshipName || "",
            childObject:
              source?.childObject ||
              source?.objectApiName ||
              source?.relationshipName ||
              "",
            role: source?.role || "",
            fields: Array.isArray(source?.fields) ? [...source.fields] : [],
            filterClause: source?.filterClause || null,
            orderByClause: source?.orderByClause || null,
            limitClause: source?.limitClause || null,
          };
          if (source?.parentAlias) {
            row.parentAlias = source.parentAlias;
          }
          return row;
        })
      : [];

    return {
      primaryObject: dataSource.primaryObject || "",
      primaryTag: dataSource.primaryTag || null,
      primaryFilterClause: dataSource.primaryFilterClause || null,
      primaryOrderByClause: dataSource.primaryOrderByClause || null,
      primaryLimitClause: dataSource.primaryLimitClause || null,
      primaryFields: normalizedPrimaryFields,
      relatedSources: normalizedRelatedSources,
    };
  }

  /**
   * Build available merge tokens using the current data source schema.
   * This provides autocomplete suggestions for the user as they type {{
   */
  get availableMergeTokens() {
    const ds = this.currentDataSource;
    const tokens = [];

    if (!ds) {
      return tokens;
    }

    // Add primary object fields
    if (ds.primaryObject) {
      tokens.push({
        objectName: ds.primaryObject,
        apiName: ds.primaryObject,
        fields: Array.isArray(ds.primaryFields)
          ? ds.primaryFields.map((f) => (typeof f === "object" ? f.path : f))
          : [],
        fieldTypes: ds.primaryFieldTypeMap || {},
      });
    }

    // Add related object fields
    if (Array.isArray(ds.relatedSources)) {
      const NUMERIC_SF_TYPES = new Set(["currency", "double", "integer", "percent"]);
      ds.relatedSources.forEach((source) => {
        // For NestedChild, relationshipName stores the lookup field API name (e.g. "OpportunityId"),
        // not the alias. Use tag as the token prefix so tokens match the result map key.
        const tokenPrefix =
          source.role === "NestedChild"
            ? source.tag || source.relationshipName || ""
            : source.relationshipName || "";
        if (tokenPrefix) {
          const sourceFields = Array.isArray(source.fields) ? source.fields : [];
          const apiName = source.childObject || tokenPrefix;
          const byField = this._fieldTypeByObject[apiName] || {};
          const numericFields = sourceFields.filter((f) =>
            NUMERIC_SF_TYPES.has(String(byField[f] || "").toLowerCase()),
          );
          const aggFields = [
            "count",
            ...numericFields.flatMap((f) => [
              `sum(${f})`,
              `avg(${f})`,
              `min(${f})`,
              `max(${f})`,
            ]),
          ];
          tokens.push({
            objectName: tokenPrefix,
            // childObject is the real API name; tokenPrefix is the alias used in merge tokens.
            apiName,
            fields: [...sourceFields, ...aggFields],
            fieldTypes: source.fieldTypeMap || {},
          });
        }
      });
    }

    return tokens;
  }

  get editorTabVariant() {
    return getTabButtonVariant(this.activeTab, "editor");
  }

  get dataSourceTabVariant() {
    return getTabButtonVariant(this.activeTab, "datasource");
  }

  get templatesTabVariant() {
    return getTabButtonVariant(this.activeTab, "templates");
  }

  get isOverrideMode() {
    return this.readOnlyMode;
  }

  get saveButtonLabel() {
    return this.readOnlyMode ? "Save Override" : "Save";
  }

  get builderTabItems() {
    const tabs = [
      { label: "Document Editor", value: "editor" },
      { label: "Data Sources", value: "datasource" },
    ];
    if (!this.isOverrideMode) {
      tabs.push({ label: "Templates", value: "templates" });
      tabs.push({ label: "Page Setup", value: "pageSetup" });
    }
    return tabs;
  }

  get propertiesPanelPropertiesTabVariant() {
    return getTabButtonVariant(this.propertiesPanelTab, "properties");
  }

  get propertiesPanelMergeFieldsTabVariant() {
    return getTabButtonVariant(this.propertiesPanelTab, "merge-fields");
  }

  get editorTabClass() {
    return this.isEditorTab ? "builder-tab builder-tab-active" : "builder-tab";
  }

  get dataSourceTabClass() {
    return this.isDataSourceTab
      ? "builder-tab builder-tab-active"
      : "builder-tab";
  }

  get templatesTabClass() {
    return this.isTemplatesTab
      ? "builder-tab builder-tab-active"
      : "builder-tab";
  }

  get selectedNodeStatusText() {
    const node = this.selectedNode;
    if (!node) {
      return "No block selected";
    }

    if (node.type === "section") {
      return `${node.label || "Section"} selected`;
    }

    const typeLabels = {
      heading: "Heading",
      paragraph: "Paragraph",
      text: "Text",
      list: "List",
      table: "Table",
      grid: "Columns",
      image: "Image",
      lineBreak: "Divider",
      pageBreak: "Page Break",
      link: "Link",
    };

    const resolvedLabel = typeLabels[node.type] || node.type || "Block";
    return `${resolvedLabel} selected`;
  }

  buildTemplateStateSignature(
    nodes = this.generateJSONSchema().nodes,
    dataSource = this.normalizeDataSource(this.currentDataSource),
  ) {
    return JSON.stringify({
      nodes,
      dataSource,
    });
  }

  _signatureKey(templateId = this.selectedTemplate) {
    const versionId = this.versionState?.selectedVersionId || "";
    return `${templateId}_${versionId}`;
  }

  markTemplateSavedSignature(templateId = this.selectedTemplate) {
    if (!templateId) {
      return;
    }

    this._savedTemplateSignatures = {
      ...this._savedTemplateSignatures,
      [this._signatureKey(templateId)]: this.buildTemplateStateSignature(),
    };
  }

  hasUnsavedChangesForCurrentTemplate() {
    if (!this.selectedTemplate) {
      return false;
    }

    // While restoring from localStorage the template list is still loading,
    // so currentDataSource returns emptyDataSource(). Suppress the indicator
    // until _restoreTemplateSelection establishes the correct baseline.
    if (this._isRestoringSelection) {
      return false;
    }

    const baseline = this._savedTemplateSignatures[this._signatureKey()];
    if (!baseline) {
      this.markTemplateSavedSignature(this.selectedTemplate);
      return false;
    }

    return this.buildTemplateStateSignature() !== baseline;
  }

  async clearTemplateSelection() {
    await this.handleTemplateChange({ detail: { value: "" } });
  }

  async handleTemplateClearRequest() {
    if (!this.selectedTemplate) {
      return;
    }

    if (this.hasUnsavedChangesForCurrentTemplate()) {
      this.showUnsavedTemplateChangeModal = true;
      return;
    }

    await this.clearTemplateSelection();
  }

  handleCancelTemplateClear() {
    this.showUnsavedTemplateChangeModal = false;
  }

  async handleDiscardTemplateClear() {
    this.showUnsavedTemplateChangeModal = false;
    await this.clearTemplateSelection();
  }

  initializeDefaultSection() {
    const defaultSection = this.createNode("section");
    defaultSection.label = "Section 1";
    this.documentNodes = [defaultSection];
    this.selectedSection = defaultSection;
    this.saveToStorage();
  }

  findMaxNodeId(nodes) {
    let maxId = 0;
    const traverse = (nodeList) => {
      nodeList.forEach((node) => {
        const normalizedId = String(node.id || "").replace("node_", "");
        const idNum = parseInt(normalizedId, 10);
        if (Number.isFinite(idNum) && idNum > maxId) {
          maxId = idNum;
        }
        if (node.children && node.children.length > 0) {
          traverse(node.children);
        }
      });
    };
    traverse(nodes);
    return maxId;
  }

  async refreshTemplatesFromServer(templatePatch = null) {
    try {
      let freshTemplates = (
        await templateService.loadTemplateSummaries()
      ).map((s) => ({
        id: s.templateId,
        templateKey: s.templateKey,
        templateRecordId: s.templateId,
        name: s.name,
        category: s.category || "",
        description: s.description || "",
        recordScope: s.recordScope || "Single",
        templateType: s.templateType || "",
        dataSource: this.normalizeDataSource({
          primaryObject: s.templateType || "",
          primaryFields: [],
          relatedSources: [],
        }),
        primaryObjectLabel: s.templateType || "HTML",
        versionId: s.versionId || null,
        nodes: [],
        _loaded: false,
        isSystem: s.isSystem || false,
        isLocked: s.isLocked || false,
        isActive: s.isActive,
        hasActiveContent: s.hasActiveContent,
      }));

      // Preserve the rich dataSource and loaded state for the currently selected
      // template. The server summary only carries a stripped dataSource
      // (primaryFields: [], relatedSources: []). Overwriting it would cause the
      // dirty-state signature to differ from the saved baseline even when the user
      // made no changes — showing UNSAVED after any refresh unrelated to the
      // current template (e.g. deactivating a different template).
      const currentlyLoaded = this.selectedTemplate
        ? this.templates.find((t) => t.id === this.selectedTemplate)
        : null;
      if (currentlyLoaded?._loaded) {
        freshTemplates = freshTemplates.map((t) => {
          if (t.id === this.selectedTemplate) {
            return {
              ...t,
              dataSource: currentlyLoaded.dataSource,
              nodes: currentlyLoaded.nodes,
              _loaded: true,
            };
          }
          return t;
        });
      }

      // Merge saved template data in the same assignment to prevent
      // an intermediate bare-data state that causes rendering artifacts.
      if (templatePatch && templatePatch.id) {
        freshTemplates = freshTemplates.map((t) => {
          if (t.id === templatePatch.id) {
            return { ...t, ...templatePatch.data };
          }
          return t;
        });
      }

      this.templates = freshTemplates;
      await this._restoreTemplateSelection();
      return this.templates;
    } catch (error) {
      console.error("Error loading templates from server:", error);
      this.templates = [];
      return this.templates;
    }
  }

  async _restoreTemplateSelection() {
    const templateId = this._restoredTemplateId;
    const versionId = this._restoredVersionId;
    if (!templateId) return;

    // Clear pending restore immediately to prevent duplicate calls
    this._restoredTemplateId = null;
    this._restoredVersionId = null;

    const template = this.templates.find((t) => t.id === templateId);
    if (!template) {
      // Template was deleted — clear the stale selection set during localStorage restore.
      this.selectedTemplate = null;
      this.versionState = versionSelector.initializeVersionState();
      this._isRestoringSelection = false;
      localStorage.removeItem(STORAGE_KEY);
      return;
    }

    this.selectedTemplate = templateId;

    if (template.category) {
      this.selectedCategory = template.category;
    }

    // Restore the version's datasource (primaryFields, relatedSources) onto
    // the template object. refreshTemplatesFromServer only populates a summary-
    // level datasource with empty fields; without this the datasource UI is
    // incomplete and saveCurrentTemplate() can write a stripped config back.
    if (this._restoredDataSource) {
      template.dataSource = this.normalizeDataSource(this._restoredDataSource);
      if (template.dataSource.primaryObject) {
        template.templateType = template.dataSource.primaryObject;
      }
      template._loaded = true;
      this._restoredDataSource = null;
    }

    if (template.templateRecordId) {
      try {
        // Fetch only to populate the dropdown list — do NOT let the server
        // override the persisted selection. fetchTemplateVersionsStateSafe
        // falls back to the active version when the requested ID isn't found,
        // which would silently switch away from the user's persisted choice.
        const { templateVersions } =
          await templateVersionService.fetchTemplateVersionsStateSafe({
            templateRecordId: template.templateRecordId,
            selectedVersionId: null,
          });
        const persistedStillExists =
          versionId && templateVersions.some((v) => v.versionId === versionId);
        const resolvedVersionId = persistedStillExists
          ? versionId
          : templateVersions.find((v) => v.isActive)?.versionId ||
            templateVersions[0]?.versionId ||
            versionId;
        this.versionState = {
          ...this.versionState,
          selectedVersionId: resolvedVersionId,
          templateVersions: withVersionDropdownClasses(
            templateVersions,
            resolvedVersionId,
          ),
        };
      } catch (error) {
        console.error("Error restoring template version selection:", error);
      }
    }

    // Restore the saved/unsaved indicator state.
    // If a server-saved signature was persisted in localStorage, reinstate it
    // so unsaved local drafts are correctly reported as "Unsaved" after refresh.
    // If none exists (template was never saved to server), mark the current
    // restored state as the baseline so the indicator starts at "Saved".
    if (this._restoredSavedSignature) {
      this._savedTemplateSignatures = {
        ...this._savedTemplateSignatures,
        [this._signatureKey(templateId)]: this._restoredSavedSignature,
      };
    } else {
      this.markTemplateSavedSignature(templateId);
    }
    this._restoredSavedSignature = null;
    // Release the suppression guard — indicator now has a correct baseline.
    this._isRestoringSelection = false;
  }

  getTemplateManager() {
    return this.template.querySelector("c-template-manager");
  }

  _collectImagePlacements() {
    const placements = [];
    const sfUrlPrefix = "/sfc/servlet.shepherd/document/download/";
    for (const section of this.documentNodes || []) {
      for (const node of section.children || []) {
        this._collectImageNode(node, placements, sfUrlPrefix);
      }
    }
    return placements;
  }

  _collectImageNode(node, placements, sfUrlPrefix) {
    if (
      node.type === "image" &&
      node.value &&
      node.value.startsWith(sfUrlPrefix)
    ) {
      const contentDocumentId = node.value
        .replace(sfUrlPrefix, "")
        .split("?")[0];
      placements.push({
        contentDocumentId,
        placementId: node.id || "",
        label: node.label || "",
      });
    }
    if (node.type === "grid" && Array.isArray(node.children)) {
      for (const col of node.children) {
        for (const child of col.children || []) {
          this._collectImageNode(child, placements, sfUrlPrefix);
        }
      }
    }
  }

  saveToStorage() {
    try {
      localStorage.setItem(
        STORAGE_KEY,
        JSON.stringify({
          nodes: this.documentNodes,
          conditions: this.globalConditions,
          templateId: this.selectedTemplate || null,
          versionId: this.versionState?.selectedVersionId || null,
          // Persist the version's datasource so primaryFields / relatedSources
          // survive a refresh without requiring a re-fetch of the version body.
          dataSource: this.currentDataSource || null,
          // Persist the server-saved signature so that after a refresh,
          // unsaved local drafts are still correctly reported as "Unsaved".
          savedSignature:
            this._savedTemplateSignatures?.[this._signatureKey()] || null,
          // Persist page setup so the Page Setup tab reflects the correct state
          // after refresh without requiring a re-fetch of the version body.
          pageSetupJson: this.pageSetupJson || null,
        }),
      );
      // In read-only mode, emit document change event to parent wrapper
      if (this.readOnlyMode) {
        this.dispatchEvent(
          new CustomEvent("documentchange", {
            detail: { nodes: this.documentNodes },
          }),
        );
      }
    } catch (error) {
      console.error("Error saving to localStorage:", error);
    }
  }

  nextNodeId() {
    return `node_${++this.nodeCounter}`;
  }

  refreshSelectedNode(nodeId = this.selectedNode?.id) {
    this.selectedNode = nodeHandler.refreshSelectedNodeState(
      this.documentNodes,
      nodeId,
      (section, selectedId) => this.findNodeInSection(section, selectedId),
      (node) => this.deepCloneNode(node),
    );
  }

  // Drag handlers
  handleDragStart(event) {
    dnd.handleDragStart(this, event);
  }

  handleMergeFieldDragStart(event) {
    dnd.handleMergeFieldDragStart(this, event);
  }

  handleMergeFieldDragEnd() {
    dnd.handleMergeFieldDragEnd(this);
  }

  buildDraggedNode() {
    return dnd.buildDraggedNode(this);
  }

  resetDraggedPayload() {
    dnd.resetDraggedPayload(this);
  }

  handleDragEnter(event) {
    dnd.handleDragEnter(this, event);
  }

  handleDragLeave(event) {
    dnd.handleDragLeave(this, event);
  }

  handleDragOver(event) {
    dnd.handleDragOver(this, event);
  }

  handleDropBetween(event) {
    dnd.handleDropBetween(this, event);
  }

  handleSectionDrop(event) {
    dnd.handleSectionDrop(this, event);
  }

  handleDrop(event) {
    dnd.handleDrop(this, event);
  }

  // Node creation
  /**
   * Create a new document node
   *
   * Element type descriptions:
   * - section: Container for grouping related content, generates <div> tag
   * - heading: Document titles/subtitles, generates <h1>-<h6> tags, supports H1-H6 levels
   * - paragraph: Block-level text with spacing, generates <p> tag, ideal for body content
   * - text: Inline text span, generates <span> tag, used for emphasis within paragraphs/cells
   *         (e.g., bold amounts in invoices, highlighted terms in contracts)
   * - link: Inline hyperlink, generates <a href="...">...</a>
   * - list: Ordered/unordered list with list items
   * - lineBreak: Explicit line break, generates <br />
   * - pageBreak: Explicit page break for multi-page documents, generates page-break element
   * - table: Structured data, generates <table> with rows and cells
   * - grid: Visual layout block, renders a dynamic multi-column structure
   * - image: Inline image, generates <img> with src + style
   */
  createNode(type) {
    return nodeHandler.createNodeDefinition(type, {
      nextNodeId: () => this.nextNodeId(),
      normalizeGridNode,
      buildDefaultGridColumns,
      gridDefaultGap: GRID_DEFAULT_GAP,
      defaultImageUrl: DEFAULT_IMAGE_URL,
    });
  }

  // Helper to create a deep clone of a node
  deepCloneNode(node) {
    return nodeHandler.deepCloneDocNode(node, {
      normalizeInlineLinks: (inlineLinks) =>
        this.normalizeInlineLinks(inlineLinks),
      cloneListItems: (items) => this.cloneListItems(items),
      deepCloneNode: (child) => this.deepCloneNode(child),
    });
  }

  // Node management
  findNodeInSection(section, nodeId) {
    return nodeHandler.findNodeInSectionNode(section, nodeId);
  }

  handleNodeSelect(event) {
    // Suppress: a column was just selected in the same event tick.
    // The retargeted click bubbles up and would overwrite the tableColumn selection.
    if (this._columnJustSelected) {
      return;
    }
    this.selectedNode = nodeHandler.handleNodeSelectState(
      this.documentNodes,
      event.detail.id,
      (section, nodeId) => this.findNodeInSection(section, nodeId),
      (node) => this.deepCloneNode(node),
    );
  }

  clearSelectedNode() {
    this.selectedNode = null;
  }

  handleOutsideClick(event) {
    if (!this.selectedNode) {
      return;
    }

    const path = event.composedPath ? event.composedPath() : [];
    const isSafe = path.some((el) => {
      if (!(el instanceof Element)) {
        return false;
      }
      const tagName = el.tagName.toUpperCase();
      if (tagName === "C-DOCUMENT-NODE") {
        return true;
      }
      if (tagName === "C-BUILDER-SIDEBAR-RIGHT") {
        return true;
      }
      if (tagName.endsWith("-MODAL")) {
        return true;
      }
      if (tagName.includes("LOOKUP")) {
        return true;
      }
      if (tagName.includes("DROPDOWN")) {
        return true;
      }
      if (
        el.closest(".builder-header") ||
        el.closest(".builder-subnav") ||
        el.closest(".palette-sidebar")
      ) {
        return true;
      }
      if (el.dataset?.selectSection === "true") {
        return true;
      }
      return false;
    });

    if (!isSafe) {
      this.clearSelectedNode();
    }
  }

  handleNodeDelete(event) {
    const { documentNodes, selectedNode } = nodeHandler.handleNodeDeleteState(
      this.documentNodes,
      event.detail.id,
      this.selectedNode,
    );

    this.documentNodes = documentNodes;
    this.selectedNode = selectedNode;
  }

  handleNodeUpdate(event) {
    const { documentNodes } = nodeHandler.handleNodeUpdateState(
      this.documentNodes,
      event.detail,
      {
        syncInlineLinksForNode: (node) => this.syncInlineLinksForNode(node),
        deepCloneNode: (node) => this.deepCloneNode(node),
        normalizeGridNode,
        normalizeGridColumns,
      },
    );

    this.documentNodes = documentNodes;

    this.saveToStorage();
    this.refreshSelectedNode(event.detail.id);
  }

  handlePropertiesUpdate(event) {
    const updatedNode = event.detail;
    if (updatedNode?.type === "tableColumn") {
      this.handleColumnUpdateConfig({ detail: updatedNode });
      return;
    }
    if (updatedNode?.type === "tableCell") {
      this.handleCellUpdateConfig({ detail: updatedNode });
      return;
    }
    const cloned = this.syncInlineLinksForNode(this.deepCloneNode(updatedNode));
    this.handleNodeUpdate({ detail: cloned });
    this.refreshSelectedNode(cloned.id);
  }

  // ===== Visibility =====

  handleVisibilityUpdate(event) {
    if (!this.selectedNode) {
      return;
    }
    const { action, condition, conditionId, inverse } = event.detail || {};
    const updatedNode = this.deepCloneNode(this.selectedNode);

    if (action === "detach") {
      updatedNode.visibility = null;
    } else if (action === "attach" && conditionId) {
      updatedNode.visibility = inverse
        ? { conditionId, inverse: true }
        : { conditionId };
    } else if (action === "update" && condition?.id) {
      // Edit in place — replace condition definition, keep node's conditionId
      this.globalConditions = this.globalConditions.map((c) => {
        return c.id === condition.id ? { ...condition } : c;
      });
      const existingCondId = updatedNode.visibility?.conditionId;
      updatedNode.visibility = existingCondId
        ? inverse
          ? { conditionId: existingCondId, inverse: true }
          : { conditionId: existingCondId }
        : null;
    } else if ((action === "create" || action === "clone") && condition) {
      const newId = this._generateConditionId();
      const newCondition = { id: newId, ...condition };
      this.globalConditions = [...this.globalConditions, newCondition];
      updatedNode.visibility = inverse
        ? { conditionId: newId, inverse: true }
        : { conditionId: newId };
    } else {
      return;
    }

    this.handleNodeUpdate({ detail: updatedNode });
    this.refreshSelectedNode(updatedNode.id);
    this._pruneUnusedConditions();
  }

  get conditionUsageCounts() {
    const counts = {};
    const walk = (nodes) => {
      if (!Array.isArray(nodes)) return;
      nodes.forEach((node) => {
        const id = node?.visibility?.conditionId;
        if (id) counts[id] = (counts[id] || 0) + 1;
        walk(node.children);
        if (Array.isArray(node.rows)) {
          node.rows.forEach((row) => {
            if (Array.isArray(row.cells)) {
              row.cells.forEach((cell) => walk(cell.children));
            }
          });
        }
      });
    };
    walk(this.documentNodes);
    return counts;
  }

  _generateConditionId() {
    return `cond_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`;
  }

  _pruneUnusedConditions() {
    if (!this.globalConditions.length) return;
    const used = new Set();
    this._collectConditionIds(this.documentNodes, used);
    this.globalConditions = this.globalConditions.filter((c) => used.has(c.id));
  }

  _collectConditionIds(nodes, idSet) {
    if (!Array.isArray(nodes)) return;
    nodes.forEach((node) => {
      if (node?.visibility?.conditionId) {
        idSet.add(node.visibility.conditionId);
      }
      this._collectConditionIds(node?.children, idSet);
      if (Array.isArray(node?.rows)) {
        node.rows.forEach((row) => {
          if (Array.isArray(row?.cells)) {
            row.cells.forEach((cell) =>
              this._collectConditionIds(cell?.children, idSet),
            );
          }
        });
      }
    });
  }

  handleCloseProperties() {
    this.selectedNode = null;
  }

  async resolveStandaloneBuilderUrl() {
    // Apex detects the actual namespace prefix from org metadata so this
    // works in managed package orgs (zeroexport) and no-namespace scratch orgs (c).
    try {
      const url = await resolveBuilderAppUrl();
      if (url) {
        return url;
      }
    } catch (e) {
      console.warn("resolveBuilderAppUrl failed, using fallback:", e);
    }
    // Local fallback: use the org domain from the current URL + /c/ path
    const u = new URL(window.location.href);
    u.pathname = "/c/docIntentBuilderApp.app";
    u.search = "";
    u.hash = "";
    return u.toString();
  }

  get isStandaloneBuilderView() {
    return window.location.pathname
      .toLowerCase()
      .includes("docintentbuilderapp.app");
  }

  get showStandaloneLaunchButton() {
    return this.isEditorTab && !this.isStandaloneBuilderView;
  }

  async handleOpenStandaloneBuilder() {
    // Open the blank tab synchronously during the click activation so browsers
    // do not treat window.open as an unsolicited popup. The URL is filled in
    // after the async Apex call resolves.
    const standaloneWindow = window.open("", "_blank");
    if (!standaloneWindow) {
      this.showError(
        "Open Builder Failed",
        "Popup was blocked. Please allow popups for this site.",
      );
      return;
    }
    try {
      const standaloneUrl = await this.resolveStandaloneBuilderUrl();
      standaloneWindow.location.href = standaloneUrl;
      standaloneWindow.focus();
    } catch (error) {
      standaloneWindow.close();
      console.error("Open standalone builder error:", error);
      const errorMessage =
        error?.body?.message || error?.message || "Unknown error occurred";
      this.showError(
        "Open Builder Failed",
        `Failed to open builder in a new screen:\n\n${errorMessage}`,
      );
    }
  }

  async handlePreviewPdf() {
    await this._openOrRefreshPreview();
  }

  async _openOrRefreshPreview({ focusTab = true } = {}) {
    let targetWindow;
    try {
      const reusingExisting = this.hasOpenPreviewTab;

      if (reusingExisting) {
        targetWindow = this._previewWindow;
      } else {
        targetWindow = window.open("", "_blank");
        if (!targetWindow) {
          throw new Error(
            "Popup was blocked. Please allow popups for this site.",
          );
        }
        this._previewWindow = targetWindow;
      }

      const blob = await this.buildPdfBlob({ useSelectedVersionBody: false });
      const url = window.URL.createObjectURL(blob);

      const templateName = this.currentTemplate?.name || "Preview";
      const safeTitle = templateName.replace(/[<>"]/g, "");
      const fileName = `${safeTitle}.pdf`;

      targetWindow.location.href = url;
      if (focusTab) {
        targetWindow.focus();
      }

      // eslint-disable-next-line @lwc/lwc/no-async-operation
      setTimeout(() => {
        try {
          targetWindow.document.title = fileName;
        } catch (e) {
          /* cross-origin guard */
        }
        window.URL.revokeObjectURL(url);
      }, 1000);
    } catch (error) {
      if (
        targetWindow &&
        !targetWindow.closed &&
        targetWindow === this._previewWindow
      ) {
        // Don't close the existing tab on error — user may have content there
        if (!this.hasOpenPreviewTab) {
          this._previewWindow = null;
        }
      }
      console.error("PDF preview error:", error);
      const errorMessage =
        error?.body?.message || error?.message || "Unknown error occurred";
      this.showError(
        "PDF Preview Failed",
        `Failed to preview PDF:\n\n${errorMessage}`,
      );
    }
  }

  async handleTemplateChange(event) {
    const templateId = event.detail.value;
    this.selectedTemplate = templateId;

    // Reset record selection when template changes
    this.selectedRecord = null;
    this.recordData = null;

    // Clear the record lookup component
    const recordLookup = this.template.querySelector("c-record-lookup");
    if (recordLookup) {
      recordLookup.clearSelection();
    }

    if (templateId) {
      // Clear conditions from the previous template before loading the new one
      this.globalConditions = [];

      const template = this.templates.find((t) => t.id === templateId);
      if (!template) {
        this.selectedTemplate = null;
        this.versionState = versionSelector.initializeVersionState();
        this.initializeDefaultSection();
        return;
      }

      if (template.category) {
        this.selectedCategory = template.category;
      }

      this.versionState.selectedVersionId = template.versionId;
      if (template.templateRecordId) {
        const { templateVersions, selectedVersionId } =
          await templateVersionService.fetchTemplateVersionsStateSafe({
            templateRecordId: template.templateRecordId,
            selectedVersionId: this.versionState.selectedVersionId,
          });
        this.versionState.selectedVersionId = selectedVersionId;
        this.versionState.templateVersions = withVersionDropdownClasses(
          templateVersions,
          selectedVersionId,
        );
      }

      // If no active version exists yet, still load the selected version body
      // (typically the first inactive version) so datasource fields are visible.
      if (!template.hasActiveContent && this.versionState.selectedVersionId) {
        await this.selectVersion(this.versionState.selectedVersionId, false);
        template._loaded = true;
        this.markTemplateSavedSignature(templateId);
        return;
      }

      // Check if template has active content before trying to load
      if (!template.hasActiveContent) {
        // Template exists but has no content uploaded yet - start with blank template
        template.nodes = [];
        template.dataSource = this.normalizeDataSource({
          primaryObject: template.templateType || "",
          primaryFields: [],
          relatedSources: [],
        });
        template._loaded = true;
      } else {
        try {
          if (!template._loaded) {
            const body = await templateService.getActiveTemplateBodyById({
              templateId: template.templateRecordId,
            });
            if (body) {
              const parsed = JSON.parse(body);
              template.nodes = this.hydrateBuilderNodes(parsed.nodes || []);
              template.dataSource = this.normalizeDataSource(
                parsed.dataSource || {
                  primaryObject: template.templateType || "",
                  primaryFields: [],
                  relatedSources: [],
                },
              );
              if (template.dataSource.primaryObject) {
                template.templateType = template.dataSource.primaryObject;
              }
              if (
                Array.isArray(parsed.conditions) &&
                parsed.conditions.length > 0
              ) {
                this.globalConditions = parsed.conditions.filter(
                  (c) => c && c.id,
                );
              }
              template._loaded = true;
            } else {
              template.nodes = [];
              template.dataSource = this.normalizeDataSource({
                primaryObject: template.templateType || "",
                primaryFields: [],
                relatedSources: [],
              });
              template._loaded = true;
            }
          }
        } catch (error) {
          console.error("Error loading template body:", error);
          template.nodes = [];
          template.dataSource = this.normalizeDataSource({
            primaryObject: template.templateType || "",
            primaryFields: [],
            relatedSources: [],
          });
        }
      }

      // Load template nodes into builder
      this.nodeCounter = 0;
      this.documentNodes = (template.nodes || []).map((node) => {
        const cloned = this.deepCloneNode(node);
        return this.reassignNodeIds(cloned);
      });

      if (this.documentNodes.length === 0) {
        this.initializeDefaultSection();
      } else {
        this.selectedSection = this.documentNodes[0] || null;
        this.selectedNode = null;
        this.saveToStorage();
      }

      // Load field-type metadata now that datasource is known
      this._loadFieldTypes();
      this.markTemplateSavedSignature(templateId);
    } else {
      // Create new blank template
      this.versionState = versionSelector.initializeVersionState();
      this.initializeDefaultSection();
      this.pendingDataSource = this.emptyDataSource();
    }
  }

  async handleCategoryChange(event) {
    const nextCategory = event.detail?.value ?? event.target?.value ?? "";

    if (this.selectedCategory === nextCategory) {
      return;
    }

    this.selectedCategory = nextCategory;

    if (!this.selectedTemplate) {
      return;
    }

    const selectedTemplate = this.templates.find(
      (template) => template.id === this.selectedTemplate,
    );

    if (!selectedTemplate) {
      return;
    }

    if (!nextCategory || selectedTemplate.category === nextCategory) {
      return;
    }

    await this.handleTemplateChange({ detail: { value: "" } });
  }

  reassignNodeIds(node) {
    const newId = `node_${++this.nodeCounter}`;
    const reassigned = { ...node, id: newId };

    if (node.children && node.children.length > 0) {
      reassigned.children = node.children.map((child) =>
        this.reassignNodeIds(child),
      );
    }

    return reassigned;
  }

  async handleRecordSelect(event) {
    const recordId = event.detail.recordId;
    if (!recordId) {
      this.selectedRecord = null;
      this.recordData = null;
      return;
    }

    // Track the selected record immediately so PDF generation can use it
    this.selectedRecord = { id: recordId, label: recordId };
    this.recordData = null;

    const versionId = this.versionState.selectedVersionId;
    if (!versionId) {
      console.error("No version selected — cannot load record data.");
      this.showError(
        "No Version Selected",
        "Please select a template version before choosing a record.",
      );
      return;
    }

    try {
      const rawData = await getRecordDataByVersion({
        templateVersionId: versionId,
        recordId: recordId,
      });
      this.recordData = JSON.parse(rawData);
    } catch (error) {
      console.error("Record load error:", error);
      this.showError(
        "Record Load Error",
        "Failed to load record data: " +
          (error?.body?.message || error?.message || "Unknown error"),
      );
    }
  }

  async handleGeneratePDF() {
    try {
      const blob = await this.buildPdfBlob({ useSelectedVersionBody: false });

      // Create download link
      const url = window.URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      const rawName = String(this.currentTemplate?.name || "document").trim();
      const safeName = rawName
        .replace(/[^a-zA-Z0-9 _-]/g, "")
        .replace(/\s+/g, "_")
        .replace(/^_+|_+$/g, "");
      link.download = `${safeName || "document"}.pdf`;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);

      // Clean up
      // eslint-disable-next-line @lwc/lwc/no-async-operation
      setTimeout(() => {
        window.URL.revokeObjectURL(url);
      }, 100);
    } catch (error) {
      console.error("PDF generation error:", error);
      const errorMessage =
        error?.body?.message || error?.message || "Unknown error occurred";
      this.showError(
        "PDF Generation Failed",
        `Failed to generate PDF:\n\n${errorMessage}`,
      );
    }
  }

  async buildPdfBlob({ useSelectedVersionBody = false } = {}) {
    let schema = null;

    const recordId = this.selectedRecord?.id;
    const versionId = this.versionState.selectedVersionId;

    if (useSelectedVersionBody && this.selectedTemplate && versionId) {
      try {
        const selectedVersionBody =
          await templateVersionService.fetchTemplateVersionBody({
            versionId,
          });
        if (selectedVersionBody) {
          schema = JSON.parse(selectedVersionBody);
        }
      } catch (versionErr) {
        console.error("Selected version body fetch failed:", versionErr);
      }
    }

    if (!schema) {
      schema = this.generateJSONSchema();
    }

    // 3-way preview logic:
    // 1. If a record is selected → fetch by record Id and merge
    // 2. Else if scope=Multiple and a query version exists → fetch by query plan and merge
    // 3. Else → render template as-is (no merge)
    if (recordId && versionId) {
      // Case 1: record selected
      if (!this.recordData) {
        try {
          const rawData = await getRecordDataByVersion({
            templateVersionId: versionId,
            recordId: recordId,
          });
          this.recordData = JSON.parse(rawData);
        } catch (fetchErr) {
          console.error("Record data re-fetch failed:", fetchErr);
        }
      }
    } else if (this.currentRecordScope === "Multiple" && versionId) {
      // Case 2: multiple scope with no record selected — always re-fetch (query-plan based)
      try {
        const rawData = await getDataByQueryPlan({
          templateVersionId: versionId,
        });
        const parsed = JSON.parse(rawData);
        const aliasKeys = Object.keys(parsed || {});
        if (aliasKeys.length > 0) {
          this.recordData = parsed;
        }
      } catch (fetchErr) {
        console.error("Query plan data fetch failed:", fetchErr);
      }
    }
    // 3-way merge logic:
    // 1. Record selected  → merge with record data (tokens resolved + visibility evaluated)
    // 2. Multiple scope   → merge with query-plan data (tokens resolved + visibility evaluated)
    // 3. No data          → render template as-is; merge tokens stay literal, no visibility pruning
    // Always merge — even with no record data — so visibility conditions are evaluated.
    // shouldRender returns true for nodes with no visibility config, and evaluates
    // conditions (fail-closed) for nodes that have one. Without this call, every
    // node with a visibility rule renders unconditionally in the PDF.
    const templateJson = JSON.stringify(schema);
    const recordDataJson = JSON.stringify(this.recordData || {});
    const mergedJson = await mergeTemplate({
      templateJson: templateJson,
      recordData: recordDataJson,
    });
    schema = JSON.parse(mergedJson);

    // Translate column-level configs into cell-level style objects.
    // The managed package PDF renderer reads `node.style` on each cell but
    // does not know about our custom `columns` field — so we bake the configs
    // in as inline styles before handing the schema off.
    schema = this.applyColumnStylesForPdf(schema);

    // Pre-compute _css on every styled node so the backend can skip parseStyle()
    // and reconstruct a DocIntentStyle in O(1) via fromCss().
    precomputeCssForPdf(schema.nodes);

    const jsonString = JSON.stringify(schema);
    const result = await jsonToPdf({ jsonSchema: jsonString });

    const byteCharacters = atob(result);
    const byteNumbers = new Array(byteCharacters.length);
    for (let i = 0; i < byteCharacters.length; i++) {
      byteNumbers[i] = byteCharacters.charCodeAt(i);
    }
    const byteArray = new Uint8Array(byteNumbers);
    return new Blob([byteArray], { type: "application/pdf" });
  }

  handleClearTemplate() {
    localStorage.removeItem(STORAGE_KEY);
    this.nodeCounter = 0;
    this.selectedNode = null;
    this.selectedTemplate = null;
    this.versionState = versionSelector.initializeVersionState();
    this.selectedRecord = null;
    this.recordData = null;
    this.pendingDataSource = this.emptyDataSource();
    this.pageSetupJson = null;
    this._pageSetupOrientationChanged = false;

    const templateLookup = this.template.querySelector("c-template-lookup");
    if (templateLookup) {
      templateLookup.clearSelection();
    }

    const recordLookup = this.template.querySelector("c-record-lookup");
    if (recordLookup) {
      recordLookup.clearSelection();
    }

    this.initializeDefaultSection();
  }

  // Generate JSON schema
  generateJSONSchema() {
    const schema = {
      nodes: this.documentNodes.map((node) => this.serializeNode(node)),
    };
    const ps = this._buildPageSetupForSchema();
    if (ps) {
      schema.pageSetup = ps;
    }
    if (this.globalConditions.length > 0) {
      schema.conditions = this.globalConditions.map((c) => ({ ...c }));
    }
    return schema;
  }

  // Convert DocIntentJsonParser format → UI pageSetupJson format (reverse of _buildPageSetupForSchema).
  // Called when a version is loaded so the Page Setup tab reflects saved state.
  _parserFormatToUiJson(ps) {
    const preset = ps.customWidth ? "custom" : ps.size || "letter";
    let width =
      ps.customWidth ||
      (ps.size === "a4" ? "8.27in" : ps.size === "legal" ? "8.5in" : "8.5in");
    let height =
      ps.customHeight ||
      (ps.size === "a4" ? "11.69in" : ps.size === "legal" ? "14in" : "11in");
    // Portrait defaults are narrow×tall; landscape needs them swapped
    if (!ps.customWidth && (ps.orientation || "portrait") === "landscape") {
      const tmp = width;
      width = height;
      height = tmp;
    }
    return JSON.stringify({
      preset,
      orientation: ps.orientation || "portrait",
      width,
      height,
      margins: {
        mode: ps.marginMode || "uniform",
        top: ps.marginTop || "1in",
        right: ps.marginRight || "1in",
        bottom: ps.marginBottom || "1in",
        left: ps.marginLeft || "1in",
      },
      pageNumbering: ps.pageNumbering || {
        enabled: false,
        position: "footer-center",
        format: "page-x-of-y",
        startFrom: 1,
      },
    });
  }

  // Convert UI pageSetupJson format → DocIntentJsonParser.parsePageSetup() format.
  // UI format:  { preset, orientation, width, height, margins:{mode,top,right,bottom,left} }
  // Parser format: { size, orientation, marginTop, marginRight, marginBottom, marginLeft }
  _buildPageSetupForSchema() {
    if (!this.pageSetupJson) return null;
    let data;
    try {
      data =
        typeof this.pageSetupJson === "string"
          ? JSON.parse(this.pageSetupJson)
          : this.pageSetupJson;
    } catch (e) {
      return null;
    }

    const ps = {};

    // size key: letter / a4 / legal. For custom, omit so parser defaults to letter
    // but width/height are baked into the preset already via UI dims.
    const preset = data.preset;
    if (preset === "a4") ps.size = "a4";
    else if (preset === "legal") ps.size = "legal";
    else ps.size = "letter";

    // For custom preset, store portrait-order dimensions so parsePageSetup() can
    // call setup.size(w, h) then landscape() without double-swapping. The UI stores
    // landscape dims already swapped (width > height), so we reverse them here before
    // landscape() swaps them back to the correct portrait-first order.
    if (preset === "custom" && data.width && data.height) {
      if (data.orientation === "landscape") {
        ps.customWidth = data.height;
        ps.customHeight = data.width;
      } else {
        ps.customWidth = data.width;
        ps.customHeight = data.height;
      }
    }

    // orientation
    if (data.orientation) {
      ps.orientation = data.orientation;
    }

    // margins — persist mode so the UI can restore the correct mode selector on load
    const m = data.margins;
    if (m) {
      ps.marginMode = m.mode || "uniform";
      ps.marginTop = m.top || "1in";
      ps.marginRight = m.right || "1in";
      ps.marginBottom = m.bottom || "1in";
      ps.marginLeft = m.left || "1in";
    }

    // page numbering — pass through verbatim; parsePageSetup() reads it directly
    if (data.pageNumbering) {
      ps.pageNumbering = { ...data.pageNumbering };
    }

    return ps;
  }

  // Loads Salesforce field metadata for all objects referenced in the current data source
  // and populates _fieldTypeMap (e.g. "Contact.AnnualRevenue" → "number-currency").
  // Used by tableRenderer and the column editor to auto-detect format types for merge fields.
  async _loadFieldTypes() {
    const tokens = this.availableMergeTokens;
    if (!tokens || tokens.length === 0) return;

    const SF_FORMAT = {
      currency: "number-currency",
      double: "number-currency",
      integer: "number-currency",
      long: "number-currency",
      percent: "number-currency",
      date: "date",
      datetime: "date",
    };

    // Key the cache by apiName so that if an alias (objectName) is reassigned
    // to a different object API name, we detect the change and refetch.
    const pending = tokens
      .filter((t) => {
        if (!t.objectName) return false;
        const resolvedApi = t.apiName || t.objectName;
        const cachedApi = this._fieldTypeByObject[t.objectName]?.__apiName;
        // Fetch if: never fetched, or the apiName changed since last fetch.
        return !cachedApi || cachedApi !== resolvedApi;
      })
      .map((t) => ({
        objectName: t.objectName,
        apiName: t.apiName || t.objectName,
      }));

    if (pending.length === 0) return;

    const results = await Promise.allSettled(
      pending.map(({ objectName, apiName }) => {
        // Reuse an existing in-flight request for the same apiName.
        if (!this._fieldTypeFetching.has(apiName)) {
          const fetch = getObjectFields({ objectApiName: apiName })
            .then((fields) => ({ objectName, fields }))
            .finally(() => this._fieldTypeFetching.delete(apiName));
          this._fieldTypeFetching.set(apiName, fetch);
        }
        return this._fieldTypeFetching.get(apiName);
      }),
    );

    const updated = { ...this._fieldTypeByObject };
    const nextMap = { ...this._fieldTypeMap };
    let changed = false;

    results.forEach((result, i) => {
      if (result.status !== "fulfilled") return;
      const { objectName, fields } = result.value;
      const resolvedApi = pending[i].apiName;
      const byField = { __apiName: resolvedApi };
      (fields || []).forEach(({ apiName, type }) => {
        byField[apiName] = type;
        const key = `${objectName}.${apiName}`;
        const mapped = SF_FORMAT[String(type || "").toLowerCase()] || "text";
        nextMap[key] = mapped;
        changed = true;
      });
      updated[objectName] = byField;
    });

    if (changed) {
      this._fieldTypeByObject = updated;
      this._fieldTypeMap = nextMap;
    }
  }

  // Translates column-level configs into per-cell style objects before handing the schema
  // to jsonToPdf. The PDF renderer reads the `style` map on each cell node — it does not
  // read our custom `columns` field, so configs are baked in as CSS-style key/value pairs.
  applyColumnStylesForPdf(schema) {
    if (!schema || !Array.isArray(schema.nodes)) return schema;

    // Determine auto h-align from formatType (mirrors tableRenderer logic)
    const AUTO_ALIGN = {
      "number-currency": "right",
      number: "right",
      currency: "right",
      date: "center",
    };

    const processTable = (tableNode) => {
      const tableHeaderConfig = tableNode.headerConfig || {};

      const rows = tableNode.children || [];
      rows.forEach((row, rowIdx) => {
        const isHeader = rowIdx === 0;
        (row.children || []).forEach((cell, colIdx) => {
          const cellStyle = { ...(cell.style || {}) };

          if (isHeader) {
            const h = tableHeaderConfig;
            const patch = {};
            if (h.bgColor) patch["background-color"] = h.bgColor;
            if (h.textColor) patch.color = h.textColor;
            if (h.hAlign) patch["text-align"] = h.hAlign;
            if (h.vAlign) patch["vertical-align"] = h.vAlign;
            if (h.fontWeight && h.fontWeight !== "normal")
              patch["font-weight"] = h.fontWeight;
            Object.assign(cellStyle, patch);
          } else {
            const colCellConfig =
              (tableNode.columns || [])[colIdx]?.cellConfig || {};
            const c = { ...colCellConfig, ...(cell.config || {}) };
            const hAlign =
              c.hAlign !== "auto"
                ? c.hAlign
                : AUTO_ALIGN[c.formatType] || "left";
            const patch = {};
            if (hAlign) patch["text-align"] = hAlign;
            if (c.vAlign) patch["vertical-align"] = c.vAlign;
            if (c.fontWeight && c.fontWeight !== "normal")
              patch["font-weight"] = c.fontWeight;
            if (c.truncation) {
              Object.assign(patch, {
                overflow: "hidden",
                "white-space": "nowrap",
                "text-overflow": "ellipsis",
              });
            }
            Object.assign(cellStyle, patch);
          }

          cell.style = cellStyle;
        });
      });

      return tableNode;
    };

    const processNode = (node) => {
      if (node.type === "table") {
        processTable(node);
      }
      if (Array.isArray(node.children)) {
        node.children.forEach(processNode);
      }
    };

    // Clone schema so we don't mutate the live documentNodes
    const cloned = JSON.parse(JSON.stringify(schema));
    (cloned.nodes || []).forEach((section) => {
      (section.children || []).forEach(processNode);
    });
    return cloned;
  }

  hydrateBuilderNodes(nodes) {
    if (!Array.isArray(nodes)) {
      return [];
    }

    return nodes.map((node) => this.hydrateBuilderNode(node));
  }

  hydrateBuilderNode(node) {
    return nodeHandler.hydrateBuilderNodeState(node, {
      normalizeListItems: (items) => this.normalizeListItems(items),
      normalizeInlineLinks: (inlineLinks) =>
        this.normalizeInlineLinks(inlineLinks),
      syncInlineLinksForNode: (hydratedNode) =>
        this.syncInlineLinksForNode(hydratedNode),
      hydrateBuilderNode: (child) => this.hydrateBuilderNode(child),
      normalizeGridNode,
      legacyDefaultImageUrl: LEGACY_DEFAULT_IMAGE_URL,
      defaultImageUrl: DEFAULT_IMAGE_URL,
    });
  }

  serializeNode(node) {
    return nodeHandler.serializeNodeState(node, {
      serializeInlineLinks: (inlineLinks) =>
        this.serializeInlineLinks(inlineLinks),
      serializeListItems: (items) => this.serializeListItems(items),
      serializeNode: (child) => this.serializeNode(child),
    });
  }

  normalizeListItems(items) {
    return nodeHandler.normalizeListItemsState(items, (children) =>
      this.normalizeListItems(children),
    );
  }

  cloneListItems(items) {
    return nodeHandler.cloneListItemsState(items, (children) =>
      this.normalizeListItems(children),
    );
  }

  serializeListItems(items) {
    return nodeHandler.serializeListItemsState(
      items,
      (listItems) => this.normalizeListItems(listItems),
      (children) => this.serializeListItems(children),
    );
  }

  extractInlineLinkKeys(value) {
    return nodeHandler.extractInlineLinkKeysState(
      value,
      INLINE_LINK_PLACEHOLDER_REGEX,
    );
  }

  normalizeInlineLinks(inlineLinks) {
    return nodeHandler.normalizeInlineLinksState(inlineLinks);
  }

  serializeInlineLinks(inlineLinks) {
    return nodeHandler.serializeInlineLinksState(inlineLinks, (links) =>
      this.normalizeInlineLinks(links),
    );
  }

  syncInlineLinksForNode(node) {
    return nodeHandler.syncInlineLinksForNodeState(node, {
      extractInlineLinkKeys: (value) => this.extractInlineLinkKeys(value),
      normalizeInlineLinks: (inlineLinks) =>
        this.normalizeInlineLinks(inlineLinks),
    });
  }

  // Section management
  handleAddSection() {
    const newSection = this.createNode("section");
    newSection.label = `Section ${this.documentNodes.length + 1}`;
    this.documentNodes = [...this.documentNodes, newSection];
    this.selectedSection = newSection;
    this.saveToStorage();
  }

  handleRequestImageUpload(event) {
    const { templateId, nodeId, sectionId } = event.detail;
    this.imageUploadTemplateId = templateId;
    this._imageUploadNodeId = nodeId;
    this._imageUploadSectionId = sectionId;
    this.showImageUploadModal = true;
  }

  handleImageUploadClose() {
    this.showImageUploadModal = false;
  }

  handleImageUploadComplete(event) {
    const { imageUrl } = event.detail;
    this.showImageUploadModal = false;

    const nodeId = this._imageUploadNodeId;
    this.documentNodes = this.documentNodes.map((section) =>
      this._patchNodeValue(section, nodeId, imageUrl),
    );
    this.saveToStorage();
    this._imageUploadCount += 1;
  }

  _patchNodeValue(node, targetId, newValue) {
    if (node.id === targetId) {
      return { ...node, value: newValue };
    }
    if (Array.isArray(node.children) && node.children.length > 0) {
      return {
        ...node,
        children: node.children.map((child) =>
          this._patchNodeValue(child, targetId, newValue),
        ),
      };
    }
    return node;
  }

  handleDeleteSection(event) {
    event.stopPropagation();
    this._pendingSectionDeleteId = event.currentTarget.dataset.sectionId;
    this.showDeleteSectionModal = true;
  }

  handleCancelDeleteSection() {
    this._pendingSectionDeleteId = null;
    this.showDeleteSectionModal = false;
  }

  handleConfirmDeleteSection() {
    const sectionId = this._pendingSectionDeleteId;
    this._pendingSectionDeleteId = null;
    this.showDeleteSectionModal = false;

    if (!sectionId) {
      return;
    }

    this.documentNodes = this.documentNodes.filter((s) => s.id !== sectionId);
    if (this.selectedSection?.id === sectionId) {
      this.selectedSection = this.documentNodes[0] || null;
    }
    this._pruneUnusedConditions();
    this.saveToStorage();
  }

  handleSectionSelect(event) {
    const sectionId = event.currentTarget.dataset.sectionId;
    this.selectedSection = this.documentNodes.find((s) => s.id === sectionId);
  }

  handleSectionHeaderClick(event) {
    event.stopPropagation();
    // Block clicks from child node components or the delete button, including clicks on
    // slotted SVG/PATH inside c-button. composedPath() walks the full event path across
    // shadow boundaries; closest() covers same-template ancestors as a fallback.
    const clickPath =
      typeof event.composedPath === "function" ? event.composedPath() : [];
    const clickedInsideBlockedControl = clickPath.some(
      (node) =>
        node &&
        typeof node.tagName === "string" &&
        (node.tagName === "C-DOC-INTENT-NODE" || node.tagName === "C-BUTTON"),
    );
    const fallbackBlockedControl = event.target?.closest?.(
      "c-document-node, c-button",
    );
    if (clickedInsideBlockedControl || fallbackBlockedControl) {
      return;
    }
    if (event.currentTarget.dataset.selectSection !== "true") {
      this.clearSelectedNode();
      return;
    }
    const sectionId = event.currentTarget.dataset.sectionId;
    const section = this.documentNodes.find((s) => s.id === sectionId);
    if (section) {
      this.selectedNode = this.deepCloneNode(section);
    }
  }

  // Table management
  handleAddRow(event) {
    this.documentNodes = tableHandler.addRow(this.documentNodes, event.detail);
    this.saveToStorage();
  }

  handleDeleteRow(event) {
    this.documentNodes = tableHandler.deleteRow(
      this.documentNodes,
      event.detail,
    );
    this._pruneUnusedConditions();
    this.saveToStorage();
  }

  handleAddColumn(event) {
    this.documentNodes = tableHandler.addColumn(
      this.documentNodes,
      event.detail,
    );
    this.saveToStorage();
  }

  handleDeleteColumn(event) {
    this.documentNodes = tableHandler.deleteColumn(
      this.documentNodes,
      event.detail,
    );
    this._pruneUnusedConditions();
    this.saveToStorage();
  }

  handleColumnSelect(event) {
    const { nodeId, sectionId, colIndex } = event.detail;
    const defaultConfig = tableHandler.buildDefaultColumnConfig();

    let tableNode = null;
    for (const section of this.documentNodes) {
      if (section.id === sectionId) {
        tableNode = (section.children || []).find(
          (n) => n.id === nodeId && n.type === "table",
        );
        break;
      }
    }

    const columns = tableNode?.columns || [];
    const colConfig = columns[colIndex] || null;
    const config = colConfig || defaultConfig;

    this._columnJustSelected = true;
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    Promise.resolve().then(() => {
      this._columnJustSelected = false;
    });

    this.selectedNode = {
      id: `${nodeId}_col_${colIndex}`,
      type: "tableColumn",
      tableNodeId: nodeId,
      sectionId,
      colIndex,
      cellConfig: { ...defaultConfig.cellConfig, ...(config.cellConfig || {}) },
      width: config.width || "",
    };
  }

  handleColumnUpdateConfig(event) {
    const { tableNodeId, sectionId, colIndex, cellConfig, width } = event.detail;
    this.documentNodes = tableHandler.updateColumnConfig(this.documentNodes, {
      nodeId: tableNodeId,
      sectionId,
      colIndex,
      cellConfig,
      width,
    });
    const sn = this.selectedNode;
    if (
      sn?.type === "tableColumn" &&
      sn.tableNodeId === tableNodeId &&
      sn.colIndex === colIndex
    ) {
      this.selectedNode = { ...sn, cellConfig, width };
    }
    this._pruneUnusedConditions();
    this.saveToStorage();
  }

  handleBodyCellSelect(event) {
    const { nodeId, sectionId, cellId, cellConfig, colIndex } = event.detail;
    const DEFAULT_CELL = {
      formatType: "text",
      hAlign: "auto",
      vAlign: "middle",
      fontWeight: "normal",
      truncation: false,
    };
    this._columnJustSelected = true;
    // eslint-disable-next-line @lwc/lwc/no-async-operation
    Promise.resolve().then(() => {
      this._columnJustSelected = false;
    });
    // Width is a column-level property — read it from node.columns so that
    // clicking any cell in a column shows the same width as clicking the header.
    let colWidth = "";
    for (const section of this.documentNodes) {
      if (section.id === sectionId) {
        const tableNode = (section.children || []).find(
          (n) => n.id === nodeId && n.type === "table",
        );
        if (tableNode && Number.isInteger(colIndex)) {
          colWidth = tableNode.columns?.[colIndex]?.width || "";
        }
        break;
      }
    }
    // cellConfig already has the auto-detected formatType from tableRenderer
    const mergedConfig = { ...DEFAULT_CELL, ...(cellConfig || {}) };
    this.selectedNode = {
      id: cellId,
      type: "tableCell",
      tableNodeId: nodeId,
      sectionId,
      cellId,
      colIndex,
      cellConfig: mergedConfig,
      width: colWidth,
    };
    // Do NOT auto-persist the detected format here — it would overwrite
    // user-set formats when the fieldTypeMap is still loading. The format
    // is persisted only when the user explicitly changes a property
    // via handleCellUpdateConfig (triggered by tableColumnEditor).
  }

  handleCellUpdateConfig(event) {
    const { tableNodeId, sectionId, cellId, cellConfig, width, colIndex } = event.detail;
    this.documentNodes = tableHandler.updateCellConfig(this.documentNodes, {
      nodeId: tableNodeId,
      sectionId,
      cellId,
      config: cellConfig,
    });
    // Width is column-level — persist it on the column so header and all body
    // cells in the same column stay in sync.
    if (width !== undefined && Number.isInteger(colIndex)) {
      this.documentNodes = tableHandler.updateColumnConfig(this.documentNodes, {
        nodeId: tableNodeId,
        sectionId,
        colIndex,
        cellConfig,
        width,
      });
    }
    const sn = this.selectedNode;
    if (sn?.type === "tableCell" && sn.cellId === cellId) {
      this.selectedNode = { ...sn, cellConfig, width };
    }
    this.saveToStorage();
  }

  handleChildDelete(event) {
    const { childId, sectionId } = event.detail;
    const nodes = JSON.parse(JSON.stringify(this.documentNodes));
    for (const section of nodes) {
      if (section.id !== sectionId) continue;
      // Remove from direct section children
      const directIdx = section.children.findIndex((c) => c.id === childId);
      if (directIdx !== -1) {
        section.children.splice(directIdx, 1);
        break;
      }
      // Remove from grid column children (one level deep)
      for (const child of section.children) {
        if (child.type !== "grid" || !Array.isArray(child.children)) continue;
        let found = false;
        for (const col of child.children) {
          if (!Array.isArray(col.children)) continue;
          const colIdx = col.children.findIndex((n) => n.id === childId);
          if (colIdx !== -1) {
            col.children.splice(colIdx, 1);
            found = true;
            break;
          }
        }
        if (found) break;
      }
      break;
    }
    if (this.selectedNode?.id === childId) {
      this.selectedNode = null;
    }
    this.documentNodes = nodes;
    this._pruneUnusedConditions();
    this.saveToStorage();
  }

  handleChildUpdate(event) {
    const { child, sectionId } = event.detail;
    const syncedChild = this.syncInlineLinksForNode(this.deepCloneNode(child));
    // JSON round-trip breaks ALL LWC reactive Proxy refs before mutation —
    // same fix as updateColumnConfig. Without it, ...section and c (non-matching
    // children) carry stale Proxy refs that wipe column configs after replacement.
    const nodes = JSON.parse(JSON.stringify(this.documentNodes));
    for (const section of nodes) {
      if (section.id !== sectionId) continue;
      const idx = section.children.findIndex((c) => c.id === child.id);
      if (idx !== -1) section.children[idx] = syncedChild;
      break;
    }
    this.documentNodes = nodes;
    this.saveToStorage();
    const sn = this.selectedNode;
    const snType = sn?.type;
    if (snType === "tableCell") {
      // When a cell is selected and the table node updates (user typed a merge field),
      // refresh selectedNode.cellConfig from the updated node so the panel reflects
      // the auto-detected format type immediately — no re-click needed.
      const updatedCellId = sn.cellId;
      let freshConfig = null;
      for (const row of (syncedChild.children || []).slice(1)) {
        const cell = (row.children || []).find((c) => c.id === updatedCellId);
        if (cell) {
          freshConfig = cell.config || null;
          break;
        }
      }
      if (freshConfig) {
        this.selectedNode = { ...sn, cellConfig: freshConfig };
      }
    } else if (snType !== "tableColumn") {
      this.refreshSelectedNode(child.id);
    }
  }

  handleMoveUp(event) {
    const { childId, sectionId } = event.detail;
    const nodes = JSON.parse(JSON.stringify(this.documentNodes));
    for (const section of nodes) {
      if (section.id !== sectionId) continue;
      const idx = section.children.findIndex((c) => c.id === childId);
      if (idx > 0) {
        [section.children[idx - 1], section.children[idx]] = [
          section.children[idx],
          section.children[idx - 1],
        ];
      }
      break;
    }
    this.documentNodes = nodes;
    this.saveToStorage();
  }

  handleMoveDown(event) {
    const { childId, sectionId } = event.detail;
    const nodes = JSON.parse(JSON.stringify(this.documentNodes));
    for (const section of nodes) {
      if (section.id !== sectionId) continue;
      const idx = section.children.findIndex((c) => c.id === childId);
      if (idx !== -1 && idx < section.children.length - 1) {
        [section.children[idx], section.children[idx + 1]] = [
          section.children[idx + 1],
          section.children[idx],
        ];
      }
      break;
    }
    this.documentNodes = nodes;
    this.saveToStorage();
  }

  handleDuplicateChild(event) {
    const { childId, sectionId } = event.detail;
    const nodes = JSON.parse(JSON.stringify(this.documentNodes));
    for (const section of nodes) {
      if (section.id !== sectionId) continue;
      const idx = section.children.findIndex((c) => c.id === childId);
      if (idx !== -1) {
        const cloned = this.deepCloneNode(section.children[idx]);
        cloned.id = this.nextNodeId();
        section.children.splice(idx + 1, 0, cloned);
      }
      break;
    }
    this.documentNodes = nodes;
    this.saveToStorage();
  }

  // Tab Management
  handleTabChange(event) {
    this.activeTab =
      event?.detail?.value || event?.currentTarget?.dataset?.tab || "editor";
    if (this.activeTab === "pageSetup" && this.pageSetupJson) {
      // The page setup component lives inside a conditional block and is not
      // in the DOM until this rendering tick completes — defer one microtask.
      // eslint-disable-next-line @lwc/lwc/no-async-operation
      Promise.resolve().then(() => {
        const psComp = this.template.querySelector("c-zero-export-page-setup");
        if (psComp) {
          psComp.setPageSetup(this.pageSetupJson);
        }
      });
    }
  }

  handlePropertiesPanelTabChange(event) {
    this.propertiesPanelTab =
      event?.detail?.tab || event?.currentTarget?.dataset?.tab || "properties";
  }

  handlePageSetupReady(event) {
    if (!this.pageSetupJson) return;
    const psComp = event?.target;
    psComp?.setPageSetup?.(this.pageSetupJson);
  }

  handlePageSetupChange(event) {
    this.pageSetupJson = event.detail?.pageSetupJson || null;
    this._pageSetupOrientationChanged = !!event.detail?.orientationChanged;
    this.saveToStorage();
  }

  // Data Source Management
  handleDataSourceTemplateClear() {
    this.handleClearTemplate();
  }

  handleDataSourceTemplateSave() {
    this.handleSaveCurrentTemplate();
  }

  handleDataSourceTemplateActivate() {
    this.handleActivateVersion();
  }

  handleDataSourceChange(event) {
    const dataSource = this.normalizeDataSource(event.detail?.dataSource);

    if (!dataSource) {
      return;
    }

    if (this.selectedTemplate) {
      this.templates = this.templates.map((template) => {
        if (template.id !== this.selectedTemplate) {
          return template;
        }

        return {
          ...template,
          templateType: dataSource.primaryObject || template.templateType || "",
          dataSource,
        };
      });
    } else {
      this.pendingDataSource = dataSource;
      this._loadFieldTypes();
    }
  }

  async handleDataSourceSave(event) {
    const dataSource = this.normalizeDataSource(event.detail?.dataSource);
    const stayOnTab = !!event.detail?.stayOnTab;

    if (this.selectedTemplate) {
      this.templates = this.templates.map((template) => {
        if (template.id !== this.selectedTemplate) {
          return template;
        }
        return {
          ...template,
          templateType: dataSource.primaryObject || template.templateType || "",
          dataSource,
        };
      });

      const selectedTemplateRecord = this.templates.find(
        (template) => template.id === this.selectedTemplate,
      );

      await this.saveCurrentTemplate(
        selectedTemplateRecord?.name || this.selectedTemplate,
        selectedTemplateRecord?.templateKey || this.selectedTemplate,
        selectedTemplateRecord?.description || "",
        "update",
        false,
        dataSource.primaryObject || selectedTemplateRecord?.templateType || "",
        selectedTemplateRecord?.category || this.selectedCategory || "",
        dataSource,
        selectedTemplateRecord?.recordScope || "Single",
      );
    } else {
      this.pendingDataSource = dataSource;
    }

    this._loadFieldTypes();
    // Data sources changed — invalidate cached record data so next preview re-fetches
    this.recordData = null;

    if (!stayOnTab) {
      this.activeTab = "editor";
    }
  }

  // Template Management
  handleCreateNewTemplate() {
    this.selectedTemplate = null;
    this.pendingDataSource = this.emptyDataSource();
    this.initializeDefaultSection();
    this.activeTab = "editor";
  }

  handleTemplateFromManager(event) {
    const { templateId } = event.detail;
    this.selectedTemplate = templateId;
    const template = this.templates.find((t) => t.id === templateId);
    if (template?.category) {
      this.selectedCategory = template.category;
    }
    this.handleTemplateChange({ detail: { value: templateId } });
    this.activeTab = "editor";
  }

  handleEditTemplateFromManager(event) {
    const { templateId } = event.detail;
    this.selectedTemplate = templateId;
    const template = this.templates.find((t) => t.id === templateId);
    if (template?.category) {
      this.selectedCategory = template.category;
    }
    this.handleTemplateChange({ detail: { value: templateId } });
    this.activeTab = "editor";
  }

  async handleLoadVersionsForModal(event) {
    const { templateRecordId } = event.detail;
    const templateManager = this.getTemplateManager();
    if (!templateManager) return;
    const versions = await templateHandler.loadVersions(templateRecordId);
    templateManager.setVersionsForModal(versions);
  }

  async handleLoadVersionsForDuplicate(event) {
    const { templateRecordId } = event.detail;
    const templateManager = this.getTemplateManager();
    if (!templateManager) return;
    const versions = await templateHandler.loadVersions(templateRecordId);
    templateManager.setVersionsForDuplicate(versions);
  }

  async handleDeleteVersionFromManager(event) {
    const { versionId, templateId } = event.detail;
    const targetTemplate = this.templates.find((t) => t.id === templateId);
    const currentTemplate = this.currentTemplate;

    let result;
    try {
      result = await templateHandler.deleteVersion({
        versionId,
        currentTemplateRecordId: targetTemplate?.templateRecordId,
        selectedVersionId: this.versionState.selectedVersionId,
        refreshTemplatesFromServer: () => this.refreshTemplatesFromServer(),
      });
    } catch (error) {
      const msg = error?.body?.message || error?.message || "Failed to delete version.";
      this.showError("Delete Version Error", msg);
      return;
    }

    // Update the versions modal list
    const templateManager = this.getTemplateManager();
    if (templateManager) {
      templateManager.removeVersionFromModal(versionId);
    }

    const isCurrentTemplateTarget =
      !!currentTemplate?.templateRecordId &&
      currentTemplate.templateRecordId === targetTemplate?.templateRecordId;

    // If the deleted version was the one currently loaded, reset the editor
    if (
      isCurrentTemplateTarget &&
      this.versionState.selectedVersionId === versionId
    ) {
      this.versionState = versionSelector.initializeVersionState();
      this.recordData = null;
      this.documentNodes = [];
      this.initializeDefaultSection();
    }

    if (isCurrentTemplateTarget) {
      this.versionState = templateHandler.applyRefreshedVersionState(
        this.versionState,
        result.refreshedVersionState,
      ) || {
        ...this.versionState,
        templateVersions: this.versionState.templateVersions.filter(
          (v) => v.versionId !== versionId,
        ),
      };
    }
  }

  async handleDeactivateTemplateFromManager(event) {
    const { templateId } = event.detail;
    this._deactivatingTemplateId = templateId;
    try {
      await templateService.deactivateTemplate({ templateId });
      await this.refreshTemplatesFromServer();

      // If the deactivated template is currently loaded in the editor, sync
      // versionState so the ACTIVE badge clears and the UNSAVED badge doesn't
      // appear. refreshTemplatesFromServer only updates the template summary list
      // (with a stripped dataSource), so we must:
      // 1. Re-fetch version state to mark all versions inactive in the dropdown.
      // 2. Re-mark the saved signature against the current (unchanged) editor
      //    content so the dirty check doesn't compare against a stale baseline.
      if (templateId === this.selectedTemplate && this.currentTemplate?.templateRecordId) {
        const { templateVersions } =
          await templateVersionService.fetchTemplateVersionsStateSafe({
            templateRecordId: this.currentTemplate.templateRecordId,
            selectedVersionId: this.versionState.selectedVersionId,
          });
        this.versionState = {
          ...this.versionState,
          templateVersions: withVersionDropdownClasses(
            templateVersions,
            this.versionState.selectedVersionId,
          ),
        };
        this.markTemplateSavedSignature(this.selectedTemplate);
      }
    } catch (error) {
      const msg = error?.body?.message || error?.message || "Cannot deactivate this template.";
      this.showError("Deactivate Template Error", msg);
    } finally {
      this._deactivatingTemplateId = null;
    }
  }

  async handleDeleteTemplateFromManager(event) {
    const { templateId } = event.detail;
    try {
      await templateHandler.deleteTemplate({
        templateId,
        refreshTemplatesFromServer: () => this.refreshTemplatesFromServer(),
      });
    } catch (error) {
      const msg = error?.body?.message || error?.message || "Cannot delete this template. It may be locked or system-protected.";
      this.showError("Delete Template Error", msg);
      return;
    }

    if (this.selectedTemplate === templateId) {
      this.selectedTemplate = null;
      this.initializeDefaultSection();
    }
  }

  getErrorMessage(error, fallbackMessage) {
    const messages = errorUtils.reduceErrors(error);
    return messages.length > 0 ? messages[0] : fallbackMessage;
  }

  async handleDuplicateTemplateFromManager(event) {
    try {
      const { templateId, versionId, key } = event.detail;

      const result = await templateHandler.duplicateTemplate({
        templateId,
        versionId,
        newKey: key,
        allTemplates: this.templates,
        normalizeDataSource: (ds) => this.normalizeDataSource(ds),
        hydrateBuilderNodes: (nodes) => this.hydrateBuilderNodes(nodes),
        serializeNode: (node) => this.serializeNode(node),
        refreshTemplatesFromServer: () => this.refreshTemplatesFromServer(),
      });

      if (result?.duplicateKey) {
        const duplicatedTemplate = (this.templates || []).find(
          (t) => t.templateKey === result.duplicateKey,
        );
        if (duplicatedTemplate?.id) {
          this.selectedTemplate = duplicatedTemplate.id;
        }
      }
    } catch (error) {
      console.error("Error in duplicate template handler:", error);
      const errorMessage =
        error?.body?.message || error?.message || "Unknown error occurred";
      this.showError(
        "Duplicate Template Failed",
        `Failed to duplicate template:\n\n${errorMessage}`,
      );
    }
  }

  handleSaveTemplateFromManager(event) {
    const { name, description, key } = event.detail;
    this.saveCurrentTemplate(
      name,
      key || this.currentTemplate?.templateKey || "",
      description,
    );
  }

  handleSaveCurrentTemplate() {
    if (this.readOnlyMode) {
      // In read-only mode, emit save request event to parent wrapper
      this.dispatchEvent(
        new CustomEvent("saverequest", {
          detail: { nodes: this.documentNodes },
        }),
      );
      return;
    }
    let currentTemplate = this.currentTemplate;
    const currentDataSource = this.normalizeDataSource(this.currentDataSource);
    let currentPrimaryObject =
      currentDataSource.primaryObject ||
      currentTemplate?.dataSource?.primaryObject ||
      currentTemplate?.templateType ||
      "";

    // If save is initiated while datasource editor is open, capture latest draft state.
    if (this.activeTab === "datasource") {
      const dataSourceConfigCmp = this.template.querySelector(
        "c-zero-export-data-source-config",
      );
      if (
        dataSourceConfigCmp &&
        typeof dataSourceConfigCmp.getCurrentDataSourceConfig === "function"
      ) {
        const latestDataSource = this.normalizeDataSource(
          dataSourceConfigCmp.getCurrentDataSourceConfig(),
        );

        this._pendingDataSourceForSave = latestDataSource;

        if (this.selectedTemplate) {
          this.templates = this.templates.map((t) => {
            if (t.id !== this.selectedTemplate) return t;
            return {
              ...t,
              templateType:
                latestDataSource.primaryObject || t.templateType || "",
              dataSource: latestDataSource,
            };
          });
          currentTemplate =
            this.templates.find((t) => t.id === this.selectedTemplate) ||
            currentTemplate;
          currentPrimaryObject =
            latestDataSource.primaryObject || currentPrimaryObject;
        } else {
          this.pendingDataSource = latestDataSource;
          currentPrimaryObject =
            latestDataSource.primaryObject || currentPrimaryObject;
        }
        this._loadFieldTypes();
      }
    }

    const modal = this.template.querySelector("c-save-template-modal");
    if (modal) {
      const hasNoVersions = !this.versionState?.selectedVersionId;
      const forceNewVersion =
        hasNoVersions ||
        this.isSelectedVersionActive ||
        this._pageSetupOrientationChanged;
      const disableReason = hasNoVersions
        ? "No existing version to update"
        : this._pageSetupOrientationChanged
          ? "Orientation change requires a new version"
          : "(Disabled for active version)";
      modal.open(
        currentTemplate?.name || "New Template",
        currentTemplate?.templateKey || "",
        currentTemplate?.description || "",
        !!this.selectedTemplate,
        currentPrimaryObject,
        forceNewVersion,
        currentTemplate?.recordScope || "Single",
        disableReason,
      );
    }
  }

  handleSaveTemplateModal(event) {
    const {
      name,
      key,
      category,
      description,
      primaryObject,
      recordScope,
      versionOption,
      saveAction,
    } = event.detail;

    const resolvedVersionOption =
      versionOption === "clone" ? "clone" : "update";
    const activateAfterSave = saveAction === "save_and_activate";

    let dataSourceToSave = null;
    if (this._pendingDataSourceForSave) {
      dataSourceToSave = this.normalizeDataSource(
        this._pendingDataSourceForSave,
      );
    }

    if (!dataSourceToSave && this.activeTab === "datasource") {
      const dataSourceConfigCmp = this.template.querySelector(
        "c-zero-export-data-source-config",
      );
      if (
        dataSourceConfigCmp &&
        typeof dataSourceConfigCmp.getCurrentDataSourceConfig === "function"
      ) {
        dataSourceToSave = this.normalizeDataSource(
          dataSourceConfigCmp.getCurrentDataSourceConfig(),
        );
      }
    }

    this._pendingDataSourceForSave = null;
    this._pageSetupOrientationChanged = false;
    this.saveCurrentTemplate(
      name,
      key,
      description,
      resolvedVersionOption,
      activateAfterSave,
      primaryObject,
      category,
      dataSourceToSave,
      recordScope || "Single",
    );
  }

  handleCancelSaveModal() {
    this._pendingDataSourceForSave = null;
    this._activateAfterSave = false;
  }

  buildEnvironmentTag(versionOption = "update", activateAfterSave = false) {
    return templateService.buildSaveEnvironmentTag(
      versionOption,
      activateAfterSave,
    );
  }

  async saveCurrentTemplate(
    name,
    templateKey,
    description,
    versionOption = "update",
    activateAfterSave = false,
    selectedPrimaryObject = "",
    selectedCategory = "",
    dataSourceOverride = null,
    recordScope = "Single",
  ) {
    try {
      const schema = this.generateJSONSchema();

      const baseDataSource = dataSourceOverride
        ? this.normalizeDataSource(dataSourceOverride)
        : this.normalizeDataSource(this.currentDataSource);

      const dataSource = this.normalizeDataSource({
        ...baseDataSource,
        primaryObject:
          selectedPrimaryObject || baseDataSource.primaryObject || "",
      });

      const result = await templateHandler.saveTemplate({
        name,
        templateKey,
        category:
          selectedCategory ||
          this.currentTemplate?.category ||
          this.selectedCategory ||
          "",
        description,
        recordScope: recordScope || "Single",
        versionOption,
        activateAfterSave,
        selectedPrimaryObject,
        schema,
        dataSource,
        selectedVersionId: this.versionState.selectedVersionId,
        currentTemplate: this.currentTemplate,
        refreshTemplatesFromServer: (patch) =>
          this.refreshTemplatesFromServer(patch),
      });

      if (!result) return;

      // Sync TemplateImage__c records — always call even with empty list so stale records get deleted
      const savedVersionId = result.savedVersionId || result.versionIdToSelect;
      if (savedVersionId) {
        const placements = this._collectImagePlacements();
        try {
          await saveTemplateImagesApex({
            versionId: savedVersionId,
            placementsJson: JSON.stringify(placements),
          });
        } catch (err) {
          console.error("saveTemplateImages failed", err);
          this.showError(
            "Image Sync Failed",
            err?.body?.message ||
              err?.message ||
              "Failed to save template image placements.",
          );
        }
      }

      this.selectedTemplate =
        result.selectedTemplateMeta?.id || this.selectedTemplate;
      if (result.savedTemplateData?.category) {
        this.selectedCategory = result.savedTemplateData.category;
      }

      // Apply refreshed version state
      this.versionState =
        templateHandler.applyRefreshedVersionState(
          this.versionState,
          result.refreshedVersionState,
        ) || this.versionState;

      if (result.versionIdToSelect) {
        await this.selectVersion(result.versionIdToSelect, false);
      }

      // Add to local list if brand new
      const templateExists = this.templates.some(
        (t) => t.id === result.selectedTemplateMeta?.id,
      );
      if (!templateExists && result.savedTemplateData) {
        this.templates = [
          ...this.templates,
          {
            id: result.selectedTemplateMeta?.id,
            templateKey,
            ...result.savedTemplateData,
          },
        ];
        this.selectedTemplate = result.selectedTemplateMeta?.id;
      }

      this.pendingDataSource = this.emptyDataSource();
      this.markTemplateSavedSignature(this.selectedTemplate);
      this.saveToStorage();

      if (this._activateAfterSave) {
        this._activateAfterSave = false;
        await this._doActivateVersion();
      }

      // Close datasource editor panel after save
      if (this.activeTab === "datasource") {
        const dataSourceConfigCmp = this.template.querySelector(
          "c-zero-export-data-source-config",
        );
        if (
          dataSourceConfigCmp &&
          typeof dataSourceConfigCmp.closeEditorAfterSave === "function"
        ) {
          dataSourceConfigCmp.closeEditorAfterSave(dataSource);
        }
      }
    } catch (error) {
      this._activateAfterSave = false;
      console.error("Error saving template:", error);
      const errorMessage = this.getErrorMessage(error, "Unknown error occurred");
      this.showError(
        "Save Template Failed",
        `Failed to save template:\n\n${errorMessage}`,
      );
    }
  }
}
