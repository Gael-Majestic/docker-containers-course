# 01 · Containers are processes

**Goal:** see that a container is not a small virtual machine but an ordinary Linux process, with
two kernel features doing the work: **namespaces** decide what the process can *see*, and
**cgroups** decide how much it can *use*.

Run the checks: `bash modules/01-containers-are-processes/check.sh`

## Namespaces: what a process can see

When Docker starts a container, the kernel gives the new process its own set of namespaces
(`namespaces(7)`):

| Namespace | Isolates | Seen in the check |
|---|---|---|
| PID | process IDs | the container's first process is PID 1, and host processes are invisible |
| UTS | hostname | `--hostname lesson-01` changes the hostname only inside |
| mount | filesystem tree | the container sees the image's files, not the host's |
| network | interfaces, routes, ports | each container has its own `eth0` and `localhost` (module 04) |
| IPC, user, cgroup | shared memory, user IDs, cgroup view | |

Nothing is emulated. `docker inspect -f '{{.State.Pid}}'` gives the process's ID **on the host**,
and on a Linux host you can find it in `/proc` like any other process.

## cgroups: what a process can use

Control groups (cgroup v2 on current systems) limit resources. Docker's flags are written to files
that the kernel enforces:

```bash
docker run --rm --memory 32m --cpus 0.5 alpine cat /sys/fs/cgroup/memory.max /sys/fs/cgroup/cpu.max
# 33554432          <- 32 MiB in bytes
# 50000 100000      <- 50 ms of CPU time in every 100 ms period = half a CPU
```

When a process exceeds `memory.max`, the kernel's OOM killer ends it with `SIGKILL`. Docker records
`OOMKilled: true` and the exit code is **137** (128 + signal 9). Seeing 137 in production almost always
means "raise the memory limit or fix the memory use".

The limit counts memory the process actually *uses*, not memory it asks for. Linux overcommits:
`bytearray(100 * 1024 * 1024)` in Python requests zero-filled memory, which the kernel maps lazily,
so it does not count until it is written. The check therefore builds `b'x' * 100 MiB`, which writes
every byte. (The first version of this check made exactly that mistake and was never killed.)

`--memory-swap` equal to `--memory` turns off swap for the container; otherwise Docker allows the
same amount again as swap, and the process slows down before it is killed.

## Try it yourself

1. Run `docker run --rm -it alpine sh` and compare `ps` inside with `ps -ef` on the host.
2. Start a container with `--pid host`. What can it see now, and why is that dangerous?
3. Find your container's cgroup on the host under `/sys/fs/cgroup/system.slice/docker-<id>.scope/`.

## Official references

- Linux manual: [namespaces(7)](https://man7.org/linux/man-pages/man7/namespaces.7.html),
  [cgroups(7)](https://man7.org/linux/man-pages/man7/cgroups.7.html)
- Linux kernel documentation, [Control Group v2](https://docs.kernel.org/admin-guide/cgroup-v2.html)
- Docker documentation: [Docker overview](https://docs.docker.com/get-started/docker-overview/),
  [resource constraints](https://docs.docker.com/engine/containers/resource_constraints/)
