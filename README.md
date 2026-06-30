# Anakon

Anakon is a platform for searching, validating, and managing bibliographic (Marc21) records across Czech library institutions. Marc21 data is ingested from multiple sources, indexed into Elasticsearch, and exposed through a REST API and Angular web interface.

This repository is the **production deployment configuration**. It contains the Docker Compose stack, environment files, Caddy reverse proxy config, Elasticsearch initialization scripts, and scheduled job definitions required to run Anakon on a VPS.

For component-specific documentation and local development guides, see the individual service repositories listed in the [Components](#components) section.

---

## Architecture

```mermaid
graph TD
    Browser([Browser]) --> Caddy[Caddy\nReverse Proxy]

    subgraph app[Application]
        Frontend[Frontend\nAngular]
        Backend[Backend\nNode.js API]
        Executor[Executor\nAsync Worker]
    end

    subgraph data[Data Stores]
        DB[(PostgreSQL)]
        ES[(Elasticsearch)]
    end

    subgraph ops[Operations]
        Importer[Importer]
        Ofelia[Ofelia\nScheduler]
        Kibana[Kibana]
    end

    Caddy --> Frontend
    Caddy --> Backend
    Caddy --> ES

    Frontend --> Backend
    Backend --> DB
    Backend --> ES
    Executor --> DB
    Executor --> ES
    Importer --> ES
    Ofelia -->|schedules| Importer
    Kibana --> ES
```

---

## Components

| Component | Purpose | Source |
|---|---|---|
| **Frontend** | Angular web application | [anakon-frontend](https://github.com/moravianlibrary/anakon-frontend) |
| **Backend** | Node.js REST API connecting the data stores to the frontend | [anakon-backend](https://github.com/moravianlibrary/anakon-backend) |
| **Executor** | Async worker that picks up queued tasks from PostgreSQL and processes them | [anakon-dtd-executor](https://github.com/moravianlibrary/anakon-dtd-executor) |
| **DTD Tasks** | Task definitions (JARs) loaded and run by the Executor | [anakon-dtd-definitions](https://github.com/moravianlibrary/anakon-dtd-definitions) |
| **Importer** | CLI tool that parses and indexes Marc21 records into Elasticsearch | [anakon-data-pipeline](https://github.com/moravianlibrary/anakon-data-pipeline) |
| **PostgreSQL** | Stores application state, user data, and the Executor task queue | Docker |
| **Elasticsearch** | Stores and indexes Marc21 records | Docker |
| **Kibana** | Visualization dashboard connected to Elasticsearch for data exploration | Docker |
| **Caddy** | Reverse proxy with automatic TLS via Let's Encrypt | Docker |

---

## VPS Deployment

### Prerequisites

- Docker and Docker Compose installed on the VPS
- Ports **80** and **443** open in the firewall
- DNS A records pointing to the VPS IP for all domains used in `caddy/Caddyfile`

### Repository Layout

| Path | Purpose |
|---|---|
| `docker-compose.yml` | Defines all services and their startup dependencies |
| `caddy/Caddyfile` | Reverse proxy config — domain names and TLS |
| `backend/.env` | Backend API connection config |
| `database/.env` | PostgreSQL credentials |
| `elasticsearch/.env` | Elasticsearch passwords and JVM heap settings |
| `kibana/.env` | Kibana → Elasticsearch connection |
| `executor/.env` | Executor database and Elasticsearch config |
| `executor/dtd/` | DTD task JARs and per-process config files |
| `executor/runs/` | Output directory written by the Executor at runtime |
| `importer/` | Importer JAR, institution profiles, cron scripts, and config |
| `ofelia/config.ini` | Scheduled job definitions |
| `elasticsearch/init.sh` | One-time Elasticsearch initialization script |

### First-Time Setup

#### 1. Load Docker images

The application images (`trinera/anakon-*`) are currently distributed as `.tar` archives. Load each one before starting the stack:

```bash
docker load -i <image>.tar
```

Verify the loaded images with `docker images | grep trinera`. Once a container registry is available, this step will be replaced by a standard `docker compose pull`.

#### 2. Fill in credentials

Replace all `CHANGE_ME` placeholders across the `.env` files and `importer/config.properties`. Where a credential is shared between services, use the same value in both places — for example, `ELASTIC_PASSWORD` in `elasticsearch/.env` must match the corresponding key in `backend/.env`, `kibana/.env`, and `executor/.env`.

Set the Let's Encrypt notification email in `caddy/Caddyfile` as well.

#### 3. Verify DNS

All domains in `caddy/Caddyfile` must resolve to the VPS IP before the stack is started. Caddy requests TLS certificates on first boot and will fail to serve HTTPS if DNS is not propagated yet.

#### 4. Start the stack

```bash
docker compose up -d
```

Docker Compose respects the `depends_on` health checks defined in `docker-compose.yml`, so services start in the correct order automatically. `es-init` will run once, initialize Elasticsearch, and exit.

---

### Service Notes

#### Elasticsearch initialization (`es-init`)

`es-init` is a short-lived init container. It runs once after Elasticsearch passes its health check and performs two tasks:

1. Creates the Marc21 index using the mapping and settings defined in `elasticsearch/index-settings.json`.
2. Provisions three Elasticsearch users: a read-write user for the Importer and Executor, a read-only user for the Backend API, and a Kibana admin user.

After completing, `es-init` exits and does not restart. On subsequent `docker compose up` calls it will run again, but Elasticsearch will simply reject the duplicate resource creation requests — the index and users from the first run remain intact.

If you need to re-initialize from scratch (e.g. after wiping the `elasticsearch_data` volume), running `docker compose up es-init` is sufficient.

#### Scheduled imports (Ofelia)

[Ofelia](https://github.com/mcuadros/ofelia) is a Docker-native job scheduler. Rather than managing cron on the host, Ofelia reads `ofelia/config.ini` and executes commands inside other running containers on a defined schedule.

The Importer container is kept alive indefinitely — it has no long-running process of its own — specifically to give Ofelia a stable execution target. Ofelia accesses the Docker socket (`/var/run/docker.sock`) to trigger `docker exec` calls into that container.

| Job | Schedule | What it does |
|---|---|---|
| `weekly-sync` | Every Monday at 01:00 | Full re-index of all configured institution profiles |
| `daily-update` | Daily at 09:00 | Incremental update for a subset of profiles |

Schedules are defined in standard cron syntax in `ofelia/config.ini`.

#### Running the importer manually

Ofelia triggers the scheduled imports automatically. To inspect logs, data files, or institution profiles — or to kick off a sync outside the schedule — exec into the running importer container:

```bash
docker exec -it anakon-importer-1 bash
cd /app
```

From there you can browse logs, data, and profiles, or run a sync directly:

```bash
./scripts/weekly-sync.sh   # full re-index of all profiles
./scripts/daily-update.sh  # incremental update
```

Because these scripts can run for a long time, start a tmux session inside the container first so you can detach and reattach without interrupting the job:

```bash
tmux new -s sync
./scripts/weekly-sync.sh
# Ctrl-B D  to detach; tmux attach -t sync to come back
```

---

### Public Endpoints

| URL | Routes to |
|---|---|
| `https://anakon.trinera.cloud` / `https://app.anakon.cz` | Frontend |
| `https://api.anakon.trinera.cloud` / `https://api.anakon.cz` | Backend API |
| `https://es.anakon.trinera.cloud` / `https://es.anakon.cz` | Elasticsearch |

Kibana is not publicly exposed — it is accessible on port `5601` directly on the VPS.

---

## Local Development

Each service has its own repository with a local setup guide. The general startup order is: **PostgreSQL → Elasticsearch → Executor → Backend → Frontend**.

| Component | Repository | Stack |
|---|---|---|
| Frontend | [anakon-frontend](https://github.com/moravianlibrary/anakon-frontend) | Node.js, Angular |
| Backend | [anakon-backend](https://github.com/moravianlibrary/anakon-backend) | Node.js 18+ |
| Executor | [anakon-dtd-executor](https://github.com/moravianlibrary/anakon-dtd-executor) | Java 11, Gradle |
| DTD Tasks | [anakon-dtd-definitions](https://github.com/moravianlibrary/anakon-dtd-definitions) | Java 11, Gradle |
| Importer | [anakon-data-pipeline](https://github.com/moravianlibrary/anakon-data-pipeline) | Java 21, Gradle |

PostgreSQL and Elasticsearch can be started locally using this repository's Docker Compose file targeting only those services:

```bash
docker compose up -d database elasticsearch
```
