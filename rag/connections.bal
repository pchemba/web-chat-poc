import ballerina/ai;
import ballerina/http;
import ballerinax/ai.openai;
import ballerinax/ai.pinecone;

final openai:ModelProvider modelProvider = check new (string `${openaiApiKey}`, openai:GPT_4_1, temperature = 0.1);
final pinecone:VectorStore pineconeVectorstore = check new (string `${pineconeServiceUrl}`, string `${pineconeApiKey}`);
final openai:EmbeddingProvider embeddingModel = check new (openaiApiKey, openai:TEXT_EMBEDDING_3_SMALL);
final ai:VectorKnowledgeBase knowledgeBase = new (pineconeVectorstore, embeddingModel, chunker = ai:DISABLE);
final http:Client memberEndpoint = check new (memberEndpointUrl);
