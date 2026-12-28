@IsTest
private class OutboundIntegrationJobTest {
    private class SuccessMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            System.assertEquals('callout:Integration_API/services/test', request.getEndpoint());
            System.assertEquals('POST', request.getMethod());
            System.assertNotEquals(null, request.getHeader('X-Correlation-Id'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(201);
            response.setBody('{"accepted":true}');
            return response;
        }
    }

    private class RetryMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(503);
            response.setBody('Service unavailable');
            return response;
        }
    }

    private class SensitiveExceptionMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest request) {
            throw new CalloutException('SENSITIVE_ENDPOINT_AND_CONFIGURATION_DETAILS');
        }
    }

    @IsTest
    static void gatewayRejectsUnsafeEndpointPaths() {
        List<String> unsafePaths = new List<String>{
            'https://example.com/api', '//example.com/api', '/api/../admin',
            '/api?token=value', '/api#fragment', '/api\\admin',
            '/api/%2e%2e/admin', '/api/%2E%2E/admin',
            '/api/%2fadmin', '/api/%2Fadmin',
            '/api/%5cadmin', '/api/%5Cadmin',
            '/api/%252e%252e/admin'
        };
        for (String path : unsafePaths) {
            Boolean rejected = false;
            try {
                IntegrationGateway.submit(path, 'POST', new Map<String, Object>());
            } catch (IntegrationGateway.IntegrationException ex) {
                rejected = true;
            }
            System.assertEquals(true, rejected, 'Unsafe path should be rejected: ' + path);
        }
    }

    @IsTest
    static void retryPolicyAllowsOnlyTheConfiguredAttempts() {
        System.assertEquals(true, OutboundIntegrationJob.shouldQueueRetry(0, true),
            'The initial attempt may queue a retry.');
        System.assertEquals(true, OutboundIntegrationJob.shouldQueueRetry(1, true),
            'The second attempt may queue the final retry.');
        System.assertEquals(false, OutboundIntegrationJob.shouldQueueRetry(2, true),
            'The maximum attempt must not queue another retry.');
        System.assertEquals(false, OutboundIntegrationJob.shouldQueueRetry(0, false),
            'Non-retryable failures must not be retried.');
        System.assertEquals(false, OutboundIntegrationJob.shouldQueueRetry(null, true),
            'A missing attempt number must fail closed.');
    }

    @IsTest
    static void successfulCalloutCreatesSuccessLog() {
        Test.setMock(HttpCalloutMock.class, new SuccessMock());
        IntegrationRequest request = new IntegrationRequest('/services/test', 'POST',
            new Map<String, Object>{'externalKey' => 'TEST-001'});
        Test.startTest();
        System.enqueueJob(new OutboundIntegrationJob(request, 'corr-success'));
        Test.stopTest();
        Integration_Log__c logEntry = [
            SELECT Outcome__c, Status_Code__c FROM Integration_Log__c
            WHERE Correlation_Id__c = 'corr-success' LIMIT 1
        ];
        System.assertEquals('Success', logEntry.Outcome__c);
        System.assertEquals(201, logEntry.Status_Code__c);
    }

    @IsTest
    static void transientFailureIsRecordedAsRetrying() {
        Test.setMock(HttpCalloutMock.class, new RetryMock());
        IntegrationRequest request = new IntegrationRequest('/services/test', 'POST',
            new Map<String, Object>{'externalKey' => 'TEST-002'});
        Test.startTest();
        System.enqueueJob(new OutboundIntegrationJob(request, 'corr-retry'));
        Test.stopTest();
        Integration_Log__c logEntry = [
            SELECT Outcome__c, Attempt__c FROM Integration_Log__c
            WHERE Correlation_Id__c = 'corr-retry' LIMIT 1
        ];
        System.assertEquals('Retrying', logEntry.Outcome__c);
        System.assertEquals(1, logEntry.Attempt__c);
    }

    @IsTest
    static void finalTransientFailureIsMarkedFailedWithoutAnotherRetry() {
        Test.setMock(HttpCalloutMock.class, new RetryMock());
        IntegrationRequest request = new IntegrationRequest('/services/test', 'POST',
            new Map<String, Object>{'externalKey' => 'TEST-003'});
        request.attemptNumber = 2;
        Test.startTest();
        System.enqueueJob(new OutboundIntegrationJob(request, 'corr-final'));
        Test.stopTest();
        Integration_Log__c logEntry = [
            SELECT Outcome__c, Attempt__c FROM Integration_Log__c
            WHERE Correlation_Id__c = 'corr-final' LIMIT 1
        ];
        System.assertEquals('Failed', logEntry.Outcome__c);
        System.assertEquals(3, logEntry.Attempt__c);
    }

    @IsTest
    static void calloutExceptionDoesNotPersistRawExceptionDetails() {
        Test.setMock(HttpCalloutMock.class, new SensitiveExceptionMock());
        IntegrationRequest request = new IntegrationRequest('/services/test', 'POST',
            new Map<String, Object>{'externalKey' => 'TEST-004'});
        request.attemptNumber = 2;
        Test.startTest();
        System.enqueueJob(new OutboundIntegrationJob(request, 'corr-safe-exception'));
        Test.stopTest();

        Integration_Log__c logEntry = [
            SELECT Outcome__c, Message__c, Attempt__c FROM Integration_Log__c
            WHERE Correlation_Id__c = 'corr-safe-exception' LIMIT 1
        ];
        System.assertEquals('Failed', logEntry.Outcome__c);
        System.assertEquals(3, logEntry.Attempt__c);
        System.assertEquals(
            'Callout failed. Review the platform event/debug diagnostics using the correlation ID.',
            logEntry.Message__c
        );
        System.assertEquals(false,
            logEntry.Message__c.contains('SENSITIVE_ENDPOINT_AND_CONFIGURATION_DETAILS'),
            'Raw exception details must not be persisted.'
        );
    }
}