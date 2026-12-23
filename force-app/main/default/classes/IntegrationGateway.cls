/**
 * Entry point for application services and triggers.
 * Validate endpoint paths and allow only explicitly supported HTTP methods.
 */
public with sharing class IntegrationGateway {
    private static final Set<String> ALLOWED_METHODS = new Set<String>{'GET','POST','PUT','PATCH','DELETE'};

    public static Id submit(String endpointPath, String httpMethod, Map<String, Object> payload) {
        if (String.isBlank(endpointPath) || !endpointPath.startsWith('/')) {
            throw new IntegrationException('Endpoint path must be a relative path beginning with /.');
        }
        if (endpointPath.contains('..') || endpointPath.contains('://')) {
            throw new IntegrationException('Absolute URLs and path traversal are not permitted.');
        }
        String method = String.isBlank(httpMethod) ? 'POST' : httpMethod.toUpperCase();
        if (!ALLOWED_METHODS.contains(method)) {
            throw new IntegrationException('HTTP method is not supported.');
        }
        String correlationId = EncodingUtil.convertToHex(Crypto.generateAesKey(128));
        IntegrationRequest request = new IntegrationRequest(endpointPath, method, payload);
        return System.enqueueJob(new OutboundIntegrationJob(request, correlationId));
    }

    public class IntegrationException extends Exception {}
}