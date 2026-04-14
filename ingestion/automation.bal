import ballerina/ai;
import ballerina/log;

public function main() returns error? {
    map<string> fileToSourceUrl = check getFileNameToSourceUrulMapping();
    do {
        log:printInfo("Ingestion started");
        ai:Document[]|ai:Document loadedDocs = check loader.load();
        ai:Document[] docs = (loadedDocs is ai:Document) ? [loadedDocs] : loadedDocs;
        foreach ai:Document doc in docs {
            string fileName = doc.metadata?.fileName ?: "";
            do {
                log:printInfo(string `Ingesting ${fileName}`);
                string sourceUrl = fileToSourceUrl[fileName] ?: "";
                ai:Chunk[] chunks = check htmlChunker.chunk(doc);
                foreach ai:Chunk chunk in chunks {
                    chunk.metadata["sourceUrl"] = sourceUrl;
                }
                check knowledgeBase.ingest(chunks);
                log:printInfo(string `Ingested ${fileName}`);
            } on fail error e {
                log:printInfo(string `Failed ingestion for ${fileName}`, e);
            }
        }
        log:printInfo("Ingestion completed");
    } on fail error e {
        log:printError("Error occurred", 'error = e);
        return e;
    }
}

