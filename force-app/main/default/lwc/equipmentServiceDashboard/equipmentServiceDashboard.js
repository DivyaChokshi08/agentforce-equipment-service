import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getMachines from '@salesforce/apex/EquipmentDashboardController.getMachines';

const STATUS_OPTIONS = [
    { label: 'All statuses', value: 'ALL' },
    { label: 'Overdue', value: 'OVERDUE' },
    { label: 'Due soon', value: 'SOON' },
    { label: 'On track', value: 'OK' },
    { label: 'Unknown', value: 'UNKNOWN' }
];

export default class EquipmentServiceDashboard extends LightningElement {
    machines = [];
    searchTerm = '';
    statusFilter = 'ALL';
    errorMessage;
    isLoading = true;
    wiredMachinesResult;

    @wire(getMachines)
    wiredMachines(result) {
        this.wiredMachinesResult = result;
        const { data, error } = result;
        if (data) {
            this.machines = data.map((machine) => this.decorateMachine(machine));
            this.errorMessage = undefined;
            this.isLoading = false;
        } else if (error) {
            this.machines = [];
            this.errorMessage = this.reduceError(error);
            this.isLoading = false;
        }
    }

    decorateMachine(machine) {
        const serviceState = machine.serviceOverdue ? 'OVERDUE'
            : machine.serviceDueSoon ? 'SOON'
            : machine.hoursUntilNextService === null || machine.hoursUntilNextService === undefined ? 'UNKNOWN'
            : 'OK';
        const serviceLabel = serviceState === 'OVERDUE'
            ? `Overdue by ${Math.abs(machine.hoursUntilNextService)} hrs`
            : serviceState === 'SOON'
                ? `Due in ${machine.hoursUntilNextService} hrs`
                : serviceState === 'UNKNOWN' ? 'Not available'
                : `Due in ${machine.hoursUntilNextService} hrs`;
        return {
            ...machine,
            serviceState,
            serviceLabel,
            statusClass: `status-pill status-${serviceState.toLowerCase()}`,
            hoursRunLabel: machine.hoursRun === null || machine.hoursRun === undefined
                ? 'Not recorded' : `${machine.hoursRun} hrs`,
            warrantyLabel: machine.warrantyEndDate
                ? (machine.underWarranty ? `Until ${machine.warrantyEndDate}` : `Expired ${machine.warrantyEndDate}`)
                : 'Not recorded'
        };
    }

    get statusOptions() {
        return STATUS_OPTIONS;
    }

    get totalCount() { return this.machines.length; }
    get overdueCount() { return this.machines.filter((m) => m.serviceState === 'OVERDUE').length; }
    get dueSoonCount() { return this.machines.filter((m) => m.serviceState === 'SOON').length; }
    get warrantyCount() { return this.machines.filter((m) => m.underWarranty).length; }
    get hasMachines() { return this.machines.length > 0; }

    get filteredMachines() {
        const term = this.searchTerm.trim().toLowerCase();
        return this.machines.filter((machine) => {
            const matchesSearch = !term || [
                machine.serialNumber, machine.model, machine.customerName
            ].some((value) => value && value.toLowerCase().includes(term));
            const matchesStatus = this.statusFilter === 'ALL' || machine.serviceState === this.statusFilter;
            return matchesSearch && matchesStatus;
        });
    }

    get hasFilteredMachines() { return this.filteredMachines.length > 0; }

    handleSearch(event) {
        this.searchTerm = event.target.value || '';
    }

    handleStatusFilter(event) {
        this.statusFilter = event.detail.value;
    }

    async handleRefresh() {
        if (!this.wiredMachinesResult) return;
        this.isLoading = true;
        try {
            await refreshApex(this.wiredMachinesResult);
            this.errorMessage = undefined;
        } catch (error) {
            this.errorMessage = this.reduceError(error);
        } finally {
            this.isLoading = false;
        }
    }

    reduceError(error) {
        const body = error?.body;
        if (Array.isArray(body)) return body.map((item) => item.message).join(', ');
        return body?.message || error?.message || 'Unable to load machines. Check your access and try again.';
    }
}
