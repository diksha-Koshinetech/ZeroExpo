import { LightningElement, api } from 'lwc';

const VALID_VARIANTS = ['default', 'secondary', 'ghost', 'destructive', 'success', 'panel-close'];
const VALID_TYPES = ['button', 'submit', 'reset'];
const VALID_SIZES = ['default', 'xs', 'sm', 'lg', 'icon', 'icon-xs', 'icon-sm', 'icon-lg'];

export default class Button extends LightningElement {
  @api customBg = '';
  @api customColor = '';
  @api label = '';
  @api ariaLabel = '';
  @api iconName = '';
  @api disabled = false;
  @api hasSlot = false;

  _variant = 'default';
  _type = 'button';
  _size = 'default';
  _iconVariant = '';

  @api
  get variant() { return this._variant; }
  set variant(value) { this._variant = VALID_VARIANTS.includes(value) ? value : 'default'; }

  @api
  get type() { return this._type; }
  set type(value) { this._type = VALID_TYPES.includes(value) ? value : 'button'; }

  @api
  get size() { return this._size; }
  set size(value) { this._size = VALID_SIZES.includes(value) ? value : 'default'; }

  @api
  get iconVariant() { return this._iconVariant; }
  set iconVariant(value) { this._iconVariant = value; }

  // Auto-derives inverse if customColor is white, but parent can override via icon-variant
  get computedIconVariant() {
    if (this._iconVariant) return this._iconVariant;
    if (this.customColor === '#ffffff' || this.customColor === 'white') return 'inverse';
    return '';
  }

  get computedAriaLabel() {
    return this.ariaLabel || this.label || null;
  }

  get computedStyle() {
    const styles = [];
    if (this.customBg) styles.push(`background-color: ${this.customBg}; border-color: ${this.customBg}`);
    if (this.customColor) {
      styles.push(`color: ${this.customColor}`);
      styles.push(`--lwc-colorTextIconDefault: ${this.customColor}`);
      styles.push(`--sds-c-icon-color-foreground-default: ${this.customColor}`);
    }
    return styles.join('; ') || null;
  }

  get computedClass() {
    const sizeClass = this._size === 'default' ? 'btn--default-size' : `btn--${this._size}`;
    const classes = ['btn', `btn--${this._variant}`, sizeClass];
    if (this.disabled) classes.push('btn--disabled');
    if (this.iconName && this.label) classes.push('btn--with-icon');
    if (this.iconName && !this.label && !this.hasSlot) classes.push('btn--icon-only');
    return classes.join(' ');
  }

  handleClick(event) {
    if (this.disabled) {
      event.stopPropagation();
      event.preventDefault();
      return;
    }
    this.dispatchEvent(new CustomEvent('buttonclick', {
      detail: { variant: this._variant, label: this.label }
    }));
  }
}