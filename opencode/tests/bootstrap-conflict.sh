#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/../.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home"
unset XDG_CONFIG_HOME
cfg="$HOME/.config/opencode"
mkdir -p "$cfg/dbhub" "$scratch/bin"
printf '#!/bin/sh\nexit 99\n' > "$scratch/bin/opencode"
chmod 700 "$scratch/bin/opencode"
export PATH="$scratch/bin:$PATH"

printf '{"mcp":{}}\n' > "$cfg/opencode.json"
printf '# local DBHub template\n' > "$cfg/dbhub/mysql.toml"
while IFS=$'\t' read -r id location; do
  dir="$HOME/.agents/skills/$id"
  if [[ $location == opencode ]]; then dir="$cfg/skills/$id"; fi
  mkdir -p "$dir"
  printf 'fixture\n' > "$dir/SKILL.md"
done < <(jq -r '.[] | [.id, .location] | @tsv' "$root/opencode/skills.lock.json")

snapshot() {
  find "$HOME" -print | sort
  find "$HOME" -type f -print0 | sort -z | xargs -0 sha256sum
}
snapshot > "$scratch/before"
rc=0
"$root/setup_opencode.sh" > "$scratch/out" 2> "$scratch/err" || rc=$?
test "$rc" -eq 1
grep -Fxq "Refusing to overwrite local DBHub template: $cfg/dbhub/mysql.toml" "$scratch/err"
test ! -s "$scratch/out"
snapshot > "$scratch/after"
diff -u "$scratch/before" "$scratch/after"
