# Elixir Cross Referencer

Docker image of the [Elixir Cross Referencer](https://github.com/bootlin/elixir)
(the source-code browser behind https://elixir.bootlin.com). It indexes every
git **tag** of a C/C++ project and serves a fast, cross-referenced source browser
and REST API.

## Tags

- `v1` — current release
- `latest` — latest build

## Quick start

```bash
mkdir -p projects

docker run -d --name elixir \
  -p 8080:80 \
  -v "$PWD/projects:/srv/elixir-data" \
  fpgartktic/elixir-cross-referencer:v1

# index a project (clone + tags + index happen automatically)
docker exec elixir index /srv/elixir-data musl https://git.musl-libc.org/git/musl
```

Then open **http://localhost:8080/musl/latest/source**

> Nothing is served until at least one project is indexed.
> Elixir only indexes git **tags** — a repo without tags shows no versions.

## What it does

- **Port 80** — Apache + mod_wsgi web UI and REST API (mapped to `8080` above).
- **Volume `/srv/elixir-data`** — persistent data. Each project lives in
  `<name>/repo` (bare git) and `<name>/data` (Berkeley DB index). Mount a host
  directory here so indexes survive container removal.

## Indexing more projects

```bash
# by name + URL
docker exec elixir index /srv/elixir-data busybox https://git.busybox.net/busybox

# or drop a bare clone into <data>/<name>/repo and index without a URL
docker exec elixir index /srv/elixir-data freertos
```

> ⚠️ Avoid `index /srv/elixir-data --all` — in this tool `--all` also **seeds and
> downloads every built-in project** (linux, llvm, qemu, glibc, ...): tens of GB
> and many hours.

## REST API

```bash
curl "http://localhost:8080/api/ident/musl/malloc?version=latest&family=C"
```

Returns JSON with `definitions` and `references` for the identifier.

## Keeping indexes fresh

Re-running `index /srv/elixir-data <name>` fetches new tags and rebuilds the
index. The companion `docker-compose.yml` adds an `indexer` service that does
this automatically every day at 22:00 for every already-indexed project.

## Build details

Multi-stage, built online: compiles `universal-ctags` and a `berkeleydb` wheel,
then clones the Elixir sources (overridable via the `ELIXIR_REPO` / `ELIXIR_REF`
build args, default `master`).

## Requirements

SSD storage strongly recommended (heavy git access). Disk grows with the
repositories you index (the Linux kernel alone is 10+ GB).

## Credits & license

Based on [bootlin/elixir](https://github.com/bootlin/elixir), licensed **AGPLv3**.

---

**Maintainer:** Mateusz Okulanis · FPGArtktic@outlook.com
