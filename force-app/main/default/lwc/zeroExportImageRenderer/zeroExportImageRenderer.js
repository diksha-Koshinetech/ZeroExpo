import { LightningElement, api, track } from "lwc";
import { styleObjectToString } from "c/editorUtils";
import getImagesForTemplateApex from "@salesforce/apex/ZeroExportImageService.getImagesForTemplate";
import getStyleByKey from "@salesforce/apex/DocIntentDefaultBaseStyles.getStyleByKey";

const SF_FILE_URL_PREFIX = "/sfc/servlet.shepherd/document/download/";

export default class ZeroExportImageRenderer extends LightningElement {
  @api sectionId;

  _templateId;
  @api
  get templateId() { return this._templateId; }
  set templateId(val) {
    const prev = this._templateId;
    this._templateId = val;
    if (val && val !== prev) {
      this._loadImages();
    }
  }

  _imageUploadCount = 0;
  @api
  get imageUploadCount() { return this._imageUploadCount; }
  set imageUploadCount(val) {
    if (val > 0 && val !== this._imageUploadCount) {
      this._imageUploadCount = val;
      this._loadImages();
    }
  }

  _node;
  @api
  get node() { return this._node; }
  set node(val) {
    const prevValue = this._node?.value;
    this._node = val;
    // Only auto-refresh when the URL was changed programmatically (e.g. post-upload),
    // not while the user is actively typing in the URL input (_userEditing guard).
    if (
      !this._userEditing &&
      val?.value !== prevValue &&
      val?.value?.startsWith(SF_FILE_URL_PREFIX) &&
      this.hasTemplateContext
    ) {
      this._loadImages();
    }
  }

  @track availableImages = [];
  @track isLoading = false;
  @track _imageBaseStyle = "";

  // True while the user is typing in the URL input — prevents the node setter
  // from firing an Apex call on every keystroke.
  _userEditing = false;

  connectedCallback() {
    getStyleByKey({ key: "image.base" })
      .then((style) => {
        this._imageBaseStyle = styleObjectToString(style || {});
      })
      .catch(() => {});
  }

  get computedStyle() {
    const nodeStyle = styleObjectToString(this.node?.style || {});
    if (!this._imageBaseStyle) return nodeStyle;
    return nodeStyle ? `${this._imageBaseStyle}; ${nodeStyle}` : this._imageBaseStyle;
  }

  get hasTemplateContext() {
    return !!this.templateId;
  }

  get imageDropdownOptions() {
    if (!this.hasTemplateContext) return [];
    const currentUrl = this.node?.value || "";
    return (this.availableImages || []).map((img) => {
      const isCurrentlyPlaced = img.imageUrl === currentUrl;
      return {
        label: img.label || img.contentDocumentId,
        value: img.imageUrl,
        disabled: isCurrentlyPlaced,
        description: isCurrentlyPlaced ? "Already placed here" : null,
      };
    });
  }

  get imageDropdownLabel() {
    if (!this.hasTemplateContext) return "No template selected";
    if (this.isLoading) return "Loading...";
    const currentUrl = this.node?.value || "";
    if (currentUrl) {
      const match = (this.availableImages || []).find((img) => img.imageUrl === currentUrl);
      if (match) return match.label || "Select Existing Image";
    }
    return "Select Existing Image";
  }

  get dropdownEmptyLabel() {
    if (!this.hasTemplateContext) return "No template selected";
    return "No images uploaded yet";
  }

  // ── URL input ────────────────────────────────────────────────────────────

  handleInput(event) {
    this._userEditing = true;
    this._dispatchUpdate({ value: event.target.value });
  }

  handleValueChange(event) {
    this._userEditing = true;
    this._dispatchUpdate({ value: event.target.value });
  }

  handleBlur() {
    this._userEditing = false;
  }

  // ── Upload button → event caught by zeroExportBuilder ───────────────────

  handleOpenUpload() {
    this.dispatchEvent(
      new CustomEvent("requestimageupload", {
        detail: {
          templateId: this.templateId,
          nodeId: this.node?.id || "",
          sectionId: this.sectionId,
        },
      })
    );
  }

  // ── Select existing image — just update node value (UI state only) ───────

  handleImageSelect(event) {
    if (!this.hasTemplateContext) return;
    // event.detail.value is the imageUrl (set as option value in imageDropdownOptions)
    this._dispatchUpdate({ value: event.detail.value });
  }

  // Called by zeroExportBuilder after upload to refresh the dropdown
  @api
  refreshImages() {
    this._loadImages();
  }

  // ── Private ──────────────────────────────────────────────────────────────

  async _loadImages() {
    this.isLoading = true;
    try {
      this.availableImages = await getImagesForTemplateApex({ templateId: this.templateId });
    } catch (_) {
      this.availableImages = [];
    } finally {
      this.isLoading = false;
    }
  }

  _dispatchUpdate(patch) {
    const updatedNode = { ...this.node, ...patch };
    this.dispatchEvent(
      new CustomEvent("childupdate", {
        detail: { child: updatedNode, sectionId: this.sectionId },
      })
    );
  }
}