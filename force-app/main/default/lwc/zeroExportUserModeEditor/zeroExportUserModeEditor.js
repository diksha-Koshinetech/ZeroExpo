/**
 * ZeroExport User Mode Editor
 *
 * Wrapper component for user-mode (override mode) document editing.
 * Loads an existing TemplateOverride__c record, passes the structure to the builder,
 * and handles save operations back to the override record.
 *
 * Architecture:
 * - This component handles override-specific state and orchestration
 * - The builder component (zeroExportBuilder) provides the editing UX
 * - Clean separation: wrapper = mode-specific logic, builder = reusable editing UI
 */
import { LightningElement, track } from "lwc";
import getOverrideStructure from "@salesforce/apex/ZeroExportTemplateOverrideService.getOverrideStructure";
import getOverrideMetadata from "@salesforce/apex/ZeroExportTemplateOverrideService.getOverrideMetadata";
import saveOverrideApex from "@salesforce/apex/ZeroExportTemplateOverrideService.saveOverride";
import getRecordDataByVersion from "@salesforce/apex/DocIntentMergeController.getRecordDataByVersion";
import { templateService, templateVersionService } from "c/dataService";

export default class ZeroExportUserModeEditor extends LightningElement {
  // Override context loaded from URL params
  @track _overrideId = null;
  @track _recordId = null;
  @track _templateId = null;
  @track _lastModified = null; // Optimistic concurrency token

  // Document state
  @track documentNodes = [];
  @track templateContext = null; // Template metadata (name, version, data source)
  @track recordContext = null; // Loaded record data for merge
  @track templateName = "";
  @track recordLabel = "";

  // UI state
  @track isLoading = true;
  @track showSaveModal = false;
  @track errorModalVisible = false;
  @track errorModalTitle = "";
  @track errorModalMessage = "";

  // Baseline tracking for detecting edits
  _baselineMap = null; // Map<nodeId, serializedJSON>
  _editedNodeIds = new Set();
  _isSaving = false;

  connectedCallback() {
    this.loadFromUrlParams();
  }

  loadFromUrlParams() {
    const urlParams = new URLSearchParams(window.location.search);
    const overrideId = urlParams.get("overrideId");

    if (!overrideId) {
      this.showError("Invalid URL", "Missing overrideId parameter");
      this.isLoading = false;
      return;
    }

    this._overrideId = overrideId;
    this._templateId = urlParams.get("templateId");
    this._recordId = urlParams.get("recordId");
    this._lastModified = urlParams.get("lastModified") || null;

    this.loadOverride();
  }

  async loadOverride() {
    try {
      const json = await getOverrideStructure({ overrideId: this._overrideId });

      if (!json) {
        this.showError("Load Failed", "Override structure not found");
        this.isLoading = false;
        return;
      }

      const parsed = JSON.parse(json);
      this.documentNodes = parsed.nodes || [];

      // Build baseline for edit detection
      this._baselineMap = this.buildBaseline(this.documentNodes);
      this._editedNodeIds = new Set();

      // Fetch override metadata (template name and record name)
      const metadata = await getOverrideMetadata({
        overrideId: this._overrideId,
      });
      if (metadata) {
        this.templateName = metadata.templateName || metadata.templateId;
        this.recordLabel = metadata.recordName || metadata.recordId;
        this._templateId = metadata.templateId;
        this._recordId = metadata.recordId;
      }

      // Load template context
      if (this._templateId) {
        await this.loadTemplateContext();
      }

      // Load record data
      if (this._recordId && this.templateContext?.versionId) {
        await this.loadRecordData();
      }

      this.isLoading = false;
    } catch (error) {
      console.error("Error loading override:", error);
      this.showError(
        "Load Failed",
        error?.body?.message || error?.message || "Could not load override",
      );
      this.isLoading = false;
    }
  }

  async loadTemplateContext() {
    try {
      // Fetch template metadata and versions
      const templateBody = await templateService.getActiveTemplateBodyById({
        templateId: this._templateId,
      });

      if (templateBody) {
        const parsed = JSON.parse(templateBody);

        // Fetch version information
        const { templateVersions, selectedVersionId } =
          await templateVersionService.fetchTemplateVersionsStateSafe({
            templateRecordId: this._templateId,
            selectedVersionId: null,
          });

        this.templateContext = {
          templateId: this._templateId,
          versionId: selectedVersionId,
          versions: templateVersions,
          dataSource: parsed.dataSource || {
            primaryObject: "",
            primaryFields: [],
            relatedSources: [],
          },
        };
      }
    } catch (error) {
      console.error("Error loading template context:", error);
    }
  }

