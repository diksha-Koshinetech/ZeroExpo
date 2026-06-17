import { LightningElement, api } from 'lwc';

const VALID_VARIANTS = ['default', 'success', 'warning', 'danger', 'info', 'neutral'];

export default class Badge extends LightningElement {
    @api label = '';

    @api
    get variant() { return this._variant; }
    set variant(value) { this._variant = VALID_VARIANTS.includes(value) ? value : 'default'; }
    _variant = 'default';

    /** Show a colored dot before the label */
    @api dot = false;

    get dotVisible() { return this.dot || this.dot === 'true'; }

    get computedClass() {
        return `badge badge--${this._variant}`;
    }
}