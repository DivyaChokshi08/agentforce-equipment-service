/**
 * Immutable-style request envelope for outbound integrations.
 * Endpoint paths are relative to the configured Named Credential.
 */
public class IntegrationRequest {
    public String endpointPath;
    public String httpMethod;
    public Map<String, Object> payload;
    public Integer attemptNumber;

    public IntegrationRequest(String endpointPath, String httpMethod, Map<String, Object> payload) {
        this.endpointPath = endpointPath;
        this.httpMethod = httpMethod;
        this.payload = payload == null ? new Map<String, Object>() : payload;
        this.attemptNumber = 0;
    }
}