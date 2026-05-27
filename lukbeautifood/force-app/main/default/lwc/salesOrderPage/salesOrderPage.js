import { LightningElement, api, wire, track } from 'lwc';
import { getObjectInfo, getPicklistValues } from 'lightning/uiObjectInfoApi';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

//Sample Order Object and Fields
import SAMPLE_ORDER_OBJECT from '@salesforce/schema/Sample_Order__c';
import SALES_GROUP_FIELD from '@salesforce/schema/Sample_Order__c.Sales_Group__c';
import SALES_PERSON_FIELD from '@salesforce/schema/Sample_Order__c.Sales_Person__c';
import DELIVERY_METHOD_FIELD from '@salesforce/schema/Sample_Order__c.Delivery_Method__c';
import PACKING_SLIP_FIELD from '@salesforce/schema/Sample_Order__c.Packing_Slip_Template__c';
import SALES_ORDER_TEMPLATE_FIELD from '@salesforce/schema/Sample_Order__c.Sales_Order_Template__c';
import ORDER_STATUS_FIELD from '@salesforce/schema/Sample_Order__c.Order_Status__c';
import WAREHOUSE_CODE_FIELD from '@salesforce/schema/Sample_Order__c.WarehouseCode__c';

import createSampleOrder from '@salesforce/apex/SampleOrderController.createSampleOrder';
import getLeadDetails from '@salesforce/apex/SampleOrderController.getLeadDetails';
import getDeliveryAddressDetails from '@salesforce/apex/SampleOrderController.getDeliveryAddressDetails';

//Account Object and Fields
import ACCOUNT_OBJECT from '@salesforce/schema/Account';
import BILLINGCOUNTRYCODE_FIELD from '@salesforce/schema/Account.BillingCountryCode';
import { CurrentPageReference } from 'lightning/navigation';

export default class SalesOrderPage extends NavigationMixin(LightningElement) {
    @api recordId;

    @wire(CurrentPageReference)
    handlePageRef(pageRef) {
        const incomingRecordId = pageRef?.state?.c__recordId;

        if (incomingRecordId) {
            // Navigated from record detail page
            this.recordId = incomingRecordId;
            this.prefillFromLead(this.recordId);
        } else {
            // Opened fresh / from list view
            this.resetForm();
        }
    }

    resetForm() {
        // Core identifiers
        this.recordId = null;
        this.selectedCustomerId = null;
        this.leadId = null;
        this.leadName = null;

        // Main form
        this.formData = {};
        this.formData['Order Status'] = 'New';

        // Address
        this.deliveryAddressId = null;
        this.deliveryAddressName = null;

        // Line items
        this.orderLinesData = [];

        // Files
        this.uploadedFiles = [];
        this.uploadedFileIds = [];

        // Product line inputs
        this.selectedProduct = null;
        this.quantity = null;
        this.price = null;
        this.packSize = null;
        this.availability = null;
        this.discount = null;
        this.comments = '';

        // Clear lookup UI pills
        this.clearLookups();

        console.log('Form reset completed');
    }

    clearLookups() {
        const lookups = this.template.querySelectorAll('c-custom-lookup-product');
        lookups.forEach(lookup => {
            if (lookup.clear) {
                lookup.clear();
            }
        });
    }


    salesGroupOptions = [];
    orderStatus = 'New';
    orderStatusOptions = [];
    salesPersonOptions = [];
    warehouseCodeOptions = [];
    countryOptions = [];
    deliveryMethodOptions = [];
    packingOptions = [];
    templateOptions = [];

    orderLinesData = [];
    attachmentsData = [];

    @track selectedProduct;
    @track quantity = null;
    @track price = null;
    @track packSize = null;
    @track availability = null;
    @track discount = null;
    @track comments = '';

    @track formData = {};

    selectedCustomerId;

