import { LightningElement, api, track } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { loadStyle } from "lightning/platformResourceLoader";
import listTemplates from "@salesforce/apex/ZeroExportTemplateService.listTemplates";
import getActiveTemplateBody from "@salesforce/apex/ZeroExportTemplateService.getActiveTemplateBody";
import getRecordDataByVersion from "@salesforce/apex/DocIntentMergeController.getRecordDataByVersion";
import mergeTemplate from "@salesforce/apex/DocIntentMergeController.mergeTemplate";
import jsonToPdf from "@salesforce/apex/DocIntentJsonParser.jsonToPdf";
import savePdfToRecord from "@salesforce/apex/DocIntentJsonParser.savePdfToRecord";
import getRecordPdfAttachments from "@salesforce/apex/DocIntentJsonParser.getRecordPdfAttachments";
import getOrCreateOverride from "@salesforce/apex/ZeroExportTemplateOverrideService.getOrCreateOverride";
import docIntentStyles from "@salesforce/resourceUrl/docIntentStyles";

export default class ZeroexportPreview extends LightningElement {
  @api recordId;
  @api objectApiName;

  @track templates = [];
  @track selectedTemplateKey = "";
  @track isLoading = false;
  @track isSaving = false;
  @track pdfAttachments = [];

  connectedCallback() {
    loadStyle(this, docIntentStyles);
    this.loadTemplates();
    this.loadPdfAttachments();
  }

  get normalizedObjectApiName() {
    return String(this.objectApiName || "")
      .trim()
      .toLowerCase();
  }

  get templateOptions() {
    return (this.templates || []).map((t) => ({
      label: t.name,
      value: t.templateKey,
      selected: t.templateKey === this.selectedTemplateKey,
    }));
  }

  get isPlaceholderSelected() {
    return !this.selectedTemplateKey;
  }

  get templatePlaceholder() {
    return this.isLoading ? "Loading templates..." : "Select a template";
  }

  get isTemplateSelectDisabled() {
    return this.isLoading || this.templateOptions.length === 0;
  }

  get noTemplatesFound() {
    return !this.isLoading && this.templateOptions.length === 0;
  }

  get noTemplatesMessage() {
    return "No templates available for this record, please create from ZeroExport Document Builder.";
  }

  get selectedTemplate() {
    return (
      this.templates.find((t) => t.templateKey === this.selectedTemplateKey) ||
      null
    );
  }

  get isPreviewDisabled() {
    return (
      this.isLoading ||
      !this.recordId ||
      !this.objectApiName ||
      !this.selectedTemplate
    );
  }

  get selectionStorageKey() {
    const objectName = String(this.objectApiName || "unknown").trim();
    const record = String(this.recordId || "unknown").trim();
    return `zeroExportPreview:selected:${objectName}:${record}`;
  }

  get previewButtonLabel() {
    return this.isLoading ? "Generating..." : "Preview PDF";
  }

  get saveButtonLabel() {
    return this.isSaving ? "Saving..." : "Generate & Save PDF";
  }

  get downloadButtonLabel() {
    return this.isLoading ? "Generating..." : "Download PDF";
  }

  get isSaveDisabled() {
    return this.isPreviewDisabled || this.isSaving;
  }

  get hasPdfAttachments() {
    return (this.pdfAttachments || []).length > 0;
  }

  get isOverrideDisabled() {
    return (
      this.isLoading ||
      !this.recordId ||
      !this.objectApiName ||
      !this.selectedTemplate
    );
  }

  get overrideButtonLabel() {
    return "Override Template";
  }

  async loadTemplates() {
    this.isLoading = true;
    try {
      const rows = (await listTemplates()) || [];
      this.templates = rows.filter((row) => {
        const templateType = String(row.templateType || "")
          .trim()
          .toLowerCase();
        return (
          row.hasActiveContent && templateType === this.normalizedObjectApiName
        );
      });

      const storedTemplateKey = this.loadStoredTemplateKey();
      if (
        storedTemplateKey &&
        this.templates.some((t) => t.templateKey === storedTemplateKey)
      ) {
        this.selectedTemplateKey = storedTemplateKey;
      } else {
        this.selectedTemplateKey = "";
        this.clearStoredTemplateKey();
      }
    } catch (error) {
      this.templates = [];
      this.selectedTemplateKey = "";
      this.clearStoredTemplateKey();
      this.showError("Load Templates Failed", this.extractErrorMessage(error));
    } finally {
      this.isLoading = false;
    }
  }

