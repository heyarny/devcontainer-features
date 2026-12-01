#!/usr/bin/env bash
set -euo pipefail

config_dir=/workspace/codex-settings
source_config="${config_dir}/config.toml"
system_config=/etc/codex/config.toml
test -L "${system_config}"
test "$(readlink "${system_config}")" = "${source_config}"

# The build can create the link before a mounted source exists.
test ! -e "${system_config}"
cd /tmp
mkdir -p "${config_dir}"
printf '%s\n' 'System config test instructions.' > "${config_dir}/instructions.md"
printf '%s\n' 'model_instructions_file = "/workspace/codex-settings/instructions.md"' \
    '[mcp_servers.system_config_before]' 'command = "/bin/true"' > "${source_config}"
codex mcp get system_config_before --json >/dev/null

printf '%s\n' 'model_instructions_file = "/workspace/codex-settings/instructions.md"' \
    '[mcp_servers.system_config_after]' 'command = "/bin/true"' > "${source_config}.next"
mv -f "${source_config}.next" "${source_config}"
codex mcp get system_config_after --json >/dev/null
if codex mcp get system_config_before --json >/dev/null 2>&1; then
    echo "Codex still read the replaced system config." >&2
    exit 1
fi
