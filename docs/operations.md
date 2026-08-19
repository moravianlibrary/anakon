# Operations

## Volumes

All named volumes hold state that must survive a redeploy:

| Volume | Contents |
|---|---|
| `postgres_data` | Application database |
| `elasticsearch_data` | The MARC 21 index |
| `dtd_runs` | Process logs and CSV exports |
| `caddy_data`, `caddy_config` | TLS certificates and Caddy state |

`docker compose down -v` **deletes** all of them. On the VPS that means losing the database, the index, every process output, and the issued certificates.

## Re-initializing Elasticsearch

`es-init` re-issues its create calls on every start, Elasticsearch rejects the duplicates, so re-running it is harmless.

```bash
docker compose up es-init
docker compose logs es-init
```

It creates the index from `elasticsearch/index-settings.json` and three users:

| User | Role | Used by |
|---|---|---|
| `anakon-rw` | `index_writer` (create, write, read) | currently unused |
| `anakon-read` | `viewer` | currently unused |
| `anakon-kibana` | `kibana_admin` | Kibana |

`es-init` only **creates** users. Changing an existing user's password has to go through the Elasticsearch security API - re-running `es-init` will not update it:

```bash
curl -X POST "https://es.anakon.cz/_security/user/<user>/_password" \
  -u "elastic:<password>" \
  -H "Content-Type: application/json" \
  -d '{"password":"<new password>"}'
```

Remember to update every file that holds the old value - the table in the README's deployment section lists them.

## The database seed

`database/anakon-test.sql` is mounted into `/docker-entrypoint-initdb.d/`, so PostgreSQL applies it **only when `postgres_data` is empty**. Editing the file has no effect on an existing deployment.

It creates `dtd`, `dtd_kill_request`, `user_account`, and `user_query`. Apply changes to a running deployment with `psql`:

```bash
docker compose exec database psql -U anakon -d anakon
```

## Inspecting process runs

The executor writes each run into the `dtd_runs` volume under a directory named after the job UUID, containing the run log and `export.csv`. The backend mounts the same volume and serves those files to the frontend.

```bash
docker compose exec executor ls -R /data/runs      # executor's view
docker compose exec backend  ls -R /data/dtd/runs  # backend's view — same files
docker compose logs executor | tail -50
```

If a run completes but the UI cannot offer a download, check that both mounts are present in `docker-compose.yml` - that shared volume is the only link between the two.

## Deploying a new application version

```bash
docker load -i anakon-backend-1.4.1.tar     # load the new image
# bump the tag in docker-compose.yml
docker compose up -d backend                # recreate just that service
```

Only `trinera/anakon-*` images need to be provided. The rest come from Docker Hub:

```bash
docker compose pull && docker compose up -d
```

## Compose parameters worth knowing



| Where | Parameter | Why |
|---|---|---|
| `elasticsearch` | `mem_limit: 36G` | Sized for the production VPS. The JVM heap inside it is 8 GB (`ES_JAVA_OPTS` in `elasticsearch/.env`) - lower both together on a smaller host. |
| `elasticsearch` | `ulimits.memlock: -1` | Required by `bootstrap.memory_lock=true`; removing it stops Elasticsearch from starting. |
| `ofelia` | `/var/run/docker.sock:ro` | Ofelia triggers jobs through the Docker API. Read-only access is sufficient. |
| `importer`, `ofelia` | `TZ: Europe/Prague` | Defines what the scheduled times actually mean. |
| `backend`, `executor` | `dtd_runs` volume | Both mounts are mandatory - see [Inspecting process runs](#inspecting-process-runs). |
| `backend`, `executor` | `dynamic-config.yaml` mount | Both must read the same file, or the UI offers processes the executor cannot run. |
