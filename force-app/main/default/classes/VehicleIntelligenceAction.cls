/**
 * Agentforce-facing vehicle insight action.
 *
 * The action evaluates trusted, pre-fetched vehicle facts against Custom
 * Metadata rules. CRM/Data Cloud retrieval is intentionally kept outside this
 * class so the action never invents or silently substitutes missing values.
 */
public with sharing class VehicleIntelligenceAction {
    public class Request {
        @InvocableVariable(required=true label='Vehicle Reference')
        public String vehicleReference;

        @InvocableVariable(label='Service Hours Remaining')
        public Decimal serviceHoursRemaining;

        @InvocableVariable(label='Warranty Days Remaining')
        public Decimal warrantyDaysRemaining;
    }

    public class Response {
        @InvocableVariable public String vehicleReference;
        @InvocableVariable public String summary;
        @InvocableVariable public Integer alertCount;
        @InvocableVariable public Boolean hasCriticalAlert;
    }

    @InvocableMethod(
        label='Evaluate Vehicle Insights'
        description='Evaluates supplied vehicle service and warranty facts using active Vehicle Insight Rule metadata. Does not retrieve or infer missing vehicle data.'
    )
    public static List<Response> evaluate(List<Request> requests) {
        List<Response> responses = new List<Response>();
        if (requests == null || requests.isEmpty()) {
            return responses;
        }

        List<Vehicle_Insight_Rule__mdt> rules = new List<Vehicle_Insight_Rule__mdt>();
        for (Vehicle_Insight_Rule__mdt rule : Vehicle_Insight_Rule__mdt.getAll().values()) {
            if (rule.Active__c == true) {
                rules.add(rule);
            }
        }

        for (Request request : requests) {
            Response response = new Response();
            response.vehicleReference = request == null ? null : request.vehicleReference;
            response.alertCount = 0;
            response.hasCriticalAlert = false;
            List<String> messages = new List<String>();

            if (request == null || String.isBlank(request.vehicleReference)) {
                response.summary = 'Vehicle reference is required. No vehicle insight was evaluated.';
                responses.add(response);
                continue;
            }

            for (Vehicle_Insight_Rule__mdt rule : rules) {
                Decimal metricValue = metricFor(rule.Metric__c, request);
                if (metricValue == null) {
                    continue;
                }
                if (matches(rule.Operator__c, metricValue, rule.Threshold__c)) {
                    response.alertCount++;
                    if (rule.Severity__c == 'Critical') {
                        response.hasCriticalAlert = true;
                    }
                    messages.add(renderMessage(rule.Message_Template__c, rule.Metric__c, metricValue, rule.Threshold__c));
                }
            }

            response.summary = messages.isEmpty()
                ? 'No configured service or warranty alerts were triggered for vehicle ' + request.vehicleReference + '.'
                : 'Vehicle ' + request.vehicleReference + ': ' + String.join(messages, ' ');
            responses.add(response);
        }
        return responses;
    }

    private static Decimal metricFor(String metricName, Request request) {
        if (metricName == 'ServiceHoursRemaining') return request.serviceHoursRemaining;
        if (metricName == 'WarrantyDaysRemaining') return request.warrantyDaysRemaining;
        return null;
    }

    private static Boolean matches(String operatorName, Decimal value, Decimal threshold) {
        if (value == null || threshold == null) return false;
        if (operatorName == 'LessThanOrEqual') return value <= threshold;
        if (operatorName == 'LessThan') return value < threshold;
        if (operatorName == 'Equal') return value == threshold;
        if (operatorName == 'GreaterThanOrEqual') return value >= threshold;
        if (operatorName == 'GreaterThan') return value > threshold;
        return false;
    }

    private static String renderMessage(
        String templateText,
        String metricName,
        Decimal value,
        Decimal threshold
    ) {
        if (String.isBlank(templateText)) return 'A configured vehicle alert was triggered.';

        String statusText;
        if (metricName == 'ServiceHoursRemaining') {
            if (value < 0) {
                statusText = 'overdue by ' + String.valueOf(value.abs()) + ' engine hours';
            } else if (value == 0) {
                statusText = 'due now';
            } else {
                statusText = 'due in ' + String.valueOf(value) + ' engine hours';
            }
        } else if (metricName == 'WarrantyDaysRemaining') {
            if (value < 0) {
                statusText = 'expired ' + String.valueOf(value.abs()) + ' days ago';
            } else if (value == 0) {
                statusText = 'expires today';
            } else {
                statusText = 'expires in ' + String.valueOf(value) + ' days';
            }
        } else {
            statusText = 'within the configured alert threshold';
        }

        return templateText
            .replace('{value}', String.valueOf(value))
            .replace('{threshold}', String.valueOf(threshold))
            .replace('{status}', statusText);
    }
}
