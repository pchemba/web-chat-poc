import ballerina/ai;
import ballerina/crypto;
import ballerina/http;
import ballerina/lang.'array;
import ballerina/log;
import ballerinax/pinecone.vector;

service /webhook on new http:Listener(listenerPort) {
    resource function post .(http:Request req) returns http:Accepted|http:BadRequest|error {
        string rawPayload = check req.getTextPayload();
        string signature = check req.getHeader("X-Hub-Signature-256");

        byte[] hmac = check crypto:hmacSha256(rawPayload.toBytes(), webhookSecret.toBytes());
        string expectedSig = "sha256=" + hmac.toBase16();
        if expectedSig != signature {
            log:printWarn("Invalid webhook signature. Request rejected.");
            return http:BAD_REQUEST;
        }

        json payload = check rawPayload.fromJsonString();
        string ref = (check payload.ref).toString();
        if ref != string `refs/heads/main` {
            log:printInfo(string `Push event on '${ref}'. Skipping ingestion (not main branch).`);
            return http:ACCEPTED;
        }

        ChangedFile[] changedHtmlFiles = check extractChangedHtmlFiles(payload);
        if changedHtmlFiles.length() == 0 {
            log:printInfo("No changed HTML files in push event. Skipping ingestion.");
            return http:ACCEPTED;
        }

        _ = start runIngestion(changedHtmlFiles);
        return http:ACCEPTED;
    }
}

function runIngestion(ChangedFile[] changedHtmlFiles) returns error? {
    map<string> fileToSourceUrl = check getFileNameToSourceUrulMapping();
    do {
        log:printInfo("Ingestion started");
        foreach ChangedFile changedFile in changedHtmlFiles {
            do {
                string filePath = changedFile.filename;
                int? slashIdx = filePath.lastIndexOf("/");
                string fileName = filePath.substring(slashIdx is () ? 0 : slashIdx + 1);
                string sourceUrl = fileToSourceUrl[fileName] ?: "";

                json fileData = check githubApiClient->get(
                    string `/repos/${githubOwner}/${githubRepo}/contents/${filePath}?ref=${githubBranch}`
                );
                string encodedContent = (check fileData.content).toString();
                string cleanBase64 = re `\n`.replaceAll(encodedContent.trim(), "");
                byte[] decodedBytes = check 'array:fromBase64(cleanBase64);
                string htmlContent = check string:fromBytes(decodedBytes);

                ai:TextDocument doc = {
                    content: htmlContent,
                    metadata: {fileName: fileName, mimeType: "text/html"}
                };

                if changedFile.status == "modified" {
                    log:printInfo(string `Removing old ingestion for ${fileName}`);
                    vector:DeleteRequest deleteRequest = {
                        filter: {"sourceUrl": {"$eq": sourceUrl}}
                    };
                    _ = check pineconeClient->/vectors/delete.post(deleteRequest);
                    log:printInfo(string `Removed old ingestion for ${fileName}`);
                }

                log:printInfo(string `Ingesting ${fileName}`);
                ai:Chunk[] chunks = check htmlChunker.chunk(doc);
                foreach ai:Chunk chunk in chunks {
                    chunk.metadata["sourceUrl"] = sourceUrl;
                }
                check knowledgeBase.ingest(chunks);
                log:printInfo(string `Ingested ${fileName}`);
            } on fail error e {
                log:printInfo(string `Failed ingestion for ${changedFile.filename}`, e);
            }
        }
        log:printInfo("Ingestion completed");
    } on fail error e {
        log:printError("Ingestion error", 'error = e);
    }
}