    labelToApiMap = {
        'Customer Code': 'Customer_Code_SF__c',
        'Customer Name': 'Customer_Name__c',
        'Customer Reference': 'Customer_Reference__c',
        'Discount (%)': 'Discount__c',
        'Tax Rate': 'Tax_Rate__c',
        'Order Warehouse': 'Order_Warehouse__c',
        'Delivery Method': 'Delivery_Method__c',
        'Delivery Instruction': 'Delivery_Instruction__c',
        'Delivery Contact': 'Delivery_Contact__c',
        'Delivery Address': 'Delivery_Address__c',
        'Address Line 1': 'Address_Line_1__c',
        'Address Line 2': 'Address_Line_2__c',
        'City': 'City__c',
        'State/Region': 'Delivery_Region__c',
        'Post Code': 'Delivery_PostCode__c',
        'Country': 'Country__c',
        'Order Status': 'Order_Status__c',
        'Sales Person': 'Sales_Person__c',
        'Sales Group': 'Sales_Group__c',
        'Order Date': 'Order_Date__c',
        'Required Date': 'Required_Date__c',
        'Sales Order Template': 'Sales_Order_Template__c',
        'Packing Slip Template': 'Packing_Slip_Template__c',
        'Warehouse Code': 'WarehouseCode__c'
    };

