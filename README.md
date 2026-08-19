# Anakon

Anakon is a platform for searching, validating, and managing bibliographic MARC 21 records across Czech library institutions. This repository is its **deployment configuration** - the Docker Compose stack, environment templates, reverse-proxy config, and scheduled jobs needed to run Anakon on a single VPS.


---

## Contents

- [Architecture](#architecture)
- [Components](#components)
- [Repository layout](#repository-layout)
- [Prerequisites](#prerequisites)
- [Deployment](#deployment)
- [Public endpoints](#public-endpoints)
- [Scheduled imports](#scheduled-imports)
- [Everyday commands](#everyday-commands)
- [Local development](#local-development)
- [Further documentation](#further-documentation)

---

## Architecture

```mermaid
graph TD
    Browser([Browser]) --> Caddy[Caddy<br/>Reverse Proxy]

    subgraph app[Application]
        Frontend[Frontend<br/>Angular]
        Backend[Backend<br/>Node.js API]
        Executor[Executor<br/>Async Worker]
    end

    subgraph data[Data Stores]
        DB[(PostgreSQL)]
        ES[(Elasticsearch)]
    end

    subgraph ops[Operations]
        Importer[Importer]
        Ofelia[Ofelia<br/>Scheduler]
        Kibana[Kibana]
    end

    Caddy --> Frontend
    Caddy --> Backend
    Caddy --> ES

    Frontend --> Backend
    Backend --> DB
    Backend --> ES
    Executor --> DB
    Executor --> Backend
    Importer --> ES
    Ofelia -->|schedules| Importer
    Kibana --> ES
```

---

## Components

| Component | What it does | Source | Deployed as |
|---|---|---|---|
| **Frontend** | Angular web application | [anakon-frontend](https://github.com/moravianlibrary/anakon-frontend) | `trinera/anakon-frontend:1.3.0` |
| **Backend** | REST API at `/api/v3`; auth, search, queue, downloads | [anakon-backend](https://github.com/moravianlibrary/anakon-backend) | `trinera/anakon-backend:1.4.0` |
| **Executor** | Worker that runs queued long-running processes | [anakon-dtd-executor](https://github.com/moravianlibrary/anakon-dtd-executor) | `trinera/anakon-executor:1.9.3` |
| **DTD processes** | Process implementations loaded by the executor | [anakon-dtd-definitions](https://github.com/moravianlibrary/anakon-dtd-definitions) | `anakon-dtd-processes-1.9.4.jar` |
| **Importer** | Harvests MARC 21 exports and indexes them | [anakon-data-pipeline](https://github.com/moravianlibrary/anakon-data-pipeline) | `eclipse-temurin:23-jre` + `anakon-data-pipeline-2.0.jar` |
| **PostgreSQL** | User accounts, saved queries, process queue | — | `postgres:18` |
| **Elasticsearch** | Stores and indexes MARC 21 records | — | `elasticsearch:8.8.0` |
| **es-init** | One-shot: creates the index and service users | this repo | `alpine:latest` |
| **Kibana** | Ad-hoc inspection of indexed records | — | `kibana:8.8.0` |
| **Caddy** | Reverse proxy with automatic Let's Encrypt TLS | this repo | `caddy` |
| **Ofelia** | Runs the importer scripts on a schedule | this repo | `jtbry/ofelia:latest` |

---

## Repository layout

```
.
├── docker-compose.yml            # all services, volumes, health checks, dependencies
├── docs/                         # deployment reference (see Further documentation)
│
├── caddy/
│   └── Caddyfile                 # domains, TLS contact address, proxy routes
├── database/
│   ├── .env                      # PostgreSQL credentials
│   └── anakon-test.sql           # schema + seed; applied only to an empty data volume
├── elasticsearch/
│   ├── .env                      # ES runtime settings and es-init config
│   ├── index-settings.json       # index mapping, analyzers, dynamic templates
│   └── init.sh                   # creates the index and the three service users
│
├── backend/
│   └── .env
├── frontend/
│   └── .env
├── executor/
│   ├── .env
│   └── dtd/
│       ├── dynamic-config.yaml   # executor tuning + process catalogue (read by executor AND backend)
│       ├── *.jar                 # process implementations, referenced by jar_name
│       └── *.config              # per-process settings and service credentials
├── kibana/
│   └── .env
│
├── importer/
│   ├── anakon-data-pipeline-2.0.jar
│   ├── config.properties         # importer → Elasticsearch connection
│   ├── profiles/
│   │   ├── full/*.prof           # full-sync arguments, one file per library base
│   │   └── update/*.prof         # incremental-update arguments
│   └── scripts/
│       ├── weekly-sync.sh
│       └── daily-update.sh
└── ofelia/
    └── config.ini                # scheduled job definitions
```


---

## Prerequisites

| Requirement | Value | Notes |
|---|---|---|
| Docker Engine | with the Compose **v2** plugin | every command here is `docker compose`, not `docker-compose` |
| RAM | **≥ 40 GB** | Elasticsearch is capped at `mem_limit: 36G` with an 8 GB JVM heap; lower both for a smaller host |
| Disk | 100 GB, **growing** | the index plus importer scratch space |
| Open ports | **80**, **443** | Caddy only; see [docs/ports.md](docs/ports.md) for everything else |
| DNS | an **A** record per domain in `caddy/Caddyfile` → the VPS IP | must resolve **before** the first start |
| Outbound network | HTTP/HTTPS to the library servers | `aleph.mzk.cz`, `aleph.nkp.cz`, and the Kramerius APIs |
| Application images | `.tar` archives | not on a registry |


---

## Deployment

### 1. Clone into a directory named `anakon`

```bash
git clone https://github.com/moravianlibrary/anakon.git
cd anakon
```


### 2. Load the application images

The `trinera/anakon-*` images are distributed as `.tar` archives and need to be build from their respective git repository:

```bash
docker load -i anakon-frontend-1.3.0.tar
docker load -i anakon-backend-1.4.0.tar
docker load -i anakon-executor-1.9.3.tar

docker images | grep trinera   # verify
```

Everything else is pulled from Docker Hub automatically.

### 3. Fill in credentials

Replace every `CHANGE_ME` in the `.env` files, in `importer/config.properties`, and in `executor/dtd/*.config`. Per-variable documentation lives in each component's own repository.

Values that must be identical in more than one place:

| Value | Source of truth | Must match |
|---|---|---|
| `elastic` superuser password | `elasticsearch/.env` → `ELASTIC_PASSWORD` | `backend/.env` → `APP_ELASTIC_PASSWORD`; `importer/config.properties` → `es.password` |
| `anakon-kibana` password | `elasticsearch/.env` → `USER_KIBANA_PASSWORD` | `kibana/.env` → `ELASTICSEARCH_PASSWORD` |
| PostgreSQL password | `database/.env` → `POSTGRES_PASSWORD` | `backend/.env` and `executor/.env` → `APP_DB_PASSWORD` |
| Index name (`anakon_test`) | `elasticsearch/.env` → `ELASTIC_INDEX` | `importer/config.properties` → `es.index`; the path suffix of `backend/.env` → `APP_ELASTIC_URL` |
| `anakon.worker` password | the `user_account` table, seeded from `database/anakon-test.sql` | every `executor/dtd/*.config` → `anakon_password` |
| Backend port (`3000`) | `backend/.env` → `APP_BACKEND_PORT` | the `caddy/Caddyfile` upstream; `anakon_base_url` in `executor/dtd/*.config` |

Two more edits before starting:

- `frontend/.env` → `APP_ANAKON_API_SERVICE_URL` is resolved **by the browser**, so it must be the public API address (`https://api.<example>.cz/api/v3`). Pointing it at `http://backend:3000` produces a frontend that loads and then fails every request.
- `caddy/Caddyfile` → set the Let's Encrypt contact address at the top.

### 4. Verify DNS, then start

Caddy requests certificates on first boot. If a domain does not resolve to the VPS yet, that certificate fails - and since `backend`, `kibana`, and `importer` all wait for Caddy's health check, a broken Caddy blocks most of the stack.

```bash
dig +short app.anakon.cz api.anakon.cz es.anakon.cz

docker compose up -d
docker compose logs -f es-init   # watch the index and users being created
```

Compose honours the `depends_on` health conditions, so services come up in the right order on their own. The index is empty until the first import runs - see [Scheduled imports](#scheduled-imports).

---

## Scheduled imports

| Job | Schedule | What it does |
|---|---|---|
| `weekly-sync` | Mondays 01:00 | Full re-index of every configured library base |
| `daily-update` | Daily 09:00 | Incremental update, then an OAI-PMH harvest for the Aleph bases |

Times are `Europe/Prague`. The importer container has no long-running process of its own and is kept awake deliberately, purely to give Ofelia something to `docker exec` into.

Editing the schedule, choosing which library bases run, and triggering an import by hand are covered in [docs/scheduled-imports.md](docs/scheduled-imports.md).

---

## Everyday commands

```bash
docker compose up -d                          # start, or apply changes
docker compose ps                             # health of every service
docker compose logs -f backend executor       # follow specific services
docker compose restart caddy                  # after editing the Caddyfile
docker compose down                           # stop; named volumes are kept
```

`docker compose down -v` **deletes every named volume** - the database, the index, process outputs, and the TLS certificates. Do not use it on the VPS.

Deploying a new application version: `docker load -i` the new `.tar`, bump the tag in `docker-compose.yml`, then `docker compose up -d <service>`.

---

## Local development

Each component builds and runs from its own repository. The dependency order matches production: **PostgreSQL → Elasticsearch → es-init → Executor → Backend → Frontend**.

| Component | Repository | Build requirements |
|---|---|---|
| Frontend | [anakon-frontend](https://github.com/moravianlibrary/anakon-frontend) | Node.js 18.13+ or 20+, npm (Angular 17.2) |
| Backend | [anakon-backend](https://github.com/moravianlibrary/anakon-backend) | Node.js 20, npm (TypeScript 5.6, Express 4) |
| Executor | [anakon-dtd-executor](https://github.com/moravianlibrary/anakon-dtd-executor) | JDK 11, Gradle wrapper 8.13 |
| DTD processes | [anakon-dtd-definitions](https://github.com/moravianlibrary/anakon-dtd-definitions) | JDK 11, Gradle wrapper 8.14 |
| Importer | [anakon-data-pipeline](https://github.com/moravianlibrary/anakon-data-pipeline) | JDK 17+, Gradle wrapper 8.14 |

The executor and the process JARs it loads are both on **Java 11** - a process built against a newer JDK will not load.

---

## Further documentation

- [docs/ports.md](docs/ports.md) - every port, in this stack and in local development
- [docs/scheduled-imports.md](docs/scheduled-imports.md) - how Ofelia differs from cron, which library bases run, running an import by hand
- [docs/operations.md](docs/operations.md) - re-initializing Elasticsearch, the database seed, inspecting process runs, volumes
- [docs/dtd-processes.md](docs/dtd-processes.md) - the deployed processes and how to add one
