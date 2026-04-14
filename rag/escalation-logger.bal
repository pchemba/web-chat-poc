// Escalation logger for tracking and auditing escalation events
// Maintains logs of all escalations for analytics and debugging

import ballerina/log;
import ballerina/time;
import ballerina/io;

# In-memory escalation log storage
final EscalationLogEntry[] escalationLogs = [];

# Log an escalation event
# + context - The escalation context with details
# + return - Error if logging fails
public isolated function logEscalationEvent(EscalationContext context) returns error? {
    EscalationLogEntry entry = {
        timestamp: time:utcNow().time,
        userId: context.userId,
        aiSessionId: context.aiSessionId,
        escalationReason: context.escalationReason,
        detectedIntent: context.detectedIntent,
        confidenceScore: context.confidenceScore,
        agentSessionId: context.agentSessionId,
        outcome: ()
    };
    
    escalationLogs.push(entry);
    
    string logMessage = string `ESCALATION_EVENT: userId=${context.userId}, sessionId=${context.aiSessionId}, intent=${context.detectedIntent}, confidence=${context.confidenceScore}%, reason=${context.escalationReason}`;
    log:printInfo(logMessage);
    
    return ();
}

# Update escalation outcome after the escalation is processed
# + aiSessionId - The AI session ID to update
# + outcome - The outcome status (connected, timeout, error, etc.)
# + return - Error if session not found
public isolated function updateEscalationOutcome(string aiSessionId, string outcome) returns error? {
    foreach var i in 0..<escalationLogs.length() {
        if escalationLogs[i].aiSessionId == aiSessionId {
            EscalationLogEntry entry = escalationLogs[i];
            escalationLogs[i] = {
                timestamp: entry.timestamp,
                userId: entry.userId,
                aiSessionId: entry.aiSessionId,
                escalationReason: entry.escalationReason,
                detectedIntent: entry.detectedIntent,
                confidenceScore: entry.confidenceScore,
                agentSessionId: entry.agentSessionId,
                outcome: outcome
            };
            return ();
        }
    }
    
    return error(string `Escalation log entry for session ${aiSessionId} not found`);
}

# Log an escalation error
# + userId - The user ID
# + aiSessionId - The AI session ID
# + errorMessage - The error message
# + return - Error if logging fails
public isolated function logEscalationError(string userId, string aiSessionId, string errorMessage) {
    string logMessage = string `ESCALATION_ERROR: userId=${userId}, sessionId=${aiSessionId}, error=${errorMessage}`;
    log:printError(logMessage);
}

# Get escalation logs for a specific user
# + userId - The user ID to filter by
# + return - Array of escalation log entries for the user
public isolated function getEscalationLogsByUser(string userId) returns EscalationLogEntry[] {
    EscalationLogEntry[] userLogs = [];
    
    foreach var entry in escalationLogs {
        if entry.userId == userId {
            userLogs.push(entry);
        }
    }
    
    return userLogs;
}

# Get escalation logs for a specific session
# + aiSessionId - The AI session ID to filter by
# + return - The escalation log entry if found
public isolated function getEscalationLogBySession(string aiSessionId) returns EscalationLogEntry? {
    foreach var entry in escalationLogs {
        if entry.aiSessionId == aiSessionId {
            return entry;
        }
    }
    
    return ();
}

# Get all escalation logs
# + return - Array of all escalation log entries
public isolated function getAllEscalationLogs() returns EscalationLogEntry[] {
    return escalationLogs.clone();
}

# Get escalation statistics
# + return - Statistics about escalations
public isolated function getEscalationStatistics() returns record {
    total: int;
    byIntent: map<int>;
    successes: int;
    errors: int;
    pending: int;
    avgConfidence: decimal;
} {
    int total = escalationLogs.length();
    map<int> byIntent = {};
    int successes = 0;
    int errors = 0;
    int pending = 0;
    int confidenceSum = 0;
    
    foreach var entry in escalationLogs {
        // Count by intent
        int count = byIntent[entry.detectedIntent] ?: 0;
        byIntent[entry.detectedIntent] = count + 1;
        
        // Count outcomes
        match entry.outcome {
            "connected" => {
                successes += 1;
            }
            "error" => {
                errors += 1;
            }
            () => {
                pending += 1;
            }
            _ => {}
        }
        
        confidenceSum += entry.confidenceScore;
    }
    
    decimal avgConfidence = total > 0 ? <decimal>confidenceSum / total : 0;
    
    return {
        total: total,
        byIntent: byIntent,
        successes: successes,
        errors: errors,
        pending: pending,
        avgConfidence: avgConfidence
    };
}

# Print escalation statistics to log
public isolated function printEscalationStatistics() {
    var stats = getEscalationStatistics();
    string statsMessage = string `ESCALATION_STATS: total=${stats.total}, successes=${stats.successes}, errors=${stats.errors}, pending=${stats.pending}, avgConfidence=${stats.avgConfidence}`;
    log:printInfo(statsMessage);
}