    orderLinesColumns = [
        { label: 'Line', fieldName: 'line', type: 'number' },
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
                alternativeText: 'Delete',
                name: 'delete'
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

    connectedCallback() {
        this.formData['Order Status'] = 'New';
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
            console.error('Error loading country picklist:', error);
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
            console.error('Error loading Sales Group picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: WAREHOUSE_CODE_FIELD
    })
    wiredWarehouseCode({ data, error }) {
        if (data) {
            this.warehouseCodeOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));
        } else if (error) {
            console.error('Error loading Sales Group picklist:', error);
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
            console.error('Error loading Sales Person picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: ORDER_STATUS_FIELD
    })
    wiredOrderStatus({ data, error }) {
        if (data) {
            // Filter out "Completed" from the picklist options
            this.orderStatusOptions = data.values
                .filter(v => v.value !== 'Completed')
                .map(v => ({
                    label: v.label,
                    value: v.value
                }));
        } else if (error) {
            console.error('Error loading Order Status picklist:', error);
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
            console.error('Error loading Delivery Method picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: PACKING_SLIP_FIELD
    })
    wiredPackingOption({ data, error }) {
        if (data) {
            this.packingOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));
        } else if (error) {
            console.error('Error loading Packing Slip picklist:', error);
        }
    }

    @wire(getPicklistValues, {
        recordTypeId: '$sampleOrderInfo.data.defaultRecordTypeId',
        fieldApiName: SALES_ORDER_TEMPLATE_FIELD
    })
    wiredTemplateOption({ data, error }) {
        if (data) {
            this.templateOptions = data.values.map(v => ({
                label: v.label,
                value: v.value
            }));
        } else if (error) {
            console.error('Error loading Sales Order Template picklist:', error);
        }
    }

    // Handle changes in main form fields (reactive binding) - FIXED: Use dataset.label
    handleFieldChange(event) {
        const fieldLabel = event.target.dataset.label;
        const value = event.target.value;
        if (fieldLabel && value !== undefined) {
            this.formData[fieldLabel] = value;

            // Update orderStatus property when Order Status changes
            if (fieldLabel === 'Order Status') {
                this.orderStatus = value;
            }

            console.log(`Captured: ${fieldLabel} = ${value}`); // Debug log - remove after testing
        }
    }

    taxRate = null;
    customerCode = null;
    discountVal = null;
    deliveryContact = null;
    @track deliveryAddressId = null;
    @track deliveryAddressName = null;
    @track leadId = null;
    @track leadName = null;
    salesPerson = null;
    salesGroup = null;

    prefillFromLead(leadId) {
        this.selectedCustomerId = leadId;

        getLeadDetails({ leadId })
            .then(lead => {
                if (!lead) return;

                this.leadId = lead.Id;
                this.leadName = lead.Name;

                const leadLookup = this.template.querySelector(
                    'c-custom-lookup-product[data-id="lead-lookup"]'
                );
                if (leadLookup && this.leadId) {
                    leadLookup.setValue(this.leadId, this.leadName);
                }

                this.taxRate = lead.Tax_Rate__c;
                this.customerCode = lead.Customer_Code_SF__c;
                this.discountVal = lead.Discount__c || 0;
                this.deliveryContact = lead.Delivery_Contact__c;

                this.deliveryAddressId = lead.Default_Delivery_Address__c;
                this.deliveryAddressName = lead.Default_Delivery_Address__r?.Name;

                // Map values
                this.formData['Customer Code'] = lead.Customer_Code_SF__c;
                this.formData['Tax Rate'] = lead.Tax_Rate__c;
                this.formData['Discount (%)'] = this.discountVal;
                this.formData['Delivery Address'] = this.deliveryAddressId;
                this.formData['Delivery Contact'] = lead.Delivery_Contact__c;

                // Sales Person
                if (lead.Salesperson__c) {
                    this.formData['Sales Person'] = lead.Salesperson__c;
                    this.updateComboboxValue('Sales Person', lead.Salesperson__c);
                }

                // Sales Group
                if (lead.Sales_Group_Name__c) {
                    this.formData['Sales Group'] = lead.Sales_Group_Name__c;
                    this.updateComboboxValue('Sales Group', lead.Sales_Group_Name__c);
                }

                // ✅ Set Delivery Address lookup UI
                const deliveryLookup = this.template.querySelector(
                    'c-custom-lookup-product[data-id="delivery-address-lookup"]'
                );
                if (deliveryLookup && this.deliveryAddressId) {
                    deliveryLookup.setValue(this.deliveryAddressId, this.deliveryAddressName);
                }

                // Fetch Delivery Address fields
                if (this.deliveryAddressId) {
                    this.populateDeliveryAddress(this.deliveryAddressId);
                }
            })
            .catch(error => {
                console.error('Error auto-populating Lead:', error);
            });
    }

    // handleCustomerSelect(event) {
    //     this.selectedCustomerId = event.detail.recordId;

    //     getLeadDetails({ leadId: this.selectedCustomerId })
    //         .then(lead => {
    //             console.log('Lead details:', lead);

    //             if (lead) {
    //                 this.taxRate = lead.Tax_Rate__c;
    //                 this.customerCode = lead.Customer_code__c;
    //                 this.discountVal = lead.Discount__c || 0;
    //                 this.deliveryContact = lead.Delivery_Contact__c;

    //                 this.deliveryAddressId = lead.Default_Delivery_Address__c;
    //                 this.deliveryAddressName = lead.Default_Delivery_Address__r?.Name;

    //                 // Autopopulate Sales Person
    //                 if (lead.Salesperson__c) {
    //                     this.formData['Sales Person'] = lead.Salesperson__c;
    //                     this.updateComboboxValue('Sales Person', lead.Salesperson__c);
    //                 }

    //                 // Autopopulate Sales Group
    //                 if (lead.Sales_Group_Name__c) {
    //                     this.formData['Sales Group'] = lead.Sales_Group_Name__c;
    //                     this.updateComboboxValue('Sales Group', lead.Sales_Group_Name__c);
    //                 }

    //                 this.formData['Customer Code'] = lead.Customer_code__c;
    //                 this.formData['Tax Rate'] = lead.Tax_Rate__c;
    //                 this.formData['Discount (%)'] = this.discountVal;
    //                 this.formData['Delivery Address'] = this.deliveryAddressId;
    //                 this.formData['Delivery Contact'] = lead.Delivery_Contact__c;

    //                 // Programmatically set the Delivery Address lookup value
    //                 const deliveryAddressLookup = this.template.querySelector('c-custom-lookup-product[data-id="delivery-address-lookup"]');
    //                 if (deliveryAddressLookup && this.deliveryAddressId && this.deliveryAddressName) {
    //                     deliveryAddressLookup.setValue(this.deliveryAddressId, this.deliveryAddressName);
    //                 }

    //                 // Fetch and populate delivery address fields if address is linked
    //                 if (this.deliveryAddressId) {
    //                     getDeliveryAddressDetails({ addressId: this.deliveryAddressId })
    //                         .then(address => {
    //                             if (address) {
    //                                 if (address.Street_Address_1__c) {
    //                                     this.formData['Address Line 1'] = address.Street_Address_1__c;
    //                                     this.updateInputValue('Address Line 1', address.Street_Address_1__c);
    //                                 }

    //                                 if (address.Street_Address_2__c) {
    //                                     this.formData['Address Line 2'] = address.Street_Address_2__c;
    //                                     this.updateInputValue('Address Line 2', address.Street_Address_2__c);
    //                                 }

    //                                 if (address.City__c) {
    //                                     this.formData['City'] = address.City__c;
    //                                     this.updateInputValue('City', address.City__c);
    //                                 }

    //                                 if (address.Region__c) {
    //                                     this.formData['State/Region'] = address.Region__c;
    //                                     this.updateInputValue('State/Region', address.Region__c);
    //                                 }

    //                                 if (address.Postal_Code__c) {
    //                                     this.formData['Post Code'] = address.Postal_Code__c;
    //                                     this.updateInputValue('Post Code', address.Postal_Code__c);
    //                                 }

    //                                 if (address.Country__c) {
    //                                     this.formData['Country'] = address.Country__c;
    //                                     this.updateComboboxValue('Country', address.Country__c);
    //                                 }
    //                             }
    //                         })
    //                         .catch(error => {
    //                             console.error('Error fetching Delivery Address from Lead:', error);
    //                         });
    //                 }

    //                 console.log('Populated Delivery Address:', this.deliveryAddressName);
    //             }
    //         })
    //         .catch(error => {
    //             console.error('Error fetching Lead details:', error);
    //         });
    // }

    handleCustomerSelect(event) {
        this.prefillFromLead(event.detail.recordId);
    }

    populateDeliveryAddress(addressId) {
        getDeliveryAddressDetails({ addressId })
            .then(address => {
                if (!address) return;

                if (address.Street_Address_1__c) {
                    this.formData['Address Line 1'] = address.Street_Address_1__c;
                    this.updateInputValue('Address Line 1', address.Street_Address_1__c);
                }

                if (address.Street_Address_2__c) {
                    this.formData['Address Line 2'] = address.Street_Address_2__c;
                    this.updateInputValue('Address Line 2', address.Street_Address_2__c);
                }

                if (address.City__c) {
                    this.formData['City'] = address.City__c;
                    this.updateInputValue('City', address.City__c);
                }

                if (address.Region__c) {
                    this.formData['State/Region'] = address.Region__c;
                    this.updateInputValue('State/Region', address.Region__c);
                }

                if (address.Postal_Code__c) {
                    this.formData['Post Code'] = address.Postal_Code__c;
                    this.updateInputValue('Post Code', address.Postal_Code__c);
                }

                if (address.Country__c) {
                    this.formData['Country'] = address.Country__c;
                    this.updateComboboxValue('Country', address.Country__c);
                }
            });
    }


    handleDeliveryContactSelect(event) {
        const contactId = event.detail.recordId;
        this.formData['Delivery Contact'] = contactId;
    }

    handleDeliveryAddressSelect(event) {
        const addressId = event.detail.recordId;
        this.formData['Delivery Address'] = addressId;

        // Fetch delivery address details and populate fields
        getDeliveryAddressDetails({ addressId: addressId })
            .then(address => {
                console.log('Delivery Address details:', address);

                if (address) {
                    // Populate the form fields
                    if (address.Street_Address_1__c) {
                        this.formData['Address Line 1'] = address.Street_Address_1__c;
                        this.updateInputValue('Address Line 1', address.Street_Address_1__c);
                    }

                    if (address.Street_Address_2__c) {
                        this.formData['Address Line 2'] = address.Street_Address_2__c;
                        this.updateInputValue('Address Line 2', address.Street_Address_2__c);
                    }

                    if (address.City__c) {
                        this.formData['City'] = address.City__c;
                        this.updateInputValue('City', address.City__c);
                    }

                    if (address.Region__c) {
                        this.formData['State/Region'] = address.Region__c;
                        this.updateInputValue('State/Region', address.Region__c);
                    }

                    if (address.Postal_Code__c) {
                        this.formData['Post Code'] = address.Postal_Code__c;
                        this.updateInputValue('Post Code', address.Postal_Code__c);
                    }

                    if (address.Country__c) {
                        this.formData['Country'] = address.Country__c;
                        this.updateComboboxValue('Country', address.Country__c);
                    }

                    console.log('Populated address fields from Delivery Address');
                }
            })
            .catch(error => {
                console.error('Error fetching Delivery Address details:', error);
                this.showToast('Error', 'Unable to fetch delivery address details', 'error');
            });
    }

    // Helper method to update lightning-input values
    updateInputValue(label, value) {
        const input = this.template.querySelector(`lightning-input[data-label="${label}"]`);
        if (input) {
            input.value = value;
        }
    }

    // Helper method to update lightning-combobox values
    updateComboboxValue(label, value) {
        const combobox = this.template.querySelector(`lightning-combobox[data-label="${label}"]`);
        if (combobox) {
            combobox.value = value;
        }
    }

    handleProductSelect(event) {
        this.selectedProduct = event.detail.record;  // Full Product2 record with all fields

        // Safely populate fields
        this.productId = this.selectedProduct.Id;
        this.price = this.selectedProduct.Default_Sell_Price__c || 0;
        this.packSize = this.selectedProduct.Pack_Size__c || 1;
        this.availability = this.selectedProduct.Available_Quantity__c || 0;
        this.discount = 0;  // Reset discount
        this.comments = '';

        // Update the lookup pill/text visually
        const lookup = this.template.querySelector('c-custom-lookup-product[data-id="product-lookup"]');
        if (lookup) {
            lookup.searchKey = this.selectedProduct.Name;
        }
    }

    get subTotal() {
        const qty = parseFloat(this.quantity) || 0;
        const price = parseFloat(this.price) || 0;
        const discount = parseFloat(this.discount) || 0;

        const discountedPrice = price * (1 - discount / 100);
        return (qty * discountedPrice).toFixed(2);
    }

    handleQuantityChange(event) {
        this.quantity = event.target.value;
    }

    // Handle changes in any line input field
    handleLineInputChange(event) {
        const field = event.target.dataset.field;
        if (field) {
            this[field] = event.target.value;
        }
    }

    addOrderLine() {
        if (!this.selectedProduct) {
            this.showToast('Error', 'Please select a product', 'error');
            return;
        }

        if (this.quantity < 1) {
            this.showToast('Error', 'Quantity must be at least 1', 'error');
            return;
        }

        const lineNumber = this.orderLinesData.length + 1;

        const newLine = {
            id: Date.now(),
            line: lineNumber,
            productId: this.selectedProduct.Id,
            productCode: this.selectedProduct.ProductCode || 'N/A',
            description: this.selectedProduct.Name,
            quantity: Number(this.quantity),
            shipped: 0,
            invoiced: 0,
            unitPrice: Number(this.price),
            unit: this.packSize ? this.packSize : 'EA',
            discount: Number(this.discount) / 100,
            discountPrice: Number(this.price) * (1 - Number(this.discount) / 100),
            taxRate: 0,
            lineTotal: Number(this.subTotal),
            margin: 0,
            packSize: this.packSize,
            availability: this.availability,
            comments: this.comments
        };

        this.orderLinesData = [...this.orderLinesData, newLine];
        this.clearLineFields();
    }

    // Clear inputs after adding
    clearLineFields() {
        this.selectedProduct = null;
        this.quantity = null;
        this.price = null;
        this.discount = null;
        this.availability = null;
        this.packSize = null;
        this.comments = '';

        // Force clear the custom lookup pill/text
        const productLookup = this.template.querySelector('c-custom-lookup-product[data-id="product-lookup"]');
        if (productLookup && productLookup.clear) {
            productLookup.clear();
        }
    }

    // Helper toast
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    handleRowAction(event) {
        const action = event.detail.action;
        const row = event.detail.row;

        if (action.iconName === 'utility:delete') {
            // Remove the row from the array
            this.orderLinesData = this.orderLinesData.filter(line => line.id !== row.id);

            // Re-number the lines
            this.orderLinesData = this.orderLinesData.map((line, index) => ({
                ...line,
                line: index + 1
            }));
        }
    }

    buildPayloadFromForm() {
        const payload = {};

        // Handle Customer Name from custom lookup
        if (this.selectedCustomerId) {
            payload['Customer_Name__c'] = this.selectedCustomerId;
        }
        if (this.deliveryAddressId) {
            payload['Delivery_Address__c'] = this.deliveryAddressId;
        }

        // Iterate label map and read from formData
        for (const [label, apiName] of Object.entries(this.labelToApiMap)) {
            // Skip Customer Name (already handled)
            if (label === 'Customer Name') continue;
            if (label === 'Delivery Address') continue;

            const val = this.formData[label];

            if (val !== undefined && val !== null && String(val).trim() !== '') {
                if (apiName === 'Order_Date__c' || apiName === 'Required_Date__c') {
                    // Validate and create Date object
                    const dateObj = new Date(val);
                    if (!isNaN(dateObj.getTime())) {
                        payload[apiName] = dateObj;
                    }
                    continue;
                }

                // Convert discount/tax to number
                if (apiName === 'Discount__c' || apiName === 'Tax_Rate__c') {
                    const parsed = parseFloat(String(val));
                    if (!isNaN(parsed)) {
                        payload[apiName] = parsed;
                    } else {
                        payload[apiName] = String(val); // Let Apex handle
                    }
                    continue;
                }

                // Default: send as-is (string for picklists/text)
                payload[apiName] = val;
            }
        }

        // Fallback for warehouse if needed
        if (!payload['Order_Warehouse__c'] && this.formData['Order Warehouse']) {
            payload['Order_Warehouse__c'] = this.formData['Order Warehouse'];
        }

        console.log('Built Payload:', payload); // Debug log - remove after testing
        return payload;
    }

    buildOrderLinesPayload() {
        return this.orderLinesData.map(line => ({
            productId: line.productId,
            comments: line.comments,
            quantity: line.quantity,
            unitPrice: line.unitPrice
        }));
    }
    uploadedFiles = [];
    uploadedFileIds = [];
    fileNamesText = '';

    get hasFiles() {
        return this.uploadedFiles.length > 0;
    }

    handleUploadFinished(event) {
        const files = event.detail.files;

        // IMPORTANT: create a new array reference to trigger UI
        this.uploadedFiles = [
            ...this.uploadedFiles,
            ...files.map(f => ({
                name: f.name,
                documentId: f.documentId
            }))
        ];

        this.uploadedFileIds = [
            ...this.uploadedFileIds,
            ...files.map(f => f.documentId)
        ];

        console.log('Uploaded Files:', this.uploadedFiles);
    }

    removeFile(event) {
        const documentId = event.target.dataset.id;

        // Remove file from UI list
        this.uploadedFiles = this.uploadedFiles.filter(f => f.documentId !== documentId);

        // Remove file ID from uploadedFileIds so that Apex does NOT save it
        this.uploadedFileIds = this.uploadedFileIds.filter(id => id !== documentId);
    }


    validateBeforeSave(payload) {
        if (!payload || Object.keys(payload).length === 0) {
            this.showToast('Validation', 'Please enter at least one field before saving.', 'warning');
            return false;
        }
        if (!payload.WarehouseCode__c || payload.WarehouseCode__c === '') {
            this.showToast('Validation', 'Warehouse Code is required.', 'error');
            return false;
        }

        if (payload.Order_Status__c === 'For Processing' && this.orderLinesData.length === 0) {
            this.showToast('Validation', 'Before setting the Order Status to "For Processing", you must add at least one Order Line.', 'warning');
            return false;
        }

        return true;
    }

    handleCancel() {
        if (window.history.length > 1) {
            window.history.back();
        } else {
            this[NavigationMixin.Navigate]({
                type: 'standard__objectPage',
                attributes: {
                    objectApiName: 'Sample_Order__c',
                    actionName: 'list'
                },
                state: {
                    filterName: '__Recent'
                }
            });
        }
    }

    // Called when Save is clicked
    handleSave() {
        const payload = this.buildPayloadFromForm();
        const orderLinesPayload = this.buildOrderLinesPayload();

        if (!this.validateBeforeSave(payload)) return;

        createSampleOrder({
            orderData: payload,
            orderLines: orderLinesPayload,
            fileIds: this.uploadedFileIds
        })
            .then((newId) => {
                this.showToast('Success', 'Sample Order created successfully', 'success');

                if (newId) {
                    this[NavigationMixin.Navigate]({
                        type: 'standard__recordPage',
                        attributes: {
                            recordId: newId,
                            objectApiName: 'Sample_Order__c',
                            actionName: 'view'
                        }
                    }, true);
                } else {
                    console.warn('createSampleOrder returned no Id:', newId);
                }
            })
            .catch((error) => {
                let msg = 'Unknown error';
                try {
                    if (error && error.body) {
                        if (error.body.message) msg = error.body.message;
                        else if (Array.isArray(error.body)) msg = error.body.map(e => e.message || JSON.stringify(e)).join('; ');
                        else msg = JSON.stringify(error.body);
                    } else if (error && error.message) {
                        msg = error.message;
                    } else {
                        msg = JSON.stringify(error);
                    }
                } catch (e) {
                    msg = 'Error parsing server response';
                }

                console.error('createSampleOrder error:', error);
                this.showToast('Error creating Sample Order', msg, 'error');
            });
    }
}