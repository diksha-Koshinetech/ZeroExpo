import { LightningElement, api } from "lwc";

const SIZES = {
  md: "max-w-md",
  lg: "max-w-2xl",
  xl: "max-w-[860px]",
};

const FOCUSABLE =
  'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

export default class AlertDialog extends LightningElement {
  @api visible = false;
  @api title = "";
  @api role = "dialog";
  @api size = "md";
  @api zIndex = 2200;

  _previousFocus = null;
  _boundKeyDown = null;

  get overlayStyle() {
    return `z-index: ${this.zIndex};`;
  }

  get sectionClass() {
    const size = SIZES[this.size] || SIZES.md;
    return `relative w-full ${size} rounded-lg border border-gray-200 bg-white shadow-lg flex flex-col max-h-[90vh]`;
  }

  renderedCallback() {
    if (this.visible) {
      this._openFocus();
    }
  }

  disconnectedCallback() {
    this._teardown();
  }

  _openFocus() {
    if (!this._previousFocus) {
      this._previousFocus = document.activeElement;
    }
    const section = this.template.querySelector("section");
    if (!section) return;
    const first = section.querySelector(FOCUSABLE);
    (first || section).focus();
    if (!this._boundKeyDown) {
      this._boundKeyDown = this._handleKeyDown.bind(this);
      section.addEventListener("keydown", this._boundKeyDown);
    }
  }

  _teardown() {
    const section = this.template.querySelector("section");
    if (section && this._boundKeyDown) {
      section.removeEventListener("keydown", this._boundKeyDown);
      this._boundKeyDown = null;
    }
    if (this._previousFocus) {
      try {
        this._previousFocus.focus();
      } catch (_) {
        // element may have been removed from DOM
      }
      this._previousFocus = null;
    }
  }

  _handleKeyDown(event) {
    if (event.key === "Escape") {
      event.stopPropagation();
      this.dispatchEvent(new CustomEvent("close"));
      return;
    }
    if (event.key !== "Tab") return;
    const section = this.template.querySelector("section");
    if (!section) return;
    const focusable = Array.from(section.querySelectorAll(FOCUSABLE));
    if (!focusable.length) return;
    const first = focusable[0];
    const last = focusable[focusable.length - 1];
    if (event.shiftKey) {
      if (document.activeElement === first) {
        event.preventDefault();
        last.focus();
      }
    } else {
      if (document.activeElement === last) {
        event.preventDefault();
        first.focus();
      }
    }
  }
}