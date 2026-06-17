import { LightningElement, api } from "lwc";

export default class DeleteSectionModal extends LightningElement {
  @api visible = false;
  @api heading = "Confirm";
  @api message = "Are you sure you want to proceed?";
  @api confirmLabel = "Confirm";
  @api cancelLabel = "Cancel";
  @api variant = "destructive";

  get confirmButtonVariant() {
    return this.variant === "destructive" ? "destructive" : "default";
  }

  handleCancel() {
    this.dispatchEvent(new CustomEvent("cancel"));
  }

  handleConfirm() {
    this.dispatchEvent(new CustomEvent("confirm"));
  }
}