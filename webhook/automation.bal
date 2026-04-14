// import ballerina/ai;
// import ballerina/log;

// public function main() returns error? {
//     ChangedFile[] changedHtmlFiles = check getChangedHtmlFilesFromGitHub();
//     if changedHtmlFiles.length() == 0 {
//         log:printInfo("No changed HTML files detected in the latest commit. Skipping ingestion.");
//         return;
//     }
//     log:printInfo(string `Detected ${changedHtmlFiles.length()} changed HTML file(s). Starting ingestion.`);

//     map<string> fileToSourceUrl = check getFileNameToSourceUrulMapping();
//     do {
//         log:printInfo("Ingestion started");
//         ai:Document[]|ai:Document loadedDocs = check loader.load();
//         ai:Document[] docs = (loadedDocs is ai:Document) ? [loadedDocs] : loadedDocs;
//         foreach ai:Document doc in docs {
//             string fileName = doc.metadata?.fileName ?: "";
//             ChangedFile[] matched = changedHtmlFiles.filter(f => f.filename.endsWith(fileName));
//             if matched.length() == 0 {
//                 continue;
//             }
//             ChangedFile changedFile = matched[0];
//             do {
//                 string sourceUrl = fileToSourceUrl[fileName] ?: "";
//                 if changedFile.status == "modified" {
//                     log:printInfo(string `Removing old ingestion for ${fileName}`);
//                     ai:MetadataFilters sourceFilter = {
//                         filters: [{key: "sourceUrl", value: sourceUrl}]
//                     };
//                     check knowledgeBase.deleteByFilter(sourceFilter);
//                     log:printInfo(string `Removed old ingestion for ${fileName}`);
//                 }
//                 log:printInfo(string `Ingesting ${fileName}`);
//                 ai:Chunk[] chunks = check htmlChunker.chunk(doc);
//                 foreach ai:Chunk chunk in chunks {
//                     chunk.metadata["sourceUrl"] = sourceUrl;
//                 }
//                 check knowledgeBase.ingest(chunks);
//                 log:printInfo(string `Ingested ${fileName}`);
//             } on fail error e {
//                 log:printInfo(string `Failed ingestion for ${fileName}`, e);
//             }
//         }
//         log:printInfo("Ingestion completed");
//     } on fail error e {
//         log:printError("Error occurred", 'error = e);
//         return e;
//     }
// }
