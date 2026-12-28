/**
 * Queueable callout worker. Uses the Integration_API Named Credential.
 * Retry policy is bounded and applies only to transient failures.
 */
public with sharing class OutboundIntegrationJob implements Queueable, Database.AllowsCallouts {
    private static final Integer MAX_ATTEMPTS = 3;
    private static final Set<Integer> RETRYABLE_STATUS = new Set<Integer>{408, 429, 500, 502, 503, 504};
    private IntegrationRequest request;
    private String correlationId;

    public OutboundIntegrationJob(IntegrationRequest request, String correlationId) {
        this.request = request;
        this.correlationId = correlationId;
    }

    @TestVisible
    private static Boolean shouldQueueRetry(Integer currentAttemptNumber, Boolean retryableFailure) {
        return retryableFailure == true
            && currentAttemptNumber != null
            && currentAttemptNumber + 1 < MAX_ATTEMPTS;
    }

    public void execute(QueueableContext context) {
        HttpRequest httpRequest = new HttpRequest();
        httpRequest.setEndpoint('callout:Integration_API' + request.endpointPath);
        httpRequest.setMethod(request.httpMethod);
        httpRequest.setHeader('Content-Type', 'application/json');
        httpRequest.setHeader('Accept', 'application/json');
        httpRequest.setHeader('X-Correlation-Id', correlationId);
        httpRequest.setTimeout(20000);
        if (request.httpMethod != 'GET' && request.httpMethod != 'DELETE') {
            httpRequest.setBody(JSON.serialize(request.payload));
        }

        Integer statusCode;
        String outcome;
        String safeMessage;
        Boolean shouldRetry = false;
        try {
            HttpResponse response = new Http().send(httpRequest);
            statusCode = response.getStatusCode();
            if (statusCode >= 200 && statusCode < 300) {
                outcome = 'Success';
                safeMessage = 'Remote system accepted the request.';
            } else {
                outcome = 'Failed';
                safeMessage = 'Remote system returned HTTP ' + statusCode + '.';
                shouldRetry = RETRYABLE_STATUS.contains(statusCode);
            }
        } catch (CalloutException ex) {
            // Avoid persisting raw exception text, which can contain endpoint or configuration details.
            outcome = 'Failed';
            safeMessage = 'Callout failed. Review the platform event/debug diagnostics using the correlation ID.';
            shouldRetry = true;
        }

        if (shouldQueueRetry(request.attemptNumber, shouldRetry)) {
            IntegrationRequest retryRequest = new IntegrationRequest(
                request.endpointPath, request.httpMethod, request.payload
            );
            retryRequest.attemptNumber = request.attemptNumber + 1;
            System.enqueueJob(new OutboundIntegrationJob(retryRequest, correlationId));
            IntegrationLogService.record(request.endpointPath, request.httpMethod,
                statusCode, 'Retrying', correlationId,
                'Transient failure; queued retry ' + (retryRequest.attemptNumber + 1) + '.', request.attemptNumber + 1);
        } else {
            IntegrationLogService.record(request.endpointPath, request.httpMethod,
                statusCode, outcome, correlationId, safeMessage, request.attemptNumber + 1);
        }
    }
}