import { LightningElement, wire, track } from 'lwc';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';

//Lead Object and Fields
import LEAD_OBJECT from '@salesforce/schema/Lead';
import TAX_RATE_FIELD from '@salesforce/schema/Lead.Tax_Rate__c';

//Sample Order Object and Fields
import SAMPLE_ORDER_OBJECT from '@salesforce/schema/Sample_Order__c';
import SALES_GROUP_FIELD from '@salesforce/schema/Sample_Order__c.Sales_Group__c';
import SALES_PERSON_FIELD from '@salesforce/schema/Sample_Order__c.Sales_Person__c';
import DELIVERY_METHOD_FIELD from '@salesforce/schema/Sample_Order__c.Delivery_Method__c';

//Account Object and Fields
import ACCOUNT_OBJECT from '@salesforce/schema/Account';
import BILLINGCOUNTRYCODE_FIELD from '@salesforce/schema/Account.BillingCountryCode';

export default class OrderPage extends LightningElement {
    taxOptions = [];
    salesGroupOptions = [];
    salesPersonOptions = [];
    countryOptions = [];

    orderLinesData = [];
    attachmentsData = [];

    orderLinesColumns = [
        { label: 'Line', fieldName: 'line', type: 'number' },
        { label: 'Image', fieldName: 'line', type: 'number' },
        { label: 'Product Code', fieldName: 'productCode' },
        { label: 'Product Description', fieldName: 'description' },
        { label: 'Quantity', fieldName: 'quantity', type: 'number' },
        { label: 'Shipped', fieldName: 'shipped', type: 'number' },
        { label: 'Invoiced', fieldName: 'invoiced', type: 'number' },
        { label: 'Unit Price', fieldName: 'unitPrice', type: 'currency' },
        { label: 'Unit', fieldName: 'unit' },
        { label: 'Discount', fieldName: 'discount', type: 'percent' },
        { label: 'Disc. Price', fieldName: 'discountPrice', type: 'currency' },
        { label: 'Tax Rate', fieldName: 'taxRate', type: 'currency' },
        { label: 'Line Total', fieldName: 'lineTotal', type: 'currency' },
        { label: 'Margin', fieldName: 'margin', type: 'percent' },
        {
            type: 'button-icon',
            fixedWidth: 60,
            typeAttributes: {
                iconName: 'utility:delete',
                title: 'Delete',
                variant: 'bare',
                alternativeText: 'Delete'
            }
        }
    ];

    attachmentsColumns = [
        { label: 'File Name', fieldName: 'fileName' },
        { label: 'File Size', fieldName: 'fileSize' },
        { label: 'Attached On', fieldName: 'attachedOn' },
        { label: 'Attached By', fieldName: 'attachedBy' },
        {
            type: 'button-icon',
            fixedWidth: 60,
            typeAttributes: {
                iconName: 'utility:delete',
                title: 'Delete',
                variant: 'bare',
                alternativeText: 'Delete'
            }
        }
    ];

    warehouseOptions = [
        { label: '3PL - New Jersey USA', value: '3PL - New Jersey USA' },
        { label: 'LUK - Holding SYD AU', value: 'LUK - Holding SYD AU' },
        { label: 'LUK - Sydney AU', value: 'LUK - Sydney AU' },
        { label: 'MYC Holding', value: 'MYC Holding' },
        { label: 'Neon Cosmetics', value: 'Neon Cosmetics' },
        { label: 'USA - Stock In Transit', value: 'USA - Stock In Transit' },
    ];
    
    @wire(getObjectInfo, { objectApiName: LEAD_OBJECT })
    leadInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$leadInfo.data.defaultRecordTypeId',
        fieldApiName: TAX_RATE_FIELD
    })
    wiredTaxRate({ data, error }) {
        if (data) {
            this.taxOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));
        } else if (error) {
            console.error('Error loading Tax Rate picklist:', error);
        }
    }

    @wire(getObjectInfo, { objectApiName: ACCOUNT_OBJECT })
    accInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$accInfo.data.defaultRecordTypeId',
        fieldApiName: BILLINGCOUNTRYCODE_FIELD
    })
    wiredTaxRate({ data, error }) {
        if (data) {
            this.countryOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));
        } else if (error) {
            console.error('Error loading Tax Rate picklist:', error);
        }
    }

    @wire(getObjectInfo, { objectApiName: SAMPLE_ORDER_OBJECT })
    sampleOrderInfo;

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: SALES_GROUP_FIELD
    })
    wiredSalesGroup({ data, error }) {
        if (data) {
            this.salesGroupOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));

        } else if (error) {
            console.error('Error loading Tax Rate picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: SALES_PERSON_FIELD
    })
    wiredSalesPerson({ data, error }) {
        if (data) {
            this.salesPersonOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));

        } else if (error) {
            console.error('Error loading Tax Rate picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: DELIVERY_METHOD_FIELD
    })
    wiredDeliveryMethod({ data, error }) {
        if (data) {
            this.deliveryMethodOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));

        } else if (error) {                                                                                                                                             
            console.error('Error loading Tax Rate picklist:', error);
        }
    }

    contactOptions = [
        { label: '--None--', value: '--None--' }
    ];

    addressOptions = [
        { label: '--None--', value: '--None--' }
    ];

    templateOptions = [
        { label: '--None--', value: '--None--' }
    ];

    packingOptions = [
        { label: '--None--', value: '--None--' }
    ];
}