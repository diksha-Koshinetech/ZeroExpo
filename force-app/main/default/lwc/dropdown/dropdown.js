import { LightningElement, api, track } from 'lwc';

const VALID_VARIANTS = ['default', 'secondary', 'ghost'];

export default class Dropdown extends LightningElement {
    @api label = '';
    @api iconName = '';
    @api title = '';
    @api heading = '';
    @api emptyLabel = 'No options';
    @api value = '';

    @api
    get variant() { return this._variant; }
    set variant(v) { this._variant = VALID_VARIANTS.includes(v) ? v : 'default'; }
    _variant = 'default';

    @api
    get options() { return this._options; }
    set options(value) {
        this._options = (value || []).map(opt => ({
            ...opt,
            itemClass: `dropdown-item${opt.value === this.value ? ' dropdown-item--selected' : ''}${opt.disabled ? ' dropdown-item--disabled' : ''}`
        }));
    }
    _options = [];

    @track isOpen = false;
    @track opensUpward = false;

    get triggerClass() {
        return `dropdown-trigger dropdown-trigger--${this._variant}${this.isOpen ? ' dropdown-trigger--open' : ''}`;
    }

    get popoverClass() {
        return `dropdown-popover${this.opensUpward ? ' dropdown-popover--up' : ''}`;
    }

    get hasOptions() {
        return this._options && this._options.length > 0;
    }

    handleToggle(event) {
        event.stopPropagation();
        if (!this.isOpen) {
            const trigger = this.template.querySelector('.dropdown-trigger');
            if (trigger) {
                const rect = trigger.getBoundingClientRect();
                const spaceBelow = window.innerHeight - rect.bottom;
                this.opensUpward = spaceBelow < 260;
            }
        }
        this.isOpen = !this.isOpen;
    }

    handleScrimClick() {
        this.isOpen = false;
    }

    handleSelect(event) {
        event.stopPropagation();
        const selectedValue = event.currentTarget.dataset.value;
        const option = (this._options || []).find(o => o.value === selectedValue);
        if (option?.disabled) return;
        this.isOpen = false;
        this.dispatchEvent(new CustomEvent('change', {
            detail: { value: selectedValue }
        }));
    }
}