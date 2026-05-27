import { LightningElement, api, track } from 'lwc';

export default class DataTable extends LightningElement {

    @api data;
    @api columns;
    @api keyField = 'id';
    @api hideCheckboxColumn = false;
    @api sortedBy;
    @api sortedDirection = 'asc';
    @api showRowNumber = false;

    @track draftValues = [];

    // Handle row action like Edit/Delete
    handleRowAction(event) {
        this.dispatchEvent(
            new CustomEvent('rowaction', {
                detail: event.detail
            })
        );
    }

    // Handle inline save
    handleSave(event) {
        this.draftValues = event.detail.draftValues;

        this.dispatchEvent(
            new CustomEvent('save', {
                detail: event.detail
            })
        );

        // Clear drafts after save
        this.draftValues = [];
    }

    // Handle sorting
    handleSort(event) {
        this.dispatchEvent(
            new CustomEvent('sort', {
                detail: event.detail
            })
        );
    }

    get isTableEmpty() {
        return !this.data || this.data.length === 0;
    }

}