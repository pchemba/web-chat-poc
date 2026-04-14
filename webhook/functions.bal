import ballerina/lang.'array;
import ballerina/log;

function getFileNameToSourceUrulMapping() returns map<string>|error {
    json fileData = check githubApiClient->get(
        string `/repos/${githubOwner}/${githubRepo}/contents/url_mapping.json?ref=${githubBranch}`
    );
    string encodedContent = (check fileData.content).toString();
    string cleanBase64 = re `\n`.replaceAll(encodedContent.trim(), "");
    byte[] decodedBytes = check 'array:fromBase64(cleanBase64);
    json sourceUrlsJson = check (check string:fromBytes(decodedBytes)).fromJsonString();

    map<string> urlsMappings = check sourceUrlsJson.cloneWithType();
    map<string> fileToUrl = {};
    foreach [string, string] [url, filePath] in urlsMappings.entries() {
        string filePathStr = filePath.toString();
        int? fileNameStartIndex = filePathStr.lastIndexOf("/");
        string fileName = filePathStr.substring(fileNameStartIndex is () ? 0 : fileNameStartIndex + 1);
        fileToUrl[fileName] = url;
    }
    return fileToUrl;
}

function jsonToStringArray(json|error value) returns string[]|error {                                                                                                     
    return (check value).cloneWithType();                                                                                                                               
} 

function extractChangedHtmlFiles(json payload) returns ChangedFile[]|error {
    json[] commits = check payload.commits.ensureType();
    ChangedFile[] changedFiles = [];
    foreach json c in commits {
        string[] added = check jsonToStringArray(c.added);                                                                       
        string[] modified = check jsonToStringArray(c.modified);  
        foreach string f in added {
            if f.endsWith(".html") {
                changedFiles.push({filename: f, status: "added"});
            }
        }
        foreach string f in modified {
            if f.endsWith(".html") {
                changedFiles.push({filename: f, status: "modified"});
            }
        }
    }
    log:printInfo("Changed files ======" + changedFiles.toJsonString());
    return changedFiles;
}