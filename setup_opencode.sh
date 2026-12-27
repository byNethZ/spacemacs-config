#!/usr/bin/env bash
set -euo pipefail
umask 077

root=$(cd -- "$(dirname -- "$0")" && pwd)
config_home=${XDG_CONFIG_HOME:-"$HOME/.config"}
config_dir="$config_home/opencode"
config="$config_dir/opencode.json"
lock="$root/opencode/skills.lock.json"
mode=${1:-}
case "$mode" in
  --help) printf 'Usage: %s [--check]\nInstall pinned OpenCode assets or check the local installation.\n' "$0"; exit ;;
  --check|'') ;;
  *) echo "Unknown option: $mode" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || exit 2

for tool in git jq node opencode; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite: $tool" >&2; exit 1; }
done
[[ -f "$config" && ! -L "$config" ]] || { echo "Expected a regular $config; configure Gentle AI first." >&2; exit 1; }
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
node "$root/opencode/merge.mjs" "$config" "$root/opencode/mcp.fragment.json" "$scratch/opencode.json"
jq -er '.[] | [.id, .repo, .commit, .path, .tree, .location, .manual] | @tsv' "$lock" > "$scratch/skills.tsv"

skill_dir() {
  if [[ $2 == opencode ]]; then printf '%s/skills/%s\n' "$config_dir" "$1"
  else printf '%s/.agents/skills/%s\n' "$HOME" "$1"; fi
}

if [[ $mode == --check ]]; then
  result=0
  cmp -s "$config" "$scratch/opencode.json" || { echo 'MCP configuration differs from the expected merge.' >&2; result=1; }
  while IFS=$'\t' read -r id repo commit path tree location manual; do
    dir=$(skill_dir "$id" "$location")
    [[ -f "$dir/SKILL.md" ]] || { echo "Missing skill: $id" >&2; result=1; }
  done < "$scratch/skills.tsv"
  for engine in postgres mysql mariadb; do
    cmp -s "$config_dir/dbhub/$engine.toml" "$root/opencode/dbhub/$engine.toml" ||
      { echo "Missing or changed DBHub template: $engine" >&2; result=1; }
  done
  [[ $result != 0 ]] || echo "All $(wc -l < "$scratch/skills.tsv" | tr -d ' ') skill files and three DBHub templates present."
  if NO_COLOR=1 opencode mcp list > "$scratch/mcp"; then
    cat "$scratch/mcp"
    for server in github context7 chrome-devtools playwright sequential-thinking serena; do
      if ! grep -Eq "[[:space:]]$server[[:space:]]+connected([[:space:]]|$)" "$scratch/mcp"; then
        echo "MCP not connected: $server" >&2
        result=1
      fi
    done
    for server in dbhub-postgres dbhub-mysql dbhub-mariadb memory; do
      if ! grep -Eq "[[:space:]]$server[[:space:]]+(disabled|connected)([[:space:]]|$)" "$scratch/mcp"; then
        echo "MCP not recognized as connected or disabled: $server" >&2
        result=1
      fi
    done
  else
    result=1
  fi
  exit "$result"
fi

if [[ $config_home != "$HOME/.config" ]]; then
  echo 'This bootstrap requires the default config path for the portable DBHub commands.' >&2
  exit 1
fi
if jq -e '.permissions != null' "$config" >/dev/null; then
  echo 'Native permissions detected; refusing to install unverified legacy Serena permission rules.' >&2
  exit 1
fi

engines=(postgres mysql mariadb)
for engine in "${engines[@]}"; do
  dest="$config_dir/dbhub/$engine.toml"
  if [[ -e "$dest" || -L "$dest" ]]; then
    cmp -s "$root/opencode/dbhub/$engine.toml" "$dest" ||
      { echo "Refusing to overwrite local DBHub template: $dest" >&2; exit 1; }
  fi
done

while IFS=$'\t' read -r id repo commit path tree location manual; do
  dir=$(skill_dir "$id" "$location")
  if [[ -f "$dir/SKILL.md" ]]; then
    continue
  fi
  [[ ! -e "$dir" && ! -L "$dir" ]] || { echo "Skill path already exists: $dir" >&2; exit 1; }
  checkout="$scratch/$repo/$commit"
  if [[ ! -d "$checkout" ]]; then
    git init -q "$checkout"
    env -u GITHUB_PERSONAL_ACCESS_TOKEN -u GH_TOKEN -u GITHUB_TOKEN \
      GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_TERMINAL_PROMPT=0 \
      git -C "$checkout" fetch -q --depth=1 "https://github.com/$repo.git" "$commit"
  fi
  [[ $(git -C "$checkout" rev-parse "$commit:$path") == "$tree" ]] ||
    { echo "Pinned upstream tree does not match: $id" >&2; exit 1; }
  out="$scratch/staged/$id"
  mkdir -p "$out"
  git -C "$checkout" archive "$commit:$path" | tar -x -C "$out"
  [[ -f "$out/SKILL.md" && -z $(find "$out" -type l -print -quit) ]] ||
    { echo "Unexpected skill layout: $id" >&2; exit 1; }
  if [[ $manual == true ]]; then
    node --input-type=module - "$out/SKILL.md" <<'JS'
import { readFileSync, writeFileSync } from 'node:fs';
const path = process.argv[2];
const skill = readFileSync(path, 'utf8');
if (!skill.startsWith('---\n')) throw new Error('Skill has no frontmatter');
writeFileSync(path, skill.replace(/^---\n/, '---\ndisable-model-invocation: true\n'));
JS
  fi
done < "$scratch/skills.tsv"

while IFS=$'\t' read -r id repo commit path tree location manual; do
  [[ -d "$scratch/staged/$id" ]] || continue
  dir=$(skill_dir "$id" "$location")
  mkdir -p "$(dirname "$dir")"
  mv -Tn -- "$scratch/staged/$id" "$dir"
  [[ ! -e "$scratch/staged/$id" ]] || { echo "Skill path changed during setup: $dir" >&2; exit 1; }
done < "$scratch/skills.tsv"

mkdir -p "$config_dir/dbhub" "$HOME/.local/share/mcp-memory" "$config_home/git"
for engine in "${engines[@]}"; do
  dest="$config_dir/dbhub/$engine.toml"
  if [[ ! -e "$dest" && ! -L "$dest" ]]; then
    install -m 600 "$root/opencode/dbhub/$engine.toml" "$dest"
  else
    cmp -s "$root/opencode/dbhub/$engine.toml" "$dest" ||
      { echo "Refusing to overwrite local DBHub template: $dest" >&2; exit 1; }
  fi
done
ignore="$config_home/git/ignore"
if ! grep -qxF '.serena/' "$ignore" 2>/dev/null; then printf '\n.serena/\n' >> "$ignore"; fi

if ! cmp -s "$config" "$scratch/opencode.json"; then
  temp=$(mktemp "$config_dir/.opencode-setup.XXXXXX")
  cat "$scratch/opencode.json" > "$temp"
  backup=$(mktemp "$config_dir/opencode.json.backup.XXXXXX")
  cat "$config" > "$backup"
  mv -T -- "$temp" "$config"
  printf 'Merged MCP configuration. Backup: %s\n' "$backup"
fi
for tool in chromium gh uvx; do
  command -v "$tool" >/dev/null || printf 'Optional runtime prerequisite missing: %s\n' "$tool" >&2
done
