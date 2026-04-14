// Transcript builder for formatting conversation history
// Converts conversation data into readable plain-text format for live agents

import ballerina/time;
import ballerina/ai;

# Format conversation history into a plain-text transcript with timestamps
# + conversationHistory - The conversation messages from the AI agent's memory
# + userId - The ID of the user
# + sessionId - The AI session ID
# + escalationReason - The reason for escalation
# + return - Formatted transcript string
public isolated function formatConversationTranscript(
    ai:Message[] conversationHistory,
    string userId,
    string sessionId,
    string escalationReason
) returns string|error {
    
    var timestamp = time:utcNow();
    string transcriptHeader = string `=== AAA Concierge Chat Transcript ===
Session ID: ${sessionId}
User ID: ${userId}
Timestamp: ${timestamp.toString()}
Escalation Reason: ${escalationReason}

------- Conversation History -------

`;
    
    string conversationBody = "";
    
    foreach ai:Message msg in conversationHistory {
        string role = msg.role == "user" ? "Customer" : "AI Agent";
        string messageTime = time:utcNow().toString();
        conversationBody += string `[${messageTime}] ${role}: ${msg.content}
`;
    }
    
    string transcriptFooter = string `

------- End of Transcript -------
`;
    
    return transcriptHeader + conversationBody + transcriptFooter;
}

# Format escalation metadata as part of transcript
# + escalationContext - The escalation context with intent and confidence
# + return - Formatted metadata block as string
public isolated function formatEscalationMetadata(EscalationContext escalationContext) returns string {
    return string `
=== Escalation Details ===
Intent Detected: ${escalationContext.detectedIntent}
Confidence Score: ${escalationContext.confidenceScore}%
Escalation Reason: ${escalationContext.escalationReason}
User: ${escalationContext.userId}
AI Session: ${escalationContext.aiSessionId}
`;
}

# Create a complete escalation package with transcript and metadata
# + conversationHistory - The conversation messages
# + escalationContext - Complete escalation context
# + return - Combined transcript package as string
public isolated function buildEscalationPackage(
    ai:Message[] conversationHistory,
    EscalationContext escalationContext
) returns string|error {
    
    string mainTranscript = check formatConversationTranscript(
        conversationHistory,
        escalationContext.userId,
        escalationContext.aiSessionId,
        escalationContext.escalationReason
    );
    
    string metadata = formatEscalationMetadata(escalationContext);
    
    return mainTranscript + metadata;
}

# Extract plain text from structured message format
# + message - The message object to extract text from
# + return - Plain text content
public isolated function extractMessageText(json message) returns string|error {
    if message is string {
        return message;
    }
    
    if message is map<json> {
        if message.hasKey("content") {
            var content = message["content"];
            if content is string {
                return content;
            }
        }
        if message.hasKey("text") {
            var text = message["text"];
            if text is string {
                return text;
            }
        }
    }
    
    return message.toString();
}

# Format a conversation message for the transcript
# + role - The role of the message sender (user/assistant)
# + content - The message content
# + timestamp - Optional timestamp
# + return - Formatted message line
public isolated function formatMessage(string role, string content, string? timestamp = ()) returns string {
    string time = timestamp is () ? time:utcNow().toString() : timestamp;
    return string `[${time}] ${role}: ${content}`;
}
