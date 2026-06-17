import { LightningElement, api, track } from "lwc";
import uploadImageApex from "@salesforce/apex/ZeroExportImageService.uploadImage";

const MAX_FILE_BYTES = 2 * 1024 * 1024; // 2 MB client-side guard

export default class ZeroExportImageUploadModal extends LightningElement {
  @api visible = false;
  @api templateId;

  @track uploadLabel = "";
  @track uploadError = "";
  @track isLoading = false;
  @track selectedFile = null;
  @track selectedFileDataUrl = null;

  // Prevents a completed-but-cancelled upload from applying its result
  _cancelled = false;

  get hasTemplateContext() {
    return !!this.templateId;
  }

  get uploadButtonLabel() {
    return this.isLoading ? "Uploading..." : "Upload";
  }

  handleFileChange(event) {
    const file = event.target.files[0];
    if (!file) return;
    if (file.size > MAX_FILE_BYTES) {
      this.uploadError = "Image must be under 2 MB.";
      this.selectedFile = null;
      this.selectedFileDataUrl = null;
      return;
    }
    this.uploadError = "";
    this.selectedFile = file;
    if (!this.uploadLabel) {
      this.uploadLabel = file.name.replace(/\.[^.]+$/, "");
    }
    // Read once; reuse the data URL for both preview and upload base64 extraction
    const reader = new FileReader();
    reader.onload = (e) => {
      this.selectedFileDataUrl = e.target.result;
    };
    reader.readAsDataURL(file);
  }

  handleLabelChange(event) {
    this.uploadLabel = event.target.value;
  }

  handleBackdropClick() {
    this._close();
  }

  handleClose() {
    this._close();
  }

  async handleUpload() {
    if (!this.selectedFile) {
      this.uploadError = "Please select a file.";
      return;
    }
    this._cancelled = false;
    this.isLoading = true;
    this.uploadError = "";
    try {
      // Reuse already-read data URL (set in handleFileChange) — avoids reading the file twice
      const base64 = this.selectedFileDataUrl
        ? this.selectedFileDataUrl.split(",")[1]
        : await this._readFileAsBase64(this.selectedFile);
      const result = await uploadImageApex({
        templateId: this.templateId,
        label: this.uploadLabel || this.selectedFile.name,
        base64Data: base64,
        fileName: this.selectedFile.name,
        contentType: this.selectedFile.type,
      });
      // Only apply the result if the user did not cancel while the call was in flight
      if (!this._cancelled) {
        this.dispatchEvent(
          new CustomEvent("uploadcomplete", {
            detail: {
              imageUrl: result.imageUrl,
              contentDocumentId: result.contentDocumentId,
              label: this.uploadLabel || this.selectedFile.name,
            },
          })
        );
        this._close();
      }
    } catch (err) {
      if (!this._cancelled) {
        this.uploadError = this._extractError(err);
      }
    } finally {
      this.isLoading = false;
    }
  }

  _close() {
    this._cancelled = true;
    this.isLoading = false;
    this.uploadLabel = "";
    this.uploadError = "";
    this.selectedFile = null;
    this.selectedFileDataUrl = null;
    this.dispatchEvent(new CustomEvent("close"));
  }

  _readFileAsBase64(file) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onload = (e) => resolve(e.target.result.split(",")[1]);
      reader.onerror = reject;
      reader.readAsDataURL(file);
    });
  }

  _extractError(err) {
    if (err?.body?.message) return err.body.message;
    if (err?.message) return err.message;
    return "An unexpected error occurred.";
  }
}