  async loadRecordData() {
    try {
      const rawData = await getRecordDataByVersion({
        templateVersionId: this.templateContext.versionId,
        recordId: this._recordId,
      });

      this.recordContext = rawData ? JSON.parse(rawData) : null;
    } catch (error) {
      console.error("Error loading record data:", error);
    }
  }

  buildBaseline(nodes) {
    const map = {};
    const walk = (nodeList) => {
      (nodeList || []).forEach((node) => {
        if (node.id) {
          map[node.id] = JSON.stringify(node);
        }
        if (node.children?.length) walk(node.children);
        if (node.columns?.length) walk(node.columns);
        if (node.rows?.length) {
          node.rows.forEach((row) => {
            if (row.cells?.length) walk(row.cells);
          });
        }
      });
    };
    walk(nodes);
    return map;
  }

  detectEdits(nodes) {
    const baseline = this._baselineMap;
    if (!baseline) return;

    const walk = (nodeList) => {
      (nodeList || []).forEach((node) => {
        if (node.id) {
          const current = JSON.stringify(node);
          if (
            !Object.prototype.hasOwnProperty.call(baseline, node.id) ||
            baseline[node.id] !== current
          ) {
            this._editedNodeIds.add(node.id);
          } else {
            this._editedNodeIds.delete(node.id);
          }
        }
        if (node.children?.length) walk(node.children);
        if (node.columns?.length) walk(node.columns);
        if (node.rows?.length) {
          node.rows.forEach((row) => {
            if (row.cells?.length) walk(row.cells);
          });
        }
      });
    };
    walk(nodes);
  }

  stampEditedStatus(nodes) {
    (nodes || []).forEach((node) => {
      if (node.id && this._editedNodeIds.has(node.id)) {
        node._overrideEdited = true;
      }
      if (node.children?.length) {
        this.stampEditedStatus(node.children);
      }
      if (node.columns?.length) {
        this.stampEditedStatus(node.columns);
      }
      if (node.rows?.length) {
        node.rows.forEach((row) => {
          if (row.cells?.length) {
            this.stampEditedStatus(row.cells);
          }
        });
      }
    });
  }

  handleDocumentChange(event) {
    // Builder emits document changes — update our state
    this.documentNodes = event.detail.nodes;
    this.detectEdits(this.documentNodes);
  }

  handleSaveRequest() {
    // Builder emits save request — show modal
    this.showSaveModal = true;
  }

  handleSaveModalCancel() {
    this.showSaveModal = false;
  }

  async handleSaveModalDiscard() {
    this.showSaveModal = false;
    this._editedNodeIds = new Set();
    await this.loadOverride();
  }

  async handleSaveModalSave() {
    this.showSaveModal = false;
    await this.saveOverride();
  }

  async saveOverride() {
    if (!this._overrideId || this._isSaving) return;

    this._isSaving = true;
    try {
      this.detectEdits(this.documentNodes);

      // Deep clone nodes to avoid mutating reactive state
      const serializedNodes = JSON.parse(JSON.stringify(this.documentNodes));
      this.stampEditedStatus(serializedNodes);

      const newLastModified = await saveOverrideApex({
        overrideId: this._overrideId,
        templateStructureJson: JSON.stringify({ nodes: serializedNodes }),
        lastKnownModified: this._lastModified || "",
      });

      if (newLastModified) {
        this._lastModified = newLastModified;
      }

      // Update baseline after successful save
      this._baselineMap = this.buildBaseline(this.documentNodes);
      this._editedNodeIds = new Set();
    } catch (error) {
      console.error("Error saving override:", error);
      const msg =
        error?.body?.message || error?.message || "Could not save override.";

      if (msg.startsWith("CONFLICT:")) {
        this.showError("Save Conflict", msg.replace("CONFLICT: ", ""));
      } else {
        this.showError("Save Failed", msg);
      }
    } finally {
      this._isSaving = false;
    }
  }

  get readOnlyMode() {
    return true;
  }

  showError(title, message) {
    this.errorModalTitle = title;
    this.errorModalMessage = message;
    this.errorModalVisible = true;
  }

  handleErrorModalClose() {
    this.errorModalVisible = false;
  }
}