  async loadPdfAttachments() {
    if (!this.recordId) {
      this.pdfAttachments = [];
      return;
    }

    try {
      this.pdfAttachments =
        (await getRecordPdfAttachments({ recordId: this.recordId })) || [];
    } catch (error) {
      this.pdfAttachments = [];
      this.showError("Load PDF Links Failed", this.extractErrorMessage(error));
    }
  }

  handleTemplateChange(event) {
    this.selectedTemplateKey = event.target.value;
    if (this.selectedTemplateKey) {
      this.persistSelectedTemplateKey(this.selectedTemplateKey);
    } else {
      this.clearStoredTemplateKey();
    }
  }

  loadStoredTemplateKey() {
    try {
      return window.localStorage.getItem(this.selectionStorageKey) || "";
    } catch (e) {
      return "";
    }
  }

  persistSelectedTemplateKey(templateKey) {
    try {
      window.localStorage.setItem(this.selectionStorageKey, templateKey);
    } catch (e) {
      console.error("Error setting item from local Storage");
    }
  }

  clearStoredTemplateKey() {
    try {
      window.localStorage.removeItem(this.selectionStorageKey);
    } catch (e) {
      console.error("Error removing item from local Storage");
    }
  }

  async handlePreview() {
    const selected = this.selectedTemplate;
    if (!selected) {
      this.showError("Template Required", "Please select a template.");
      return;
    }

    let previewWindow;
    this.isLoading = true;
    try {
      previewWindow = window.open("", "_blank");
      if (!previewWindow) {
        throw new Error(
          "Popup was blocked. Please allow popups for this site.",
        );
      }

      const latestTemplates = (await listTemplates()) || [];
      const latestSelected = latestTemplates.find(
        (row) => row.templateKey === selected.templateKey,
      );
      const activeVersionId = latestSelected?.versionId;

      const body = await getActiveTemplateBody({
        templateKey: selected.templateKey,
      });
      if (!body) {
        throw new Error("Template body is empty.");
      }

      let schema = JSON.parse(body);

      if (activeVersionId && this.recordId) {
        const recordDataJson = await getRecordDataByVersion({
          templateVersionId: activeVersionId,
          recordId: this.recordId,
        });

        const mergedJson = await mergeTemplate({
          templateJson: JSON.stringify(schema),
          recordData: recordDataJson,
        });

        schema = JSON.parse(mergedJson);
      }

      const base64Pdf = await jsonToPdf({ jsonSchema: JSON.stringify(schema) });
      const byteCharacters = atob(base64Pdf);
      const byteNumbers = new Array(byteCharacters.length);
      for (let i = 0; i < byteCharacters.length; i++) {
        byteNumbers[i] = byteCharacters.charCodeAt(i);
      }
      const byteArray = new Uint8Array(byteNumbers);
      const blob = new Blob([byteArray], { type: "application/pdf" });
      const url = window.URL.createObjectURL(blob);

      const templateName = selected.name || "Preview";
      const safeTitle = templateName.replace(/[<>"]/g, "");
      const fileName = `${safeTitle}.pdf`;

      previewWindow.location.href = url;
      previewWindow.focus();

      // Best-effort: set a meaningful tab title after navigation.
      // eslint-disable-next-line @lwc/lwc/no-async-operation
      setTimeout(() => {
        previewWindow.document.title = fileName;
        window.URL.revokeObjectURL(url);
      }, 1000);
    } catch (error) {
      if (previewWindow && !previewWindow.closed) {
        previewWindow.close();
      }
      this.showError("Preview Failed", this.extractErrorMessage(error));
    } finally {
      this.isLoading = false;
    }
  }

  async handleDownload() {
    const selected = this.selectedTemplate;
    if (!selected) {
      this.showError("Template Required", "Please select a template.");
      return;
    }

    this.isLoading = true;
    try {
      const { base64Pdf, fileName } = await this.buildGeneratedPdf(selected);
      const byteCharacters = atob(base64Pdf);
      const byteArray = new Uint8Array(byteCharacters.length);
      for (let i = 0; i < byteCharacters.length; i++) {
        byteArray[i] = byteCharacters.charCodeAt(i);
      }
      const blob = new Blob([byteArray], { type: "application/pdf" });
      const url = window.URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = fileName;
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      // eslint-disable-next-line @lwc/lwc/no-async-operation
      setTimeout(() => window.URL.revokeObjectURL(url), 100);
    } catch (error) {
      this.showError("Download Failed", this.extractErrorMessage(error));
    } finally {
      this.isLoading = false;
    }
  }

  async handleSaveAndGenerate() {
    const selected = this.selectedTemplate;
    if (!selected) {
      this.showError("Template Required", "Please select a template.");
      return;
    }

    this.isSaving = true;
    let previewWindow;
    try {
      const generatedPdf = await this.buildGeneratedPdf(selected);
      const savedFile = await savePdfToRecord({
        recordId: this.recordId,
        fileName: generatedPdf.fileName,
        base64Pdf: generatedPdf.base64Pdf,
      });

      this.pdfAttachments = [savedFile, ...(this.pdfAttachments || [])];
      this.dispatchEvent(
        new ShowToastEvent({
          title: "PDF Saved",
          message: `${generatedPdf.fileName} was attached to the record.`,
          variant: "success",
        }),
      );
    } catch (error) {
      if (previewWindow && !previewWindow.closed) {
        previewWindow.close();
      }
      this.showError("Save & Generate Failed", this.extractErrorMessage(error));
    } finally {
      this.isSaving = false;
    }
  }

  async handleOverride() {
    const selected = this.selectedTemplate;
    if (!selected) {
      this.showError("Template Required", "Please select a template.");
      return;
    }

    this.isLoading = true;
    try {
      // Get or create override record
      const overrideResult = await getOrCreateOverride({
        templateId: selected.templateId,
        recordId: this.recordId,
      });

      if (!overrideResult || !overrideResult.overrideId) {
        throw new Error("Failed to create override record");
      }

      // Build URL with parameters
      const baseUrl = `/c/zeroExportUserModeApp.app`;
      const params = new URLSearchParams({
        overrideId: overrideResult.overrideId,
        templateId: selected.templateId,
        recordId: this.recordId,
        lastModified: overrideResult.lastModified || "",
      });

      const fullUrl = `${baseUrl}?${params.toString()}`;

      // Open in new window
      const editorWindow = window.open(fullUrl, "_blank");
      if (!editorWindow) {
        throw new Error(
          "Popup was blocked. Please allow popups for this site.",
        );
      }

      editorWindow.focus();
    } catch (error) {
      this.showError("Override Failed", this.extractErrorMessage(error));
    } finally {
      this.isLoading = false;
    }
  }

  async buildGeneratedPdf(selected) {
    const latestTemplates = (await listTemplates()) || [];
    const latestSelected = latestTemplates.find(
      (row) => row.templateKey === selected.templateKey,
    );
    const activeVersionId = latestSelected?.versionId;

    const body = await getActiveTemplateBody({
      templateKey: selected.templateKey,
    });
    if (!body) {
      throw new Error("Template body is empty.");
    }

    let schema = JSON.parse(body);

    if (activeVersionId && this.recordId) {
      const recordDataJson = await getRecordDataByVersion({
        templateVersionId: activeVersionId,
        recordId: this.recordId,
      });

      const mergedJson = await mergeTemplate({
        templateJson: JSON.stringify(schema),
        recordData: recordDataJson,
      });

      schema = JSON.parse(mergedJson);
    }

    const base64Pdf = await jsonToPdf({ jsonSchema: JSON.stringify(schema) });
    const fileName = this.buildPdfFileName(selected?.name);
    return { base64Pdf, fileName };
  }

  buildPdfFileName(templateName) {
    const rawName = String(templateName || "Preview").trim();
    const safeName = rawName
      .replace(/[^a-zA-Z0-9 _-]/g, "")
      .replace(/\s+/g, "_")
      .replace(/^_+|_+$/g, "");
    return `${safeName || "Preview"}.pdf`;
  }

  extractErrorMessage(error) {
    if (Array.isArray(error?.body)) {
      return error.body.map((e) => e.message).join(", ");
    }
    return error?.body?.message || error?.message || "Unknown error";
  }

  showError(title, message) {
    this.dispatchEvent(
      new ShowToastEvent({
        title,
        message,
        variant: "error",
      }),
    );
  }
}