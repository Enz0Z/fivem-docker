# fivem-docker

[![update](https://github.com/Enz0Z/fivem-docker/actions/workflows/update.yml/badge.svg)](https://github.com/Enz0Z/fivem-docker/actions/workflows/update.yml)

Docker image for a FiveM (FXServer) dedicated server, based on [spritsail/fivem](https://github.com/spritsail/fivem).
Two editions are published from the same Dockerfile, each as its own image:

| Edition | Image | Tags | Upstream |
|---|---|---|---|
| FiveM (legacy GTA V) | `ghcr.io/enz0z/fivem-docker/legacy` | `latest`, `<build>` (e.g. `38435`) | `recommended` build from the [artifact feed](https://changelogs-live.fivem.net/api/changelog/versions/linux/server) |
| FiveM for GTAV Enhanced | `ghcr.io/enz0z/fivem-docker/enhanced` | `latest`, `<build>` (e.g. `177`) | current build on the [Server Download](https://docs.fivem.net/docs/server-download/) page (`cfx-server_linux_x64.tar.xz`) |

A GitHub Actions workflow checks both upstreams and `cfx-server-data` **every day**. Each change gets its own commit
(e.g. `build: bump legacy 38317 -> 38435`) and only the affected images are rebuilt and pushed.

> **Migrating:** `ghcr.io/enz0z/fivem-docker` (tags `latest`, `legacy`, `enhanced`, `legacy-<build>`, `enhanced-<build>`)
> is no longer updated. Switch to `ghcr.io/enz0z/fivem-docker/legacy` or `ghcr.io/enz0z/fivem-docker/enhanced`.
> Its `enhanced` and `enhanced-177` tags are broken (`manifest unknown`).

## Usage

```sh
# Pick one edition: legacy, or enhanced (which also needs the seccomp option below)
docker run -d \
  --name fivem \
  --restart=on-failure \
  -e LICENSE_KEY=<your-license-here> \
  -p 30120:30120 \
  -p 30120:30120/udp \
  -v /volumes/fivem:/config \
  -ti \
  ghcr.io/enz0z/fivem-docker/legacy
```

`-ti` is required or the container crashes on startup. A `docker-compose.yml` is provided too.
Both editions use the same volumes, ports and variables; see
[What's Changed in FiveM for GTAV Enhanced](https://docs.fivem.net/docs/developers/legacy-vs-enhanced/) for convar differences.

On first run the default `cfx-server-data` resources and `server.cfg` are copied into `/config`; stop the container and edit them there.

### Enhanced: seccomp

The `enhanced` image must run with `--security-opt seccomp=unconfined`. Docker's default seccomp profile blocks the
`io_uring_*` syscalls, and the Enhanced server (Node 26 inside `cfx-server`) hangs silently at boot without them; txAdmin
never gets past `txAdmin says: *` ([citizenfx/rfc#50](https://github.com/citizenfx/rfc/discussions/50)). The bundled Node
ignores `UV_USE_IO_URING=0`, so this cannot be fixed inside the image.

> **Warning:** `seccomp=unconfined` disables *all* syscall filtering for the container, not just io_uring. The container
> still runs as an unprivileged process with the default capability set, but a compromised server has a larger kernel
> attack surface than with the default profile. If you want to keep filtering, use Docker's
> [default profile](https://github.com/moby/profiles/blob/main/seccomp/default.json) with `io_uring_setup`,
> `io_uring_enter` and `io_uring_register` added to the allow list and pass it with `--security-opt seccomp=<file>`.

### txAdmin

Set `NO_DEFAULT_CONFIG=1`, expose port `40120` and mount `/txData` to persist its data. Do not set `LICENSE_KEY` in that mode, configure it in the txAdmin UI.

### Environment variables

- `LICENSE_KEY` - required, get one at https://keymaster.fivem.net
- `RCON_PASSWORD` - RCON password. Random 16 chars if unset. Only used when generating the default config.
- `NO_DEFAULT_CONFIG` - disable `+exec /config/server.cfg`. Required for txAdmin.
- `NO_LICENSE_KEY` - do not pass the license key via environment (useful if it lives in `server.cfg`).
- `NO_ONESYNC` - do not enable OneSync in the default args.

## Manual update / local build

```sh
./update.sh && ./commit.sh && git push   # one commit per change, same messages as CI
docker build $(sed 's/^/--build-arg /' enhanced.env) -t fivem-enhanced .   # or legacy.env
```

## Credits

The Dockerfile, entrypoint and default `server.cfg` come from [spritsail/fivem](https://github.com/spritsail/fivem),
written and maintained by the [Spritsail](https://github.com/spritsail) team (Joe Groocock, Adam Dodman and contributors).
This repo only adds the daily auto-update workflow on top of their work. All credit for the image itself goes to them.
