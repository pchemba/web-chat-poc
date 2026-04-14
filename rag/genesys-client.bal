// Genesys Digital API client for live agent escalation
// Handles OAuth2 authentication and session creation for agent handoff

import ballerina/http;
import ballerina/io;
import ballerina/log;
import ballerina/encoding;
import ballerina/time;

# OAuth2 token for Genesys API
type GenesysOAuthToken record {|
    string access_token;
    string token_type;
    int expires_in;
|};

# Genesys client for managing agent sessions
public class GenesysClient {
    private http:Client httpClient;
    private string apiKey;
    private string clientId;
    private string clientSecret;
    private string baseUrl;
    private string queueId;
    private string? currentToken;
    private int tokenExpiry;

    # Initialize Genesys client with configuration
    # + apiKey - Genesys API key
    # + clientId - OAuth2 client ID
    # + clientSecret - OAuth2 client secret
    # + baseUrl - Genesys API base URL (e.g., https://api.mypurecloud.com)
    # + queueId - Default queue ID for agent routing
    # + return - Error if initialization fails
    public isolated function init(
        string apiKey,
        string clientId,
        string clientSecret,
        string baseUrl,
        string queueId
    ) returns error? {
        self.apiKey = apiKey;
        self.clientId = clientId;
        self.clientSecret = clientSecret;
        self.baseUrl = baseUrl;
        self.queueId = queueId;
        self.currentToken = ();
        self.tokenExpiry = 0;
        
        self.httpClient = check new (baseUrl);
        
        // Authenticate immediately
        _ = check self.getAccessToken();
    }

    # Get a valid access token, refreshing if necessary
    # + return - An access token or an error
    private isolated function getAccessToken() returns string|error {
        // If token exists and hasn't expired, return it
        if self.currentToken is string && time:utcNow().time < self.tokenExpiry {
            return self.currentToken;
        }
        
        // Request new token
        string credentials = self.clientId + ":" + self.clientSecret;
        byte[] credentialsBytes = credentials.toBytes();
        string encodedAuth = check encoding:encodeBase64Ascii(credentialsBytes);
        
        map<string|string[]> headers = {
            "Authorization": string `Basic ${encodedAuth}`,
            "Content-Type": "application/x-www-form-urlencoded"
        };
        
        string reqBody = "grant_type=client_credentials";
        
        http:Response tokenResponse = check self.httpClient->post("/oauth/token", reqBody, headers);
        
        if tokenResponse.getStatusCode() != 200 {
            return error("Failed to authenticate with Genesys API");
        }
        
        json payload = check tokenResponse.getJsonPayload();
        string token = check payload.access_token;
        int expiresIn = check payload.expires_in;
        
        self.currentToken = token;
        self.tokenExpiry = time:utcNow().time + expiresIn - 60;  // Refresh 60 seconds before expiry
        
        return token;
    }

    # Create a live agent session and transfer conversation
    # + userId - The customer user ID
    # + customerName - The customer's name
    # + conversationTranscript - The conversation history
    # + escalationReason - The reason for escalation
    # + return - Genesys session response with agent details
    public isolated function createLiveAgentSession(
        string userId,
        string customerName,
        string conversationTranscript,
        string escalationReason
    ) returns GenesysSessionResponse|error {
        
        string token = check self.getAccessToken();
        
        // Build session creation request
        map<json> sessionPayload = {
            "type": "customer",
            "customer": {
                "id": userId,
                "name": customerName
            },
            "attributes": {
                "transcript": conversationTranscript,
                "escalationReason": escalationReason,
                "initiatedBy": "aaaConciergeBot"
            },
            "routingTarget": {
                "targetType": "QUEUE",
                "queueId": self.queueId
            }
        };
        
        map<string|string[]> headers = {
            "Authorization": string `Bearer ${token}`,
            "Content-Type": "application/json"
        };
        
        http:Response response = check self.httpClient->post(
            "/api/v2/conversations/chats",
            sessionPayload,
            headers
        );
        
        if response.getStatusCode() !is 200|201 {
            string errorMsg = string `Genesys API error: HTTP ${response.getStatusCode()}`;
            log:printError(errorMsg);
            return error(errorMsg);
        }
        
        json respPayload = check response.getJsonPayload();
        
        // Extract response details
        string sessionHandle = check respPayload.id;
        string agentToken = check respPayload.connectUri;
        string? qId = respPayload.queueId;
        
        return {
            sessionHandle: sessionHandle,
            agentToken: agentToken,
            agentQueueId: qId ?: self.queueId,
            estimatedWaitTime: 300,  // Placeholder: 5 minutes
            message: "Agent session created successfully"
        };
    }

