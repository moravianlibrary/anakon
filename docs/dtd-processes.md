# DTD processes

**DTD** - *dlouho trvající dotazy*, long-running queries. Each one searches Kramerius digital libraries and/or the Anakon index, analyses the results, and writes a CSV export that the user downloads from the web application.

The catalogue lives in `executor/dtd/dynamic-config.yaml`, which is mounted read-only into **both** the executor and the backend: the executor uses it to find and run processes, the backend to render them in the UI.

## Deployed processes

All from `anakon-dtd-processes-1.9.4.jar`, all producing `export.csv`:

| Type | What it checks |
|---|---|
| `works_by_author` | Lists an author's works from Kramerius, matches them against Anakon records, and reports the variants of how the author is entered in the data |
| `detect-volumes-with-low-issue-count` | Periodical volumes with fewer than N issues in a timeframe - empty or incomplete volumes |
| `marc_coordinates_consistency_check` | Consistency of the MARC fields related to coordinates |
| `non_sorted_article_prefix_check` | The non-sorting-character indicator in titles, per language |

## Executor tuning

`executor_config`, at the top of the same file:

| Key | Value | Meaning |
|---|---|---|
| `max_concurrent_processes` | 10 | Processes that may run at once on this executor |
| `polling_interval` | 5 | Seconds between checks for newly queued processes |
| `log_level` | `info` | One of `debug`, `info`, `warning`, `error`, `critical` |
| `min_supported_executor_version` | 6 | Executors below this finish their running processes, stop scheduling new ones, and exit - this is how an old executor is drained during a rolling update |

## Adding or updating a process

1. Put the new JAR in `executor/dtd/`.
2. Add an entry under `processes:` in `dynamic-config.yaml`:

```yaml
  - type: my_new_check
    jar_name: anakon-dtd-processes-1.9.4.jar     # must match the built artifact exactly
    class_name: cz.trinera.anakon.dtd_definitions.processes.MyNewCheckProcess
    name:
      cs: Název procesu
      en: Process name
    description:
      cs: Popis procesu.
      en: Process description.
    inputs:
      - name: dig_lib_base_code
        type: enum
        options: [ MZK01, MZK03 ]
        mandatory: true
        description:
          cs: Báze, podle které se filtruje
          en: Base to filter by
    outputs:
      - file: export.csv
        mime_type: text/csv
```

3. If the process needs credentials or its own settings, add `executor/dtd/<type>.config`:

| Key | Purpose |
|---|---|
| `anakon_base_url=http://backend:3000/api/v3` | Internal backend address - the process runs inside the Compose network, so this is *not* the public URL |
| `anakon_username=anakon.worker` | Service account; the row must exist in `user_account` in PostgreSQL |
| `anakon_password` | Its password |
| anything else | Process-specific values, e.g. `articles.eng` in `non_sorted_article_prefix_check.config` |

4. Restart both readers of the catalogue:

```bash
docker compose restart executor backend
```

## Why the catalogue is a contract

`dynamic-config.yaml` is the interface between three repositories: the frontend renders the declared `inputs`, the backend validates them and stores the result as JSON, and the executor passes that JSON to the process class. When a process's inputs change, this file has to change with it - and `jar_name` must track the version in the definitions repository's `build.gradle`.

Implementations and the `Process` interface they satisfy are documented in [anakon-dtd-executor](https://github.com/moravianlibrary/anakon-dtd-executor) and [anakon-dtd-definitions](https://github.com/moravianlibrary/anakon-dtd-definitions).
