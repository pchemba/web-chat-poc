import ballerina/file;
import ballerina/io;

function getHtmlFilesPaths(string folderPath) returns string[]|error {
    file:MetaData[] metadata = check file:readDir(folderPath);
    return metadata.filter(meta => meta.absPath.endsWith(".html")).'map(meta => meta.absPath);
}

function getFileNameToSourceUrulMapping() returns map<string>|error {
    json sourceUrlsJson = check io:fileReadJson("../html/mapping.json");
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