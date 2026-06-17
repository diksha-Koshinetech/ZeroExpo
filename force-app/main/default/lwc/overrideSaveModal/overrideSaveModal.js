import { LightningElement, api } from "lwc";

export default class OverrideSaveModal extends LightningElement {
  @api visible = false;
  zIndex = 9000;

  handleCancel() {
    this.dispatchEvent(
      new CustomEvent("cancel", {}),
    );
  }

  handleDiscard() {
    this.dispatchEvent(
      new CustomEvent("discard", {}),
    );
  }

  handleSave() {
    this.dispatchEvent(
      new CustomEvent("save", {}),
    );
  }
}