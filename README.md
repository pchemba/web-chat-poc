# AAA Concierge

An AI-powered concierge agent for AAA members. Members chat with a web UI that is backed by a Retrieval-Augmented Generation (RAG) service over a knowledge base of AAA documentation pages, with optional lookups against a Member API for personalized answers.

The system is implemented as a [Ballerina](https://ballerina.io) workspace (`rag`, `ingestion`, `webhook`) plus a Python scraper and a static web front-end.

## Architecture

```
                    ┌──────────────┐
                    │  scrape/     │  Scrapy spider
                    │  (Python)    │
                    └──────┬───────┘
                           │ produces
                           ▼
                    ┌──────────────┐        ┌──────────────┐
                    │  html/       │ ─────▶ │ GitHub repo  │
                    │  (HTML KB)   │        │  (separate)  │
                    └──────┬───────┘        └──────┬───────┘
                           │                       │ push event
                  bulk     │                       ▼
                  load     │              ┌────────────────┐
                           │              │  webhook/      │
                           │              │  (Ballerina)   │
                           ▼              └────────┬───────┘
                    ┌──────────────┐               │
                    │  ingestion/  │               │ incremental
                    │  (Ballerina) │               │ updates
                    └──────┬───────┘               │
                           │                       │
                           ▼                       ▼
                    ┌──────────────────────────────────┐
                    │       Pinecone (vector DB)       │
                    └──────────────┬───────────────────┘
                                   │
                                   │ similarity search
                                   ▼
   ┌───────────┐    POST     ┌──────────────┐    ┌────────────┐
   │  web/     │ ──────────▶ │  rag/        │ ─▶ │  OpenAI    │
   │ (chat UI) │ /aaaConcierge│ (Ballerina) │    │ gpt-4.1    │
   └───────────┘             └──────┬───────┘    └────────────┘
                                    │
                                    ▼
                             ┌──────────────┐
                             │  Member API  │
                             └──────────────┘
```

## Project layout

| Path         | Role |
| ------------ | ---- |
| `rag/`       | Ballerina HTTP service — the AAA Concierge agent |
| `ingestion/` | Ballerina batch job — bulk-loads HTML into the vector store |
| `webhook/`   | Ballerina HTTP service — keeps the vector store in sync with the HTML repo |
| `web/`       | Static chat UI that talks to `rag/` |
| `html/`      | The knowledge-base content (AAA pages) |
| `scrape/`    | Python Scrapy project that produces `html/` |
| `Ballerina.toml` | Workspace file declaring `ingestion`, `rag`, `webhook` |

## `rag/` — AAA Concierge Agent

A Ballerina HTTP service exposing `POST /aaaConcierge`. This is the brain of the system: it accepts a chat message (with `userId` and `sessionId`), retrieves relevant passages from the Pinecone knowledge base, optionally calls the Member API to personalize the response (roadside assistance, insurance products, travel services, etc.), and asks OpenAI **GPT-4.1** to generate a conversational answer with source URL citations. Embeddings are produced with `text-embedding-3-small`.

Required configuration (`rag/Config.toml`):

```toml
openaiApiKey      = "..."
pineconeServiceUrl = "https://<index>-<project>.svc.<region>.pinecone.io"
pineconeApiKey    = "..."
memberEndpointUrl = "https://.../members"
```

Run it with:

```sh
bal run rag
```

## `ingestion/` — Knowledge Base Loader

A one-shot Ballerina program that bootstraps the vector store. It walks the `html/` folder, splits each page into ~1000-character chunks (with 200-character overlap), generates embeddings via OpenAI, and upserts them into Pinecone tagged with the original `sourceUrl` from `html/mapping.json`. Run it once when bringing up a fresh environment; afterwards, the `webhook/` service handles updates incrementally.

Required configuration (`ingestion/Config.toml`):

```toml
pineconeApiKey    = "..."
pineconeServiceUrl = "..."
openAiApiKey      = "..."
```

Run it with:

```sh
bal run ingestion
```

## `webhook/` — Change-Detection Pipeline

A Ballerina HTTP service that listens on port `8080` at `POST /webhook` and acts as a GitHub webhook receiver. In production the `html/` knowledge base lives in its **own GitHub repository**; whenever a page is added, modified, or removed and pushed to the main branch, GitHub fires this webhook and the pipeline updates Pinecone in place — no manual re-ingestion needed.

The flow:

1. Verify the GitHub `X-Hub-Signature-256` (HMAC-SHA256) against `webhookSecret`.
2. Filter for pushes on the configured branch (default `main`).
3. Pull the list of added/modified HTML files from the push event.
4. Fetch each file's content from the GitHub Contents API (base64-decoded).
5. For modified files, delete the existing vectors for that `sourceUrl` from Pinecone.
6. Re-chunk, re-embed, and upsert the new content.

Required configuration (`webhook/Config.toml`):

```toml
pineconeApiKey    = "..."
pineconeServiceUrl = "..."
openAiApiKey      = "..."
gitHUb            = "ghp_..."        # GitHub token
githubOwner       = "<org-or-user>"
githubRepo        = "<html-repo>"
githubBranch      = "main"           # optional, defaults to main
webhookSecret     = "..."            # shared with the GitHub webhook config
listenerPort      = 8080             # optional
```

Run it with:

```sh
bal run webhook
```

Then point a GitHub webhook at `http://<host>:8080/webhook` with content type `application/json` and the matching secret.

## `web/` — Chat UI

`web/index.html` is a self-contained, pre-built chat interface (compiled from a Next.js app) that posts user messages to the `rag` service's `/aaaConcierge` endpoint and renders the streamed responses. It can be opened directly in a browser or served as a static file from any HTTP server. It is the only front-end users interact with.

## `html/` — Knowledge Base Content

The HTML pages that make up the AAA knowledge base — insurance (car, life, home, pet, business), roadside assistance, travel, membership benefits, and more (~169 files). `html/mapping.json` keeps the relationship between each local file and its original source URL on aaa.com so the agent can cite answers correctly. In production this folder lives in a **separate GitHub repository** and is kept in sync with Pinecone via the `webhook/` service.

## `scrape/` — AAA Website Scraper

A Python [Scrapy](https://scrapy.org) project that crawls the AAA website and produces the HTML files in `html/` along with `mapping.json`. See `scrape/README.md` for usage details.

## End-to-end setup

1. (Optional, one time) Run `scrape/` to generate `html/`, or pull the existing `html/` repo.
2. Configure and run `bal run ingestion` to bulk-load Pinecone.
3. Configure and run `bal run rag` to start serving the chat API.
4. Open `web/index.html` in a browser pointed at the `rag` service.
5. (Production) Deploy `webhook/` and register it as a GitHub webhook on the `html/` repo so the knowledge base stays current automatically.
#   w e b - c h a t - p o c  
 