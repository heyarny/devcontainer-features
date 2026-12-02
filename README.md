# Codex Dev Container Features

This repository contains an example devcontainer setup for running Codex in a
container, Dev Container Features for installing Codex and optional Linux
sandbox support, and an experimental Feature for simple local SSH access.

The `codex` feature installs the standalone OpenAI Codex CLI globally without
Node.js or npm. The `codex-node` feature installs Node.js, npm, and the npm-based
OpenAI Codex CLI. Both support folder linking: selected folders under
`$CODEX_HOME` can be symlinked to project-local folders after the workspace
mount is available. Active and archived sessions can persist together in the
project host workspace.

## Features

- `codex`: installs the standalone Codex CLI globally at `/usr/local/bin/codex`
  and provides `/usr/local/share/codex/update.sh` for manual updates
  inside an existing container.
- `codex-node`: installs Node.js 24, npm 11.15.0, and `@openai/codex`.
- `agent-sandbox`: installs `bubblewrap` on apt- and apk-based images
  for Linux agent sandboxes.
- `just-sshd`: configures SSH for one non-root user without requiring a client
  password or key.
- Both Codex Features support apt-based and Alpine-based Microsoft Dev
  Container base images.
- `codex` supports `version`, `installDir`, `standaloneHome`, `linkFolders`,
  `systemConfigSource`, and `configSyncSource`.
- `codex-node` supports `codexVersion`, `nodeVersion`, `npmVersion`,
  `codexLinkFolders`, `systemConfigSource`, and `configSyncSource`.
- Runs folder linking at startup and supervises one foreground config sync
  watcher when `configSyncSource` is configured.

## Example Usage

Install standalone Codex and link workspace-backed state folders:

```jsonc
{
  "features": {
    "ghcr.io/heyarny/devcontainer-features/codex:3.1.0": {
      "version": "latest",
      "linkFolders": "sessions=${containerWorkspaceFolder}/.codex/sessions,archived_sessions=${containerWorkspaceFolder}/.codex/archived_sessions"
    }
  }
}
```

Install npm-based Codex with Node.js and workspace-backed state folders:

```jsonc
{
  "features": {
    "ghcr.io/heyarny/devcontainer-features/codex-node:2.4.0": {
      "codexVersion": "latest",
      "codexLinkFolders": "sessions=${containerWorkspaceFolder}/.codex/sessions,archived_sessions=${containerWorkspaceFolder}/.codex/archived_sessions"
    }
  }
}
```

Add `agent-sandbox` alongside either Codex Feature to install `bubblewrap`:

```jsonc
{
  "image": "mcr.microsoft.com/devcontainers/base:noble",
  // Uncomment only if Docker blocks bwrap from creating user namespaces.
  // "runArgs": ["--security-opt=seccomp=unconfined"],
  "features": {
    "ghcr.io/heyarny/devcontainer-features/codex:3.1.0": {},
    "ghcr.io/heyarny/devcontainer-features/agent-sandbox:1": {}
  }
}
```

