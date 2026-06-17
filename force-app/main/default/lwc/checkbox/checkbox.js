import { LightningElement, api } from "lwc";

export default class Checkbox extends LightningElement {
  @api label = "";
  @api checked = false;
  @api disabled = false;
  @api name = "";

  handleChange(event) {
    this.dispatchEvent(
      new CustomEvent("change", {
        detail: { checked: event.target.checked, name: this.name },
      }),
    );
  }
}