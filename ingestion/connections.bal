import ballerina/ai;
import ballerinax/ai.pinecone;
import ballerinax/ai.openai;

final ai:TextDataLoader loader = check new (...check getHtmlFilesPaths("../html"));
final ai:GenericRecursiveChunker htmlChunker = new (maxChunkSize = 1000, maxOverlapSize = 200);
final pinecone:VectorStore pineconeVectorstore = check new (string `${pineconeServiceUrl}`, string `${pineconeApiKey}`);
final openai:EmbeddingProvider embeddingModel = check new(openAiApiKey, openai:TEXT_EMBEDDING_3_SMALL);
final ai:VectorKnowledgeBase knowledgeBase = new (pineconeVectorstore, embeddingModel, chunker = ai:DISABLE);
