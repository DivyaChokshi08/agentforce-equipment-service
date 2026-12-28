/**
 * Entry point for application services and triggers.
 * Validate endpoint paths and allow only explicitly supported HTTP methods.
 */
public with sharing class IntegrationGateway {
    private static final Set<String> ALLOWED_METHODS = new Set<String>{'GET','POST','PUT','PATCH','DELETE'};

    public static Id submit(String endpointPath, String httpMethod, Map<String, Object> payload) {
        if (String.isBlank(endpointPath) || !endpointPath.startsWith('/')
            || endpointPath.startsWith('//') || endpointPath.contains('..')
            || endpointPath.contains('://') || endpointPath.contains('?')
            || endpointPath.contains('#') || endpointPath.contains('%')
            || endpointPath.contains(' ') || endpointPath.contains('\\')
            || endpointPath.contains(String.fromCharArray(new List<Integer>{10}))
            || endpointPath.contains(String.fromCharArray(new List<Integer>{13}))
            || endpointPath.contains(String.fromCharArray(new List<Integer>{9}))) {
            throw new IntegrationException(
                'Provide a safe relative endpoint path beginning with one /. Encoded paths, query strings and fragments are not supported.'
            );
        }

        String method = String.isBlank(httpMethod) ? 'POST' : httpMethod.trim().toUpperCase();
        if (!ALLOWED_METHODS.contains(method)) {
            throw new IntegrationException('HTTP method is not supported.');
        }

        String correlationId = EncodingUtil.convertToHex(Crypto.generateAesKey(128));
        IntegrationRequest request = new IntegrationRequest(endpointPath, method, payload);
        return System.enqueueJob(new OutboundIntegrationJob(request, correlationId));
    }

    public class IntegrationException extends Exception {}
}