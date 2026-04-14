import ballerina/ai;

public type ChatReqMessage record {|
    *ai:ChatReqMessage;
    string userId?;
|};

# Enhanced chat response that includes escalation metadata
public type ChatRespMessage record {|
    string message;
    boolean escalated?;
    string? escalationReason;
    string? agentSessionToken;
    string? agentQueueId;
    int? estimatedWaitTime;
|};
