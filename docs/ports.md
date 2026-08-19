# Ports

## In this stack

Only Caddy publishes ports that need to be reachable from outside. Everything else is either internal to the Compose network or bound for convenience on the VPS itself.

| Component | Host port | Inside the network | Notes |
|---|---|---|---|
| Caddy | **80**, **443** | `caddy:80` | The only ports that must be open in the firewall |
| Frontend | — | `frontend:80` | Normally reached through Caddy |
| Backend | — | `backend:3000` | Public access goes through Caddy. Health check: `GET /api/v3` |
| Elasticsearch | — | `elasticsearch:9200` | Normally reached through Caddy, not by a port mapping |
| PostgreSQL | — | `database:5432` | Never exposed to the host |
| Kibana | 5601 | `kibana:5601` | Not proxied - VPS-local or over an SSH tunnel |
| Executor | — | — | No listening port; outbound connections only |
| Importer | — | — | No listening port; a CLI run to completion |
| Ofelia | — | — | No listening port; needs the Docker socket |
| es-init | — | — | One-shot container, exits after running |


## In local development

| Component | Port | Started by |
|---|---|---|
| Frontend | **4200** | `npm start` (`ng serve`) |
| Backend | **3000** | `npm run dev` |
| Elasticsearch | 9200 | Docker |
| PostgreSQL | 5432 | Docker |
| Kibana | 5601 | Docker |
| Executor | — | `./gradlew run --args="--config_file <path>"` |
| Importer | — | `java -jar anakon-data-pipeline-2.0.jar …` |

This repository's Compose file publishes **neither** PostgreSQL nor Elasticsearch, so add a `ports:` mapping (`5432:5432`, `9200:9200`) before pointing local processes at them:

```bash
docker compose up -d database elasticsearch es-init
```


