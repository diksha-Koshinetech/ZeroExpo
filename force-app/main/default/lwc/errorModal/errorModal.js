import { LightningElement, api } from "lwc";

export default class ErrorModal extends LightningElement {
  @api title = "Error";
  @api message = "";
  @api visible = false;
  zIndex = 2300;

  handleClose() {
    this.dispatchEvent(
      new CustomEvent("close", {
      }),
    );
  }
}