    # Retrieve agent queue information
    # + queueId - The queue ID to query
    # + return - Queue information or error
    public isolated function getQueueInfo(string queueId) returns record {id: string; name: string; estimatedWaitTime: int}|error {
        string token = check self.getAccessToken();
        
        map<string|string[]> headers = {
            "Authorization": string `Bearer ${token}`,
            "Content-Type": "application/json"
        };
        
        http:Response response = check self.httpClient->get(
            string `/api/v2/routing/queues/${queueId}`,
            headers
        );
        
        if response.getStatusCode() != 200 {
            return error(string `Failed to retrieve queue info: HTTP ${response.getStatusCode()}`);
        }
        
        json payload = check response.getJsonPayload();
        
        return {
            id: check payload.id,
            name: check payload.name,
            estimatedWaitTime: (check payload.estimatedMemberWaitTime) ?: 300
        };
    }

    # Send a message to an active agent session
    # + sessionId - The Genesys session ID
    # + message - The message content
    # + return - Error if message send fails
    public isolated function sendMessageToAgent(string sessionId, string message) returns error? {
        string token = check self.getAccessToken();
        
        map<json> payload = {
            "body": message,
            "contentType": "text/plain"
        };
        
        map<string|string[]> headers = {
            "Authorization": string `Bearer ${token}`,
            "Content-Type": "application/json"
        };
        
        http:Response response = check self.httpClient->post(
            string `/api/v2/conversations/chats/${sessionId}/communications/messages`,
            payload,
            headers
        );
        
        if response.getStatusCode() !is 200|201 {
            return error(string `Failed to send message: HTTP ${response.getStatusCode()}`);
        }
    }

    # Terminate an agent session
    # + sessionId - The Genesys session ID to terminate
    # + reason - Reason for termination
    # + return - Error if termination fails
    public isolated function terminateSession(string sessionId, string? reason = ()) returns error? {
        string token = check self.getAccessToken();
        
        map<json> payload = {
            "state": "disconnected",
            "reason": reason ?: "Customer ended conversation"
        };
        
        map<string|string[]> headers = {
            "Authorization": string `Bearer ${token}`,
            "Content-Type": "application/json"
        };
        
        http:Response response = check self.httpClient->patch(
            string `/api/v2/conversations/chats/${sessionId}`,
            payload,
            headers
        );
        
        if response.getStatusCode() !is 200|204 {
            return error(string `Failed to terminate session: HTTP ${response.getStatusCode()}`);
        }
    }
}

# Global Genesys client instance
var genesysClient = ();

# Initialize the global Genesys client
# + return - Error if initialization fails
public isolated function initializeGenesysClient() returns error? {
    if genesysClient is GenesysClient {
        return;  // Already initialized
    }
    
    GenesysClient client = new ();
    check client.init(
        genesysApiKey,
        genesysClientId,
        genesysClientSecret,
        genesysBaseUrl,
        genesysQueueId
    );
    
    genesysClient = client;
}

# Get the global Genesys client instance
# + return - The Genesys client or an error if not initialized
public isolated function getGenesysClient() returns GenesysClient|error {
    if genesysClient is GenesysClient {
        return genesysClient;
    }
    
    return error("Genesys client not initialized. Call initializeGenesysClient() first.");
}
