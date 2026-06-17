import { LightningElement, api } from 'lwc';

const VALID_TYPES    = ['text', 'search', 'email', 'password', 'number', 'tel', 'url'];
const VALID_VARIANTS = ['default', 'filled'];

export default class Input extends LightningElement {
    @api label       = '';
    @api placeholder = '';
    @api iconName    = '';
    @api disabled    = false;
    @api name        = '';

    @api
    get value() { return this._value; }
    set value(v) { this._value = v == null ? '' : String(v); }
    _value = '';

    @api
    get type() { return this._type; }
    set type(v) { this._type = VALID_TYPES.includes(v) ? v : 'text'; }
    _type = 'text';

    @api
    get variant() { return this._variant; }
    set variant(v) { this._variant = VALID_VARIANTS.includes(v) ? v : 'default'; }
    _variant = 'default';

    get containerClass() {
        return `input-container input-container--${this._variant}`;
    }

    get wrapClass() {
        return this.iconName ? 'input-wrap input-wrap--with-icon' : 'input-wrap';
    }

    handleInput(event) {
        const newValue = event.target.value;
        this._value = newValue;
        this.dispatchEvent(new CustomEvent('input', {
            detail: { value: newValue, name: this.name },
        }));
    }

    handleChange(event) {
        this.dispatchEvent(new CustomEvent('change', {
            detail: { value: event.target.value, name: this.name },
        }));
    }

    handleFocus() {
        this.dispatchEvent(new CustomEvent('focus'));
    }

    handleBlur() {
        this.dispatchEvent(new CustomEvent('blur'));
    }
}