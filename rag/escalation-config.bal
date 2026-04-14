// Escalation configuration for AAA Concierge AI agent
// Defines escalation triggers, intents, confidence thresholds, and Genesys integration

// Confidence score threshold for escalation (0-100)
// If AI confidence is below this, escalate to live agent
public const int CONFIDENCE_THRESHOLD = 60;

// Escalation intent types that always trigger escalation
public const string[] ESCALATION_INTENTS = [
    "cancel_member",
    "request_road_side_assistance",
    "request_service",
    "create_membership",
    "payment_help"
];

// Genesys Digital API configuration
public const string GENESYS_OAUTH_PATH = "/oauth/authorize";
public const string GENESYS_SESSION_PATH = "/api/v2/conversations/chats";
public const string GENESYS_ROUTING_PATH = "/api/v2/routing/queues";

// Session timeout for escalation context (in seconds)
public const int SESSION_TIMEOUT = 3600;  // 1 hour

// Configurable Genesys API settings
configurable string genesysApiKey = ?;
configurable string genesysClientId = ?;
configurable string genesysClientSecret = ?;
configurable string genesysOrgId = ?;
configurable string genesysRegion = "us-east-1";
configurable string genesysBaseUrl = ?;
configurable string genesysQueueId = ?;

// Helper function to check if an intent requires escalation
public isolated function isEscalationIntent(string intent) returns boolean {
    foreach string escalationIntent in ESCALATION_INTENTS {
        if intent == escalationIntent {
            return true;
        }
    }
    return false;
}

// Type definitions for escalation context
public type EscalationContext record {|
    string aiSessionId;
    string userId;
    string? accessToken;
    string conversationHistory;
    string escalationReason;
    string detectedIntent;
    int confidenceScore;
    int timestamp;
    string? agentSessionId;
    string? agentQueueId;
    int? estimatedWaitTime;
|};

public type IntentAnalysisResult record {|
    string intent;
    int confidence;  // 0-100
    boolean shouldEscalate;
    string? reason;
|};

public type GenesysSessionResponse record {|
    string sessionHandle;
    string agentToken;
    string agentQueueId;
    int estimatedWaitTime;  // in seconds
    string? message;
|};

public type EscalationResponse record {|
    string message;
    boolean escalated;
    string? escalationReason;
    string? agentSessionToken;
    string? agentQueueId;
    int? estimatedWaitTime;
|};

public type EscalationLogEntry record {|
    int timestamp;
    string userId;
    string aiSessionId;
    string escalationReason;
    string detectedIntent;
    int confidenceScore;
    string? agentSessionId;
    string? outcome;  // "connected", "timeout", "error", etc.
|};
