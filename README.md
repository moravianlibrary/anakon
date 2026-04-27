# Anakon

This document serves as the complete technical overview and local setup guide for the Anakon platform. 

# 1. System Overview

Anakon is a distributed system comprised of four main application components and two primary data stores. The system processes queued tasks asynchronously, imports external Marc data, and provides a fast, searchable interface via a Node.js backend and an Angular frontend.

## Architectural Diagram
```
                    ┌────────┐          
                    │Frontend│          
                    └───┬────┘          
                    ┌───▼───┐      
           ─────────┼Backend┼────────      
          │         └───┬───┘        │
   ┌──────▼──────┐  ┌───▼────┐   ┌───▼────┐      
   │ElasticSearch│  │Database◄───┼Executor│      
   └─▲───────▲──▲┘  └────────┘   └───┬────┘      
     │       │  │                ┌───▼─────┐         
     │       │   ────────────────┼DTD tasks│
     │       │                   └─────────┘
  ┌──┼───┐ ┌─┼──────┐    
  │Kibana│ │Importer│    
  └──────┘ └────────┘ 
  
  
     
```

## Component Breakdown

| **Component** | **Purpose** |
| ------------- | ----------- |
| Database      | Stores customer data, system state, and task queues. |
| ElasticSearch | Stores Marc records. |
| Kibana | A visualization dashboard connected directly to ElasticSearch for monitoring and data exploration. |
| Importer | A CLI tool that parses Marc data and imports them to the ElasticSearch. |
| Executor | An asynchronous worker that picks up queued tasks from PostgreSQL, processes them, and exports the results. |
| DTD tasks | Tasks run by Executor. Fetches data from ElasticSearch, processes or validates the data, and exports the results. |
| Backend (API) | A REST API layer that interacts with both PostgreSQL and ElasticSearch to serve data to the frontend. |
| Frontend | The user-facing web application that communicates with the Backend API. |

# 2. Technical Specifications Matrix

Use this table as a quick reference for repository locations, tech stack requirements, local ports, and configuration methods.

| **Component** | **Repository URL** | **Runtime / Tech Stack** | **Local Port** | **Config Method** |
| ------------ | --------- | ------- | ------ | ------ |
| Frontend | https://github.com/moravianlibrary/anakon-frontend.git | [Node.js](https://nodejs.org/en/) (npm), Angular | 4200 | `environment.ts` |
| Backend API | https://github.com/moravianlibrary/anakon-backend.git | [Node.js](https://nodejs.org/en/) 18+ | 3000 | `config.ts` |
| Executor | https://github.com/moravianlibrary/anakon-dtd-executor.git | Java 11, Gradle | N/A | `config.properties`, `dynamic-config.yaml` |
|DTD tasks | https://github.com/moravianlibrary/anakon-dtd-definitions.git | Java 11, Gradle | N/A | `<process>.config` |
| Importer | https://github.com/moravianlibrary/anakon-data-pipeline.git | Java 21, Gradle | N/A (CLI)
| Database | N/A (Docker) | PostgreSQL 14 | 5432 | `docker-compose.yml` |
| ElasticSearch | N/A (Docker) | ElasticSearch 8.x | 9200 | `docker-compose.yml` |
| Kibana | N/A (Docker) | Kibana 8.x | 5601 | `docker-compose.yml` |

# 3. Prerequisites

Before beginning the setup, ensure the host machine has the following installed:

- **Git** (for cloning repositories)
- **Docker & Docker Compose** (for easily running databases)
- **Node.js & npm** (v14+ recommended, for Backend and Frontend)
- **Java Development Kit (JDK)** (v11 for dtd-executor, v21 for data-importer)
- **Gradle** (v8.13+ to build the java projects)

# 4. Step-by-Step Local Setup Guide

> **Important**: Setup must follow the dependency order. Databases must be running before APIs can connect to them, and the API must be running before the Frontend can function.

## Step 1: Infrastructure (Databases)

The easiest way to run PostgreSQL, ElasticSearch, and Kibana locally is via Docker.

1. Create a `docker-compose.yml` file in your root workspace:

