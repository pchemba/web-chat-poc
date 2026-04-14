import ballerina/ai;

isolated function setAccessToken(ai:Context ctx, string? token) {
    ctx.set("accessToken", token);
}
