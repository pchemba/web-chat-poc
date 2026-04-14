// Escalation handler for orchestrating the AI-to-Agent transfer flow
// Manages intent detection, escalation logic, and Genesys integration

import ballerina/ai;
import ballerina/log;
import ballerina/time;

# Analyze user intent and confidence from the conversation
# + ctx - The AI context with conversation history
# + userMessage - The user's latest message
# + agentResponse - The AI agent's response
# + return - Intent analysis result with confidence score
@ai:AgentTool
public isolated function analyzeEscalationIntent(ai:Context ctx, string userMessage, string agentResponse) returns IntentAnalysisResult|error {
    // Extract intent from the conversation
    // This uses the AI model's own analysis capabilities
    
    // Check for explicit user request to talk to a live agent
    string lowerMessage = userMessage.toLower();
    if lowerMessage.includes("live agent") || lowerMessage.includes("talk to agent") || 
       lowerMessage.includes("talk to human") || lowerMessage.includes("speak to human") ||
       lowerMessage.includes("connect me to") || lowerMessage.includes("transfer me") {
        return {
            intent: "explicit_agent_request",
            confidence: 100,
            shouldEscalate: true,
            reason: "User explicitly requested to speak with a live agent"
        };
    }
    
    // Analyze keywords for escalation intents
    string analysis = string `User message: "${userMessage}"`;
    
    // Check for cancellation intent
    if lowerMessage.includes("cancel") && (lowerMessage.includes("membership") || lowerMessage.includes("account")) {
        return {
            intent: "cancel_member",
            confidence: 85,
            shouldEscalate: true,
            reason: "User intent to cancel membership detected"
        };
    }
    
    // Check for roadside assistance escalation
    if lowerMessage.includes("roadside") || lowerMessage.includes("tow") || lowerMessage.includes("breakdown") {
        return {
            intent: "request_road_side_assistance",
            confidence: 80,
            shouldEscalate: true,
            reason: "User requesting roadside assistance"
        };
    }
    
    // Check for service request
    if lowerMessage.includes("claim") || lowerMessage.includes("accident") || lowerMessage.includes("file a") {
        return {
            intent: "request_service",
            confidence: 75,
            shouldEscalate: true,
            reason: "User filing a claim or service request"
        };
    }
    
    // Check for membership creation
    if lowerMessage.includes("new member") || lowerMessage.includes("join") || lowerMessage.includes("sign up") {
        return {
            intent: "create_membership",
            confidence: 70,
            shouldEscalate: true,
            reason: "User wants to create a new membership"
        };
    }
    
    // Check for payment help
    if lowerMessage.includes("payment") || lowerMessage.includes("billing") || lowerMessage.includes("renew") {
        return {
            intent: "payment_help",
            confidence: 60,
            shouldEscalate: true,
            reason: "User needs payment or billing assistance"
        };
    }
    
    // Check if AI response indicates low confidence or inability to help
    string lowerResponse = agentResponse.toLower();
    if lowerResponse.includes("i don't know") || lowerResponse.includes("i cannot") || 
       lowerResponse.includes("i'm unable") || lowerResponse.includes("not found") ||
       lowerResponse.includes("please contact") {
        return {
            intent: "ai_low_confidence",
            confidence: 45,
            shouldEscalate: true,
            reason: "AI agent unable to provide adequate response"
        };
    }
    
    // Default: no escalation needed
    return {
        intent: "general_inquiry",
        confidence: 85,
        shouldEscalate: false,
        reason: ()
    };
}

# Determine if escalation should occur based on intent and confidence
# + intentAnalysis - The intent analysis result
# + return - True if escalation is needed
public isolated function shouldEscalate(IntentAnalysisResult intentAnalysis) returns boolean {
    // Escalate if:
    // 1. Intent analysis explicitly says so
    // 2. Confidence is below threshold
    // 3. Intent is in escalation list
    
    if intentAnalysis.shouldEscalate {
        return true;
    }
    
    if intentAnalysis.confidence < CONFIDENCE_THRESHOLD {
        return true;
    }
    
    if isEscalationIntent(intentAnalysis.intent) {
        return true;
    }
    
    return false;
}

