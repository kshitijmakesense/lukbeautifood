import { LightningElement, api, track } from 'lwc';
import searchRecords from '@salesforce/apex/LookupControllerProduct.searchRecords';

export default class CustomLookup extends LightningElement {
    @api label = 'Lookup';
    @api placeholder = 'Search...';
    @api iconName = 'standard:scan_card';
    @api objName;

    @api value;          // Record Id
    @api displayName;    // Record Name

    @api
    clear() {
        this.searchKey = '';
        this.recordsList = [];
    }

    @track recordsList = [];
    @track searchKey = '';
    @track isLoading = false;

    timeoutId;

    // Add this method to customLookupProduct.js
    @api
    setValue(recordId, recordName) {
        this.value = recordId;
        this.displayName = recordName;
        this.searchKey = recordName;
    }

    handleInput(event) {
        this.searchKey = event.target.value.trim();

        clearTimeout(this.timeoutId);

        if (this.searchKey.length < 2) {
            this.recordsList = [];
            return;
        }

        this.isLoading = true;

        this.timeoutId = setTimeout(() => {
            searchRecords({
                objectName: this.objName,
                searchKey: this.searchKey
            })
                .then(result => {
                    this.recordsList = result || [];
                })
                .catch(error => {
                    console.error('Lookup error:', error);
                    this.recordsList = [];
                })
                .finally(() => {
                    this.isLoading = false;
                });
        }, 400); // debounce
    }

    selectRecord(event) {
        const recordId = event.currentTarget.dataset.id;
        const selectedRecord = this.recordsList.find(r => r.Id === recordId);

        if (!selectedRecord) return;

        // Always send recordId and Name
        const detail = {
            recordId: selectedRecord.Id,
            recordName: selectedRecord.Name,
            record: selectedRecord  // Full record (has price, pack size if Product2)
        };

        this.searchKey = selectedRecord.Name;
        this.recordsList = [];

        this.dispatchEvent(new CustomEvent('recordselect', { detail }));
    }


    get comboboxClass() {
        const base = 'slds-combobox slds-dropdown-trigger slds-dropdown-trigger_click';
        return this.recordsList.length > 0 ? `${base} slds-is-open` : base;
    }

    get isDropdownOpen() {
        return this.recordsList.length > 0;
    }

    renderedCallback() {
    // Only set searchKey if value exists and searchKey is empty (to avoid overwriting user input)
    if (this.value && this.displayName && !this.searchKey) {
        this.searchKey = this.displayName;
    }
}

}