```yml
services:
  postgres:
    image: postgres:14
    environment:
      POSTGRES_USER: anakon_user
      POSTGRES_PASSWORD: anakon_password
      POSTGRES_DB: anakon_db
    ports:
      - "5432:5432"
    volumes:
      - ./database/init:/docker-entrypoint-initdb.d:ro

  elasticsearch:
    image: elasticsearch:8.8.0
    environment:
      - ELASTIC_PASSWORD=CHANGE_ME
      - discovery.type=single-node
      - xpack.security.enabled=false
    ports:
      - 9200:9200

  es-init:
    image: curlimages/curl:8.5.0
    depends_on:
      elasticsearch:
        condition: service_healthy
    volumes:
      - ./index-settings.json:/opt/index-settings.json:ro
    command: >
      sh -c 'curl -X PUT "http://elasticsearch:9200/anakon_test"
      -H "Content-Type: application/json"
      --data-binary @/opt/index-settings.json'

  kibana:
    image: kibana:8.8.0
    environment:
      - ELASTICSEARCH_HOSTS=http://elasticsearch:9200
    ports:
      - 5601:5601
```

Notes:
- The database init script or database dump should be placed under `./database/init`
- The `./index-settings.json` contains the settings for the ElasticSearch's index for Marc data. Full file can be found in the [Importer repository](https://github.com/moravianlibrary/anakon-data-pipeline.git).

2. Start the infrastructure:

```bash
docker-compose up -d
```

## Step 2: Importer

The Importer is required to initially populate the database so the other services have data to work with.

1. Clone the repository:

```bash
git clone https://github.com/moravianlibrary/anakon-data-pipeline.git
cd anakon-data-pipeline
```

2. Configuration: 

Copy and modify the `src/main/resources/config.properties`. Set the elasticsearch url, port and credentials

3. Build and Run:

```bash
$ ./gradlew clean build

$ ./run.sh --help
Usage: anakon-data-importer [-hV] [COMMAND]
Tool for managing, splitting, and indexing Marc21 files.
  -h, --help      Show this help message and exit.
  -V, --version   Print version information and exit.
Commands:
  split      Split an M21 file (XML or binary) into smaller chunks.
  index      Index records into ElasticSearch
    aleph    Index Marc21 from Aleph database.
    local    Index M21 files or directories (XML or binary).
    delete   Delete M21 records from Elastic using file or directories.
  download   Download a M21 change files from remote server.
    aleph    Download form Aleph server.
    mzk      Download from MZK server.

# Example usage
$ ./run.sh -p mzk01 index local --input ./data/file.iso --config <config_path>
```

## Step 3: Executor

The Executor handles any asynchronous tasks queued in the Postgres database.

1. Clone the repository:

```bash
git clone https://github.com/moravianlibrary/anakon-dtd-executor.git
cd anakon-dtd-executor
git checkout dev
```

2. Configuration:

Copy and modify the `config-sample.properties` and `dynamic-config-sample.yaml`. Set the elasticsearch url, port and credentials, process jars, etc.

3. Install DTD into the process directory

As an example clone https://github.com/moravianlibrary/anakon-dtd-definitions.git and compile it with `./gradlew clean build` and place the .jar there. 

> To add a new Process, use the `UndefinedProcess` as a template. Remember to update the executor's `dynamic-config.yaml`

4. Build and Run:

```bash
./gradlew clean build
java -jar build/libs/anakon-dtd-executor-VERSION.jar --config_file <path_to_config_file>
```

## Step 4: Backend (REST API)

The Backend Node.js app connects the data layers to the frontend.

1. Clone the repository:

```bash
git clone https://github.com/moravianlibrary/anakon-backend.git
cd anakon-backend
git checkout dev
```

2. Configuration:

Copy and modify the `src/config/config-sample.ts`. Set the elasticsearch and database url, port and credentials.

3. Build and Run:

```bash
npm install
npm run dev
```

## Step 5: Frontend

Finally, run the Angular frontend, pointing it to your newly running local Backend API.

1. Clone the repository:

```bash
git clone https://github.com/moravianlibrary/anakon-frontend.git
cd anakon-frontend
git checkout dev
```

2. Configuration:

Copy and modify the `src/environments/environment.ts`. Set the backend url.

3. Build and Run:

```bash
npm install
npm start
```
