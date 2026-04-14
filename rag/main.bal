import ballerina/ai;
import ballerina/http;
import ballerina/log;

listener http:Listener chatAgentListener = check http:getDefaultListener();

@http:ServiceConfig {
    cors: {
        allowOrigins: ["*"]
    }
}
service /aaaConcierge on chatAgentListener {
    resource function post chat(@http:Payload ChatReqMessage request) returns ChatRespMessage|error {
        ai:Context ctx = new;
        setAccessToken(ctx, request.userId);
        
        // Run the AI agent
        string result = check aaaConciergeAgent.run(request.message, request.sessionId, ctx);
        
        // Check if escalation is needed
        boolean needsEscalation = false;
        string? escalationReason = ();
        IntentAnalysisResult? intentAnalysis = ();
        
        do {
            // Analyze the conversation for escalation triggers
            intentAnalysis = check analyzeEscalationIntent(ctx, request.message, result);
            needsEscalation = shouldEscalate(intentAnalysis);
        } on error e {
            log:printWarn(string `Error analyzing escalation intent: ${e.message()}`);
        }
        
        // If escalation is needed, handle it
        if needsEscalation && request.sessionId is string {
            log:printInfo(string `Escalation triggered for session ${request.sessionId}: ${intentAnalysis?.intent}`);
            
            do {
                EscalationContext escContext = buildEscalationContext(
                    request.sessionId,
                    request.userId ?: "unknown",
                    ctx.get("accessToken"),
                    [],
                    intentAnalysis ?: {
                        intent: "unknown",
                        confidence: 0,
                        shouldEscalate: true,
                        reason: "Manual escalation triggered"
                    }
                );
                
                // Get customer name for the agent
                string customerName = request.userId ?: "Valued Customer";
                
                // Handle the escalation
                EscalationResponse escalationResp = check handleEscalation(
                    request.sessionId,
                    escContext,
                    customerName
                );
                
                // Return escalation response with agent details
                return {
                    message: escalationResp.message,
                    escalated: escalationResp.escalated,
                    escalationReason: escalationResp.escalationReason,
                    agentSessionToken: escalationResp.agentSessionToken,
                    agentQueueId: escalationResp.agentQueueId,
                    estimatedWaitTime: escalationResp.estimatedWaitTime
                };
            } on error e {
                log:printError(string `Error during escalation: ${e.message()}`);
                logEscalationError(request.userId ?: "unknown", request.sessionId ?: "unknown", e.message());
                
                // Graceful fallback: return to user without live agent
                return {
                    message: string `I apologize, but I'm currently unable to connect you to a live agent. Please try again in a moment. In the meantime, your concern (${intentAnalysis?.intent}) is important to us. ${result}`,
                    escalated: false,
                    escalationReason: "Escalation system temporarily unavailable"
                };
            }
        }
        
        // No escalation needed, return normal response
        return {
            message: result,
            escalated: false
        };
    }
}
