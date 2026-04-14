// Session tracker for managing AI-to-Agent session linkage
// Maintains mapping between AI concierge sessions and live Genesys agent sessions

import ballerina/sync;

# In-memory session tracker
# Maps AI session IDs to agent session details
final map<EscalationContext> & readonly sessionRegistry = {};
final sync:Lock sessionLock = new ();

# Create a linked session between AI and agent
# + aiSessionId - The AI concierge session ID
# + escalationContext - The complete escalation context
# + return - Error if session creation fails
public isolated function createLinkedSession(
    string aiSessionId,
    EscalationContext escalationContext
) returns error? {
    lock {
        if sessionRegistry.hasKey(aiSessionId) {
            return error(string `Session ${aiSessionId} already exists`);
        }
        sessionRegistry[aiSessionId] = escalationContext;
    }
}

# Get linked session details for an AI session
# + aiSessionId - The AI concierge session ID
# + return - The escalation context if found, null otherwise
public isolated function getLinkedSession(string aiSessionId) returns EscalationContext? {
    lock {
        return sessionRegistry[aiSessionId];
    }
}

# Update an existing session with agent details
# + aiSessionId - The AI session ID to update
# + agentSessionId - The Genesys agent session ID
# + agentQueueId - The Genesys queue ID
# + estimatedWaitTime - Estimated wait time in seconds
# + return - Error if session not found
public isolated function updateSessionWithAgentDetails(
    string aiSessionId,
    string agentSessionId,
    string agentQueueId,
    int estimatedWaitTime
) returns error? {
    lock {
        EscalationContext? context = sessionRegistry[aiSessionId];
        if context is () {
            return error(string `Session ${aiSessionId} not found`);
        }
        
        EscalationContext updatedContext = {
            aiSessionId: context.aiSessionId,
            userId: context.userId,
            accessToken: context.accessToken,
            conversationHistory: context.conversationHistory,
            escalationReason: context.escalationReason,
            detectedIntent: context.detectedIntent,
            confidenceScore: context.confidenceScore,
            timestamp: context.timestamp,
            agentSessionId: agentSessionId,
            agentQueueId: agentQueueId,
            estimatedWaitTime: estimatedWaitTime
        };
        
        sessionRegistry[aiSessionId] = updatedContext;
    }
}

# Clean up a session from the tracker
# + aiSessionId - The AI session ID to remove
# + return - True if session was removed, false if not found
public isolated function removeSession(string aiSessionId) returns boolean {
    lock {
        return sessionRegistry.remove(aiSessionId) is EscalationContext;
    }
}

# Get all active escalation sessions
# + return - Array of all tracked escalation contexts
public isolated function getActiveSessions() returns EscalationContext[] {
    lock {
        EscalationContext[] activeSessions = [];
        foreach var context in sessionRegistry {
            activeSessions.push(context);
        }
        return activeSessions;
    }
}

# Check if a session is already escalated
# + aiSessionId - The AI session ID to check
# + return - True if session has been escalated, false otherwise
public isolated function isSessionEscalated(string aiSessionId) returns boolean {
    lock {
        EscalationContext? context = sessionRegistry[aiSessionId];
        if context is () {
            return false;
        }
        return context.agentSessionId is string;
    }
}

# Get session statistics for monitoring
# + return - Statistics about tracked sessions
public isolated function getSessionStatistics() returns record {total: int; escalated: int; pending: int} {
    lock {
        int total = sessionRegistry.length();
        int escalated = 0;
        
        foreach var context in sessionRegistry {
            if context.agentSessionId is string {
                escalated += 1;
            }
        }
        
        return {
            total: total,
            escalated: escalated,
            pending: total - escalated
        };
    }
}
