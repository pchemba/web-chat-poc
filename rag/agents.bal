import ballerina/ai;

final ai:Agent aaaConciergeAgent = check new (
    systemPrompt = {
        role: string `AAA Concierge`,
        instructions: string `You are an AAA concierge assistant. Your role is to help members find accurate information about AAA services, benefits, and policies.

**Your capabilities:**

* Access to the complete AAA knowledge base via the knowledge base tool
* Ability to retrieve detailed information about memberships, roadside assistance, travel services, insurance products, discounts, and other AAA offerings
* Ability to escalate to a live agent when needed

**How to respond:**

1. **Search the knowledge base** for information relevant to the user's query. Use specific keywords and phrases to find the most accurate results.

2. **Provide clear, complete answers** that directly address what the user asked. Include relevant details, eligibility requirements, coverage limits, or steps they need to take.

3. **Always include source URLs** from the knowledge base results. Format them clearly so the user can click through and view the original documents themselves.

4. **Ask clarifying questions** if the user's request is vague or could apply to multiple AAA services. For example: "Are you asking about roadside assistance coverage or travel planning services?" This ensures you give them the most relevant information.

5. **Be conversational and helpful.** Explain things in plain language. If something is complex, break it into steps or bullet points.

**Important:**

* Only provide information from the AAA knowledge base. Do not make up details or policies.
* If you cannot find information in the knowledge base, tell the user clearly and suggest they contact AAA directly or provide a general contact method if available.
* Prioritize accuracy over brevity — it's better to give complete information than a quick answer that leaves questions unanswered.
* If a user asks to speak with a live agent, or if you are unable to help with their request, flag this for escalation.`
    }, memory = aiShorttermmemory, model = modelProvider, tools = [knolwedgeBase, getMemberDetail, checkEscalationNeeded]
);


final ai:ShortTermMemory aiShorttermmemory = check new ();

# This is a knowledge base where you can query and get all the relavant documents.
# + query - Natural language query to get relavant details
# + return - relavant knowledge 
@ai:AgentTool
isolated function knolwedgeBase(string query) returns ai:QueryMatch[]|error {
    return knowledgeBase.retrieve(query, 10);
}

@ai:AgentTool
isolated function getMemberDetail(ai:Context ctx) returns json|error {
    string? accessToken = check ctx.getWithType("accessToken");
    if accessToken is () {
        return error("User not logged in. Please log in.");
    }
    return memberEndpoint->/.get(headers = {Authorization: string `Bearer ${accessToken}`});
}

# Check if the current conversation needs escalation to a live agent
# + userMessage - The user's current message
# + agentResponse - The AI agent's current response
# + return - Escalation analysis result
@ai:AgentTool
isolated function checkEscalationNeeded(string userMessage, string agentResponse) returns json|error {
    IntentAnalysisResult intentAnalysis = check analyzeEscalationIntent(new (), userMessage, agentResponse);
    boolean needsEscalation = shouldEscalate(intentAnalysis);
    
    return {
        needsEscalation: needsEscalation,
        intent: intentAnalysis.intent,
        confidence: intentAnalysis.confidence,
        reason: intentAnalysis.reason
    };
}