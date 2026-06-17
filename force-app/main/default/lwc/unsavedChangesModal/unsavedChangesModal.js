import { LightningElement, api } from "lwc";

export default class UnsavedChangesModal extends LightningElement {
  @api visible = false;
  @api showSave = false;

  handleCancel() {
    this.dispatchEvent(new CustomEvent("cancel"));
  }

  handleDiscard() {
    this.dispatchEvent(new CustomEvent("discard"));
  }

  handleSave() {
    this.dispatchEvent(new CustomEvent("save"));
  }
}