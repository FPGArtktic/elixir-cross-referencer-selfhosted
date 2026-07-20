# Elixir Cross Referencer — Docker

Docker image for the [Elixir Cross Referencer](https://github.com/bootlin/elixir)
(source code browser, e.g. https://elixir.bootlin.com). It indexes every git
**tag** of a C/C++ project and serves a fast, cross-referenced source browser.

## Layout

```
Dockerfile           # builds the image (clones Elixir sources from GitHub)
docker-compose.yml   # runs the web service + daily re-indexer
indexer.sh           # daily re-index loop used by the `indexer` service
projects/            # host data: repos and indexes live here (persistent)
```

The stack has two services:

| Service   | Role                                                            |
|-----------|----------------------------------------------------------------|
| `elixir`  | Apache + mod_wsgi web UI/API on port **8080**                   |
| `indexer` | Refreshes every already-indexed project **daily at 22:00**     |

Both share the `./projects` directory, mounted at `/srv/elixir-data`.

---

# For DevOps

## Requirements

- Docker + Docker Compose.
- Internet access **at build time** (pulls Debian packages, ctags, berkeleydb,
  and the Elixir sources).
- Disk: indexes grow with the repositories you add (the Linux kernel alone is
  ~10+ GB). **SSD strongly recommended** — Elixir hits git repos heavily.

## Build (online)

```bash
docker compose build
```

Pin a specific Elixir version instead of `master`:

```bash
docker compose build --build-arg ELIXIR_REF=v3.0
```

## Run

```bash
docker compose up -d
```

Web UI: http://localhost:8080/ (change the published port in `docker-compose.yml`).
Nothing is served until at least one project is indexed (below).

## Add and index a repository

Pass a project name and a repo URL — clone, tag fetch and indexing happen
automatically and land in `projects/<name>/` on the host:

```bash
docker compose exec elixir index /srv/elixir-data musl https://git.musl-libc.org/git/musl
```

When done: http://localhost:8080/musl/latest/source

You can also drop a **bare** clone into `projects/<name>/repo` yourself and index
without a URL:

```bash
git clone --bare https://github.com/aws/amazon-freertos.git projects/freertos/repo
docker compose exec elixir index /srv/elixir-data freertos
```

> Elixir only indexes git **tags** — a repo without tags shows no versions.

> ⚠️ Avoid `index /srv/elixir-data --all`: in this tool `--all` also **seeds and
> downloads every built-in project** (linux, llvm, qemu, glibc, ...) — tens of GB
> and many hours.

## Scheduled re-indexing

The `indexer` service refreshes the projects **already present** in `projects/`
(those with a built index) **every day at 22:00** — it fetches new tags and
rebuilds each index. Logic lives in `indexer.sh`.

- Timezone: the schedule uses the container's local time. Set `TZ`
  (default `Europe/Warsaw`): `TZ=Europe/Berlin docker compose up -d`.
- Change the time: edit `22:00` in `indexer.sh`, then
  `docker compose up -d --force-recreate indexer`.
- It never runs `--all`, so it will not download the whole catalog.

Trigger a refresh immediately:

```bash
docker compose exec elixir index /srv/elixir-data musl
```

Disable automatic re-indexing — run only the web service:

```bash
docker compose up -d elixir
```

## Operations

```bash
docker compose ps                     # status
docker compose logs -f elixir         # web/access logs
docker compose logs -f indexer        # re-index schedule + runs
docker compose down                   # stop (data in projects/ is kept)
```

- **Persistence:** everything is in the host `projects/` volume; removing the
  containers does not touch the indexes.
- **Backup:** back up the `projects/` directory.

---

# For developers

## What it is

Elixir Cross Referencer (Bootlin) — a Python/WSGI app that indexes C/C++ source
across releases with a minimal footprint. It uses **Git** as the file store,
**Berkeley DB** for cross-reference data, and **universal-ctags** for tags.
Upstream: https://github.com/bootlin/elixir (AGPLv3).

## How the image is built

The `Dockerfile` is multi-stage and **online**:

1. Build stage compiles `universal-ctags` (v6.1.0) and a `berkeleydb` wheel.
2. Runtime stage `git clone`s the Elixir sources into `/usr/local/elixir`,
   creates a venv, installs `requirements.txt`, and runs under Apache + mod_wsgi.

The source revision is controlled by build args (defaults in `Dockerfile`):

```bash
docker compose build \
  --build-arg ELIXIR_REPO=https://github.com/bootlin/elixir.git \
  --build-arg ELIXIR_REF=master
```

## Architecture (upstream)

- `script.sh` — shell layer over Git and Unix tools.
- `update.py` — builds/updates the Berkeley DB indexes.
- `web.py` (`wsgi.py`) — WSGI web UI + REST API.
- `projects/<name>.sh` — per-project rules (tag filtering, version menu).

Data layout per project: `/srv/elixir-data/<name>/{repo,data}` — a bare git repo
and its index database.

## REST API

```bash
curl "http://localhost:8080/api/ident/musl/malloc?version=latest&family=C"
```

Returns JSON with `definitions` and `references` for the identifier.

## Live development against the source

Mount an Elixir source checkout over the image's copy to edit code without
rebuilding, then restart Apache in the container:

```bash
git clone https://github.com/bootlin/elixir.git ./elixir-src
# add to the `elixir` service in docker-compose.yml:
#   volumes:
#     - ./elixir-src:/usr/local/elixir
docker compose up -d
docker compose exec elixir apache2ctl restart
```

## Supporting a new project

Add a `projects/<name>.sh` in the Elixir sources (tag/version rules) — see the
existing files and the upstream README "Supporting a new project" section. The
`<name>` must match the directory you create under `/srv/elixir-data`.

---

## Author

Mateusz Okulanis
Email: FPGArtktic@outlook.com
