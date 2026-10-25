# 06 · Storage

**Goal:** know where a container's data lives, and choose between the writable layer, volumes, bind
mounts and tmpfs.

Run the checks: `bash modules/06-storage/check.sh`

## The writable layer is temporary

Every container gets a thin writable layer on top of the image (module 03). Files written there
(`docker diff` lists them) disappear when the container is removed, and a new container from the same
image starts clean. That is a feature: containers should be disposable. Data that must survive goes
somewhere else.

## Three kinds of mounts

| Type | Lives in | Use for | Watch out for |
|---|---|---|---|
| **Named volume** `-v data:/data` | Docker-managed storage on the host | databases, uploads: anything that must persist | back it up; `docker volume rm` deletes it |
| **Bind mount** `-v /host/dir:/work` | a path you choose on the host | source code in development, config files | host paths and file ownership differ between machines; add `:ro` when the container only reads |
| **tmpfs** `--tmpfs /scratch` | host memory | temporary and sensitive files | gone on stop; counts against memory |

The check proves each row: the volume's file is read by a second container, the bind mount is visible
from both sides (and refuses writes with `:ro`), and the tmpfs shows up as a `tmpfs` filesystem.

Files created in a bind mount by a container running as root are owned by root on the host. Running
the container with your own UID (`--user "$(id -u):$(id -g)"`) avoids that.

## Try it yourself

1. Back up a volume: `docker run --rm -v data:/data -v "$PWD":/backup alpine tar czf /backup/data.tgz -C /data .`
2. Combine `--read-only` (module 04) with a volume and a tmpfs: what can the container still write?

## Official references

- Docker: [storage overview](https://docs.docker.com/engine/storage/),
  [volumes](https://docs.docker.com/engine/storage/volumes/),
  [bind mounts](https://docs.docker.com/engine/storage/bind-mounts/),
  [tmpfs mounts](https://docs.docker.com/engine/storage/tmpfs/)
