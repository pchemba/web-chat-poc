import ballerina/ai;
import ballerina/http;
import ballerinax/ai.openai;
import ballerinax/ai.pinecone;
import ballerinax/pinecone.vector;

final ai:GenericRecursiveChunker htmlChunker = new (maxChunkSize = 1000, maxOverlapSize = 200);
final pinecone:VectorStore pineconeVectorstore = check new (string `${pineconeServiceUrl}`, string `${pineconeApiKey}`);
final vector:Client pineconeClient = check new ({apiKey: pineconeApiKey}, pineconeServiceUrl);
final openai:EmbeddingProvider embeddingModel = check new (openAiApiKey, openai:TEXT_EMBEDDING_3_SMALL);
final ai:VectorKnowledgeBase knowledgeBase = new (pineconeVectorstore, embeddingModel, chunker = ai:DISABLE);

final http:Client githubApiClient = check new ("https://api.github.com", {
    auth: {token: gitHUb},
    httpVersion: http:HTTP_1_1
});