# Build escalation context from conversation and analysis
# + aiSessionId - The AI session ID
# + userId - The user ID
# + accessToken - The user's access token if logged in
# + conversationHistory - The conversation messages
# + intentAnalysis - The intent analysis result
# + return - Complete escalation context
public isolated function buildEscalationContext(
    string aiSessionId,
    string userId,
    string? accessToken,
    ai:Message[] conversationHistory,
    IntentAnalysisResult intentAnalysis
) returns EscalationContext {
    
    string conversationText = "";
    foreach var msg in conversationHistory {
        conversationText += string `[${msg.role}]:${msg.content}\n`;
    }
    
    string escalationReason = intentAnalysis.reason ?: string `Confidence score ${intentAnalysis.confidence}% is below threshold`;
    
    return {
        aiSessionId: aiSessionId,
        userId: userId,
        accessToken: accessToken,
        conversationHistory: conversationText,
        escalationReason: escalationReason,
        detectedIntent: intentAnalysis.intent,
        confidenceScore: intentAnalysis.confidence,
        timestamp: time:utcNow().time,
        agentSessionId: (),
        agentQueueId: (),
        estimatedWaitTime: ()
    };
}

# Handle the complete escalation flow
# + aiSessionId - The AI session ID
# + escalationContext - The escalation context
# + customerName - The customer's name for the agent
# + return - Escalation response with agent session details
public isolated function handleEscalation(
    string aiSessionId,
    EscalationContext escalationContext,
    string customerName
) returns EscalationResponse|error {
    
    // Log this escalation event
    check logEscalationEvent(escalationContext);
    
    // Build the conversation transcript
    string transcript = check buildEscalationPackage([], escalationContext);
    
    // Initialize Genesys client if not already done
    check initializeGenesysClient();
    
    // Get the Genesys client
    GenesysClient client = check getGenesysClient();
    
    // Create a live agent session in Genesys
    GenesysSessionResponse genesysResponse = check client.createLiveAgentSession(
        escalationContext.userId,
        customerName,
        transcript,
        escalationContext.escalationReason
    );
    
    // Update the session tracker with agent details
    check updateSessionWithAgentDetails(
        aiSessionId,
        genesysResponse.sessionHandle,
        genesysResponse.agentQueueId,
        genesysResponse.estimatedWaitTime
    );
    
    // Update the escalation context in the session
    check createLinkedSession(aiSessionId, {
        aiSessionId: escalationContext.aiSessionId,
        userId: escalationContext.userId,
        accessToken: escalationContext.accessToken,
        conversationHistory: escalationContext.conversationHistory,
        escalationReason: escalationContext.escalationReason,
        detectedIntent: escalationContext.detectedIntent,
        confidenceScore: escalationContext.confidenceScore,
        timestamp: escalationContext.timestamp,
        agentSessionId: genesysResponse.sessionHandle,
        agentQueueId: genesysResponse.agentQueueId,
        estimatedWaitTime: genesysResponse.estimatedWaitTime
    });
    
    // Update outcome
    check updateEscalationOutcome(aiSessionId, "connected");
    
    // Log the successful escalation
    log:printInfo(string `Escalation successful for session ${aiSessionId} to agent session ${genesysResponse.sessionHandle}`);
    
    // Build the handoff message
    string handoffMessage = string `I'm connecting you with a live AAA agent who can better assist you with your ${escalationContext.detectedIntent} request. ` +
        string `An agent will be with you shortly. Estimated wait time: ${genesysResponse.estimatedWaitTime} seconds.`;
    
    return {
        message: handoffMessage,
        escalated: true,
        escalationReason: escalationContext.escalationReason,
        agentSessionToken: genesysResponse.agentToken,
        agentQueueId: genesysResponse.agentQueueId,
        estimatedWaitTime: genesysResponse.estimatedWaitTime
    };
}

# Check if a message contains explicit request to escalate
# + message - The user message to check
# + return - True if message contains escalation request
public isolated function containsEscalationRequest(string message) returns boolean {
    string lower = message.toLower();
    
    string[] escalationPhrases = [
        "talk to agent",
        "live agent",
        "speak to human",
        "talk to human",
        "connect to agent",
        "transfer to agent",
        "agent please",
        "help from human",
        "real person",
        "speak with someone"
    ];
    
    foreach var phrase in escalationPhrases {
        if lower.includes(phrase) {
            return true;
        }
    }
    
    return false;
}
