# Scheduled imports

Imports are triggered by [Ofelia](https://github.com/mcuadros/ofelia), a Docker-native job scheduler, rather than by cron on the host.

| Job | Schedule | Script | What it does |
|---|---|---|---|
| `weekly-sync` | Mondays 01:00 | `scripts/weekly-sync.sh` | Full re-index of every base in `FULL_PROFILES`, using `run remote` |
| `daily-update` | Daily 09:00 | `scripts/daily-update.sh` | Incremental `run remote` for `UPDATE_PROFILES`, then `run remote aleph` (OAI-PMH harvest) for `ALEPH_PROFILES` |

Both the `importer` and `ofelia` containers run with `TZ=Europe/Prague`, so those are local Prague times.

## How this differs from cron

Ofelia reads `ofelia/config.ini` and mounts the Docker socket read-only. Instead of running commands itself, it `docker exec`s them inside another running container:

```ini
[job-exec "daily-update"]
schedule = 0 0 9 * * *
container = anakon-importer-1
command = bash /app/scripts/daily-update.sh
```

Three differences that matter:

1. **The schedule has six fields, not five** - `seconds minutes hours day-of-month month day-of-week`. `0 0 9 * * *` is 09:00:00 daily. Descriptors such as `@every 6h` also work.
2. **`container` must match the real container name.** Check it with `docker compose ps --format '{{.Name}}'`. The name derives from the Compose project name, which derives from the directory name - so renaming the checkout breaks the jobs silently.
3. **Ofelia does not reload its config.** Run `docker compose restart ofelia` after editing.

## Which library bases run

The profile sets are environment variables on the `importer` service in `docker-compose.yml`, not in an `.env` file:

| Variable | Used by | Value |
|---|---|---|
| `FULL_PROFILES` | `weekly-sync.sh` | `mzk01 czt01 mzk03 adr anl aut cnb nak nkc sbp01 sck skc vut` |
| `UPDATE_PROFILES` | `daily-update.sh` (`run remote`) | `czt01 mzk01 mzk03 sbp01` |
| `ALEPH_PROFILES` | `daily-update.sh` (`run remote aleph`) | `anl aut cnb nkc skc` |

Each name needs a matching `importer/profiles/full/<name>.prof` or `importer/profiles/update/<name>.prof`.

A `.prof` file is a picocli **argument file** expanded in place via `@profiles/…`. It holds only the library-specific options — `--library`, `--base`, `--url`, `--file`, and optionally `--delete-file`, `--date`, `--control-fields`. `--config` and `--output` stay in the scripts, since they describe the environment rather than the library.

- **MZK bases** (`mzk01`, `mzk03`, `czt01`, `sbp01`) publish dated `tar.gz` exports and use `run remote` for both full and incremental runs.
- **NKP / open-data bases** use gzipped MarcXML dumps for full syncs, and OAI-PMH harvesting for updates (`run remote aleph`, where `--base` doubles as the OAI set id and must match a set the server actually publishes).

## Running an import by hand

```bash
docker exec -it anakon-importer-1 bash
cd /app
./scripts/weekly-sync.sh        # or ./scripts/daily-update.sh
```

Logs land in `/app/logs/{info,warn,debug}.log` inside the container and are mirrored to `docker compose logs importer`.

## Inspecting what an import did

A `run` **deletes its intermediate files as it progresses** — including the source MARC file - to keep disk usage down. **That is intentional**. It means you cannot examine the intermediates after the fact.

To inspect them, reproduce the run stage by stage with the single-stage commands, which delete nothing:

```bash
java -jar ./anakon-data-pipeline.jar --help
```

`download`, `split`, `process`, `index`, and `delete` each take `--input` and keep their outputs on disk. `--help` works at every subcommand level (`run --help`, `run remote aleph --help`).