The `agent-sandbox` Feature installs `bubblewrap`; container runtime permissions
come from `devcontainer.json` and the host. If Docker's default seccomp profile
blocks user namespaces, enable the commented `runArgs` line. It disables Docker's
seccomp filter for the entire container; host user namespace and AppArmor
policies can still prevent `bwrap` from starting. See the
[Feature details](devcontainer-features/src/agent-sandbox/README.md) and
[OpenAI's sandbox documentation](https://learn.chatgpt.com/docs/sandboxing#prerequisites).

Run SSH for the Dev Container user without a client password or key:

```jsonc
{
  "remoteUser": "vscode",
  "features": {
    "ghcr.io/heyarny/devcontainer-features/just-sshd:1": {}
  }
}
```

`just-sshd` is intended only for local containers. Anyone who can invoke its SSH
proxy can log in as the configured user. The repository example publishes no
port and restricts the background SSH listener to container loopback.

The folder-link options in the Codex examples create links like:

```text
/home/vscode/.codex/sessions -> /workspace/.codex/sessions
/home/vscode/.codex/archived_sessions -> /workspace/.codex/archived_sessions
```

Use comma-separated strings for folder-link options. Some Dev Container clients
serialize arrays differently. Keep both session directories on the same mount
so Codex can move sessions between them when archiving or unarchiving.

When the container starts, each feature runs folder linking as the remote user.
When `configSyncSource` is configured, the entrypoint starts one foreground
config-sync watcher as that user and waits up to 15 seconds for its initial
reconciliation check before continuing container startup. A missing source is a
valid initial state: startup continues while the watcher waits for the file. If
an invalid or unreadable source prevents initialization for 15 seconds, startup
continues while the supervisor retries. In either case, the source is not
guaranteed to be applied before Codex starts. Once initialized, the same watcher
keeps running so its synchronization baseline is preserved. The entrypoint
restarts it only after it exits, including in clients that do not reliably
re-run devcontainer lifecycle hooks; it does not launch concurrent periodic sync
jobs. Before startup, make the source resolve to a regular file that the remote
user can read and write. If a live config already exists, leave the source empty
or make its content match to avoid an initial conflict.

## Standalone `codex` Options

| Option | Default | Description |
| --- | --- | --- |
| `version` | `latest` | Codex CLI release version to install. Use `latest` to resolve the newest release at build time. The minimum supported release is `0.146.1`. |
| `installDir` | `/usr/local/bin` | Directory where the global `codex` command symlink is installed. |
| `standaloneHome` | `/usr/local/share/codex` | Directory where standalone Codex release payloads are stored. |
| `linkFolders` | empty | Optional folder mappings. Target paths must resolve to absolute container paths. Omit this option when no folder links are needed. |
| `systemConfigSource` | empty | Optional absolute container path to a trusted system config file visible at runtime. The feature creates `/etc/codex/config.toml` as a symlink during the image build. Codex loads it regardless of project trust. |
| `configSyncSource` | empty | Optional absolute container path to a mounted `config.toml` file to sync bidirectionally with `$CODEX_HOME/config.toml`. Copy transactions use an advisory lock on the mounted source. Startup waits up to 15 seconds for the initial sync check, then continues while synchronization waits or retries as needed. Omit this option to disable config syncing. |

The standalone `codex` feature vendors the official installer served from
`https://github.com/openai/codex/releases/latest/download/install.sh`. The
installer resolves and verifies release metadata and assets through
`releases.openai.com` by default, with a verified GitHub Releases fallback. The
feature rejects pinned releases older than `0.146.1` before running the
installer.

Containers built with the standalone feature include the same installer as
`/usr/local/share/codex/update.sh`. To update or reinstall Codex inside an
existing container, run:

```bash
sudo /usr/local/share/codex/update.sh
```

Pass `--release VERSION` to install a specific Codex release (`0.146.1` or
newer). The wrapper uses the `installDir` and `standaloneHome` values recorded
when the feature was installed, unless `CODEX_INSTALL_DIR` or `CODEX_HOME` are
set explicitly.

## npm-based `codex-node` Options

| Option | Default | Description |
| --- | --- | --- |
| `codexVersion` | `latest` | Version or npm dist-tag of `@openai/codex` to install. |
| `nodeVersion` | `24` | Node.js version or nvm alias to install. |
| `npmVersion` | `11.15.0` | npm version or dist-tag to install. Use `bundled` or `none` to keep the npm version included with Node.js. |
| `codexLinkFolders` | empty | Optional folder mappings. Target paths must resolve to absolute container paths. Omit this option when no folder links are needed. |
| `systemConfigSource` | empty | Optional absolute container path to a trusted system config file visible at runtime. The feature creates `/etc/codex/config.toml` as a symlink during the image build. Codex loads it regardless of project trust. |
| `configSyncSource` | empty | Optional absolute container path to a mounted `config.toml` file to sync bidirectionally with `$CODEX_HOME/config.toml`. Copy transactions use an advisory lock on the mounted source. Startup waits up to 15 seconds for the initial sync check, then continues while synchronization waits or retries as needed. Omit this option to disable config syncing. |

On apt-based images, `nodeVersion` is installed with nvm and can be a semver
version or nvm alias. On Alpine images, Node.js and npm are installed with
`apk`; the requested `nodeVersion` must match the major version available from
the Alpine package repository.

Each folder-link entry uses `name=target`. The `name` is created under
`$CODEX_HOME`; `target` must resolve to an absolute container path.

## Optional SSH Host Alias on macOS

The example dev container uses `just-sshd:1`. A macOS host helper at
`.devcontainer/devcontainer-ssh.sh` creates a portless SSH alias whose
`ProxyCommand` transports SSH through `docker exec`. Registration is
deliberately opt-in: it is not an `initializeCommand` and therefore does not run
during container creation.

Each developer can opt in by running the host helper once from a macOS terminal
in the repository root:

```bash
.devcontainer/register-ssh-proxy.sh
```

SSH agent forwarding is disabled explicitly by default. To make identities
loaded in the host SSH agent available to Git and SSH commands inside the
container, register the alias with:

```bash
.devcontainer/register-ssh-proxy.sh --forward-agent
```

This forwards signing requests rather than copying private keys. Processes in
the container can use the forwarded agent while the SSH connection is open, so
enable it only for trusted workspaces. Running the registration command again
without `--forward-agent` disables forwarding for the alias.

This registers the following host in the developer's own `~/.ssh/config`:

```bash
ssh devcontainer-features.devcontainer
```

The alias is an SSH configuration name, not a DNS hostname. On each connection,
the proxy finds the running container from its standard
`devcontainer.local_folder` label. If no match is running, it calls
`devcontainer up`, resolves exactly one matching container, and runs
`/usr/sbin/sshd -i` through `docker exec`. It creates no keys, copies no files,
and publishes no ports.

Each developer can remove their local registration from a macOS host terminal:

```bash
.devcontainer/devcontainer-ssh.sh unregister \
  --hostname devcontainer-features
```

Inside the Linux container, the macOS-only helper exits successfully without
making changes.

## Devcontainer Codex configuration

On startup, `initializeCommand` runs `.devcontainer/copy-codex-config.sh` on the
host. The script copies `~/.codex/config.toml` to a temporary file and renames it
to `.codex/config.local.toml`. A missing or empty host config leaves the workspace
copy untouched. If the refresh fails and the previous copy is readable and
nonempty, the script warns and keeps using it. Run the script on the host to
refresh manually. Use an editor that saves atomically when editing the host
config by hand so the copy always reads a complete file.

The workspace mount exposes the copy in the container, and the Codex Feature
links it to `/etc/codex/config.toml` through `systemConfigSource`. Paths in the
copied config, such as `model_instructions_file`, must work inside the container.
To manage a container-specific config yourself, create `.codex/skip-config-copy`
and edit `.codex/config.local.toml` in the checkout. Remove the marker to resume
copying from the host.

Rebuild an existing devcontainer after changing `systemConfigSource` so the
Feature installs the symlink to the configured path.

Codex loads this file as system defaults regardless of project trust. Keep it
Git-ignored and use a file you manage and trust. Use tracked `.codex/config.toml`
for team settings that should follow Codex's normal project trust rules.

The `workspace-edit` permission profile allows workspace edits and public
network access. Codex settings, `.git`, and `.devcontainer` stay read-only to
sandboxed commands. Add the following profile to the host config to include it
in the startup copy.

```toml
default_permissions = "workspace-edit"

[features]
network_proxy = true

[permissions.workspace-edit]
description = "Edit the workspace while protecting Codex settings and local secrets."
extends = ":workspace"

[permissions.workspace-edit.filesystem]
":root" = "deny"
":minimal" = "read"
glob_scan_max_depth = 6

[permissions.workspace-edit.filesystem.":workspace_roots"]
".devcontainer" = "read"
".env" = "deny"
".env.*" = "deny"
"**/.env" = "deny"
"**/.env.*" = "deny"
"**/*.env" = "deny"

[permissions.workspace-edit.network]
enabled = true

[permissions.workspace-edit.network.domains]
"*" = "allow"
```

Remove the legacy `sandbox_mode` setting and `[sandbox_workspace_write]` table
from the host config if present. A loaded `sandbox_mode` takes precedence
over permission profiles. Keep your existing approval, web search, and model
or provider settings.

The example links both session directories into the workspace, where Git ignores
them.

The profile extends Codex's built-in `:workspace` permissions and uses the
network proxy to enforce its network rule. The `"*"` rule allows public network
destinations; replace it with specific domains if you need a narrower policy.
Codex permission profiles are currently beta. [OpenAI's permissions documentation](https://learn.chatgpt.com/docs/permissions)

On Docker Desktop, the example uses `seccomp=unconfined` so bubblewrap can create
the namespaces needed to enforce the profile. This changes the Docker seccomp
setting for the whole container; Codex still applies its profile to sandboxed
commands.

## Codex system defaults

Both Codex features support this setup. Use standalone `codex:3.1.0` or
`codex-node:2.4.0` and set `systemConfigSource` to the absolute path of your
local config inside the workspace mount.

```jsonc
{
  "features": {
    "ghcr.io/heyarny/devcontainer-features/codex:3.1.0": {
      "systemConfigSource": "${containerWorkspaceFolder}/.codex/config.local.toml"
    }
  }
}
```

Codex sees file replacements on the next config load. It resolves relative file
settings from `/etc/codex`. Use an absolute container path for companion files,
such as `model_instructions_file = "/workspace/instructions.md"`.

## Optional config reconciliation

`configSyncSource` is available for containers that explicitly configure a
separate source file. Initial reconciliation follows these rules:

- If the configured source is missing, it is never created; the watcher waits
  and leaves the live config unchanged.
- If the source exists but is empty, a nonempty live config seeds it.
- If the source is nonempty and the live config is missing or empty, the source
  seeds the live config.
- If both existing files are empty, neither is copied.
- If both nonempty files are identical, they become the watcher baseline.
- If both files are nonempty and different, both are left untouched instead of
  choosing a winner by timestamp. A message beginning
  `Codex config sync conflict:` is logged.

After that baseline is established, the single watcher propagates one-sided
changes in either direction. Missing or empty content never erases a nonempty
config. After a conflict, the next one-sided nonempty content change selects
that version and resolves the conflict; emptying either side restores the
remaining nonempty version.

## Publish

The default publish target is GHCR:

```text
ghcr.io/heyarny/devcontainer-features/codex:3.1.0
ghcr.io/heyarny/devcontainer-features/codex-node:2.4.0
ghcr.io/heyarny/devcontainer-features/agent-sandbox:1.0.0
ghcr.io/heyarny/devcontainer-features/just-sshd:1.0.0
```

Login to GHCR, then publish with the Dev Container CLI:

```bash
echo "<github-token-with-write:packages>" \
  | docker login ghcr.io -u "<github-user>" --password-stdin

devcontainer features publish devcontainer-features/src \
  --registry ghcr.io \
  --namespace heyarny/devcontainer-features
```

Feature versions are defined in each
`devcontainer-features/src/<feature>/devcontainer-feature.json`. Bump them
before publishing a new release; already-published versions are skipped by the
Dev Container CLI.

## Test

From the repository root:

```bash
devcontainer features test --features codex --base-image mcr.microsoft.com/devcontainers/base:noble devcontainer-features
devcontainer features test --features codex --base-image mcr.microsoft.com/devcontainers/base:bookworm devcontainer-features
devcontainer features test --features codex --base-image mcr.microsoft.com/devcontainers/base:alpine devcontainer-features

devcontainer features test --features codex-node --base-image mcr.microsoft.com/devcontainers/base:noble devcontainer-features
devcontainer features test --features codex-node --base-image mcr.microsoft.com/devcontainers/base:bookworm devcontainer-features
devcontainer features test --features codex-node --base-image mcr.microsoft.com/devcontainers/base:trixie devcontainer-features
devcontainer features test --features codex-node --base-image mcr.microsoft.com/devcontainers/base:alpine devcontainer-features

devcontainer features test --features agent-sandbox --base-image mcr.microsoft.com/devcontainers/base:noble devcontainer-features
devcontainer features test --features agent-sandbox --base-image mcr.microsoft.com/devcontainers/base:bookworm devcontainer-features
devcontainer features test --features agent-sandbox --base-image mcr.microsoft.com/devcontainers/base:alpine devcontainer-features
devcontainer features test --features agent-sandbox --skip-scenarios --base-image debian:bookworm-slim devcontainer-features

devcontainer features test --features just-sshd --base-image mcr.microsoft.com/devcontainers/base:noble devcontainer-features
```

## Resources

- [Dev Containers](https://containers.dev/)
- [Dev Container Features](https://containers.dev/features)
- [Dev Containers base images](https://hub.docker.com/r/microsoft/devcontainers)
