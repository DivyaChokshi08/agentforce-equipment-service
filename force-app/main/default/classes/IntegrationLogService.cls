/**
 * Centralized, sanitized integration logging.
 * Never persist authorization headers, access tokens or full sensitive payloads.
 */
public with sharing class IntegrationLogService {
    public static void record(String endpoint, String method, Integer statusCode,
                              String outcome, String requestId, String safeMessage,
                              Integer attemptNumber) {
        Integration_Log__c entry = new Integration_Log__c(
            Endpoint__c = truncate(endpoint, 255),
            Http_Method__c = truncate(method, 10),
            Status_Code__c = statusCode,
            Outcome__c = outcome,
            Correlation_Id__c = truncate(requestId, 80),
            Message__c = truncate(safeMessage, 255),
            Attempt__c = attemptNumber
        );
        insert as system entry;
    }

    private static String truncate(String value, Integer maxLength) {
        if (value == null) return null;
        return value.length() > maxLength ? value.substring(0, maxLength) : value;
    }
}