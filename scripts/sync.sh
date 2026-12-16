#!/usr/bin/env bash
# Copies pstack-claude's skills at a release tag into plugin/skills/ verbatim, and prints a `port:` line for
# each upstream file whose hand-ported part (see ported_part) differs from port.lock.json.
# Usage: scripts/sync.sh [TAG]         sync (default: latest v* tag)
#        scripts/sync.sh --ack TAG     record the watched files at TAG as ported, touching nothing else
set -euo pipefail

repo=${PSTACK_CLAUDE_REPO:-https://github.com/michael-denyer/pstack-claude}
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

ack=false
if [ "${1:-}" = --ack ]; then
  ack=true
  shift
  [ -n "${1:-}" ] || { echo "sync: --ack needs the TAG you ported" >&2; exit 2; }
fi

verbatim_agents=(comment-sicko)
watched_paths=(plugins/pstack/agents plugins/pstack/omp plugins/pstack/hooks/session-start-context.md
  plugins/pstack/skills/poteto-mode/references/omp-tools.md)

src=$repo
[ -d "$repo" ] && src="file://$repo"

tag=${1:-$(git ls-remote --tags --refs --sort=-v:refname "$src" 'v*' | sed -n '1s#.*refs/tags/##p')}
[ -n "$tag" ] || { echo "sync: no v* tag found in $repo" >&2; exit 1; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" "$src" "$tmp/up" \
  || { echo "sync: cannot clone $repo at $tag" >&2; exit 1; }

# Prints the part of an upstream file that plugin/agents or plugin/rules port by hand, so a change elsewhere in it
# does not hold the sync. Returns 1 for a file with nothing to port, 2 when the ported part is not found.
ported_part() { # path
  local file="$tmp/up/$1"
  case $1 in
    plugins/pstack/omp/index.mjs) # the prompt text OMP gets: adapter, mandate file, how instructions() joins them, who gets it
      awk '/^[[:space:]]*const adapter = `/ { f = 1; found = 1 }
        f { print; if (/(^|[^\\])`;[[:space:]]*$/) f = 0; next }
        /^function instructions\(/ { g = 1 }
        g || /^const mandate =|systemPrompt:/ { print }
        g && /^}/ { g = 0 }
        END { exit !found }' "$file" || return 2 ;;
    plugins/pstack/omp/*.mjs) return 1 ;; # extension code: this repo ships rules instead of the extension
    */omp-tools.md) awk '/^## / { skip = ($0 == "## Model names") } !skip' "$file" || return 3 ;; # "## Model names" is not ported: pinned agents replace it
    *) cat "$file" || return 3 ;;
  esac
}

files_tsv=
unparsed=()
while IFS= read -r path; do
  for a in "${verbatim_agents[@]}"; do
    [ "$path" = "plugins/pstack/agents/$a.md" ] && continue 2
  done
  rc=0
  part=$(ported_part "$path") || rc=$?
  case $rc in
    0) ;;
    1) continue ;;
    2) unparsed+=("$path"); continue ;;
    *) echo "sync: cannot read $path at $tag" >&2; exit 1 ;;
  esac
  files_tsv+="$path"$'\t'"$(printf '%s\n' "$part" | git hash-object --stdin)"$'\n'
done < <(git -c core.quotePath=false -C "$tmp/up" ls-tree -r --name-only HEAD -- "${watched_paths[@]}")
files_json=$(printf '%s' "$files_tsv" | jq -R -n '[inputs | split("\t") | {key: .[0], value: .[1]}] | from_entries' | jq -S .)

if $ack; then
  if [ ${#unparsed[@]} -ne 0 ]; then
    printf 'sync: cannot find the ported part of %s; update ported_part in scripts/sync.sh\n' "${unparsed[@]}" >&2
    exit 1
  fi
  jq -n --arg tag "$tag" --argjson files "$files_json" '{tag: $tag, files: $files}' > port.lock.json
  echo "acked $tag: $(jq '.files | length' port.lock.json) files"
  exit 0
fi

commit=$(git -C "$tmp/up" rev-parse HEAD)
version=$(tr -d '[:space:]' < "$tmp/up/VERSION")

# The catalog version moves whenever the synced content can change, so `omp plugin upgrade` sees it:
# a new upstream VERSION resets the suffix to omp.1; a new upstream commit under the same VERSION increments it.
current=$(jq -er '.plugins[0].version' .omp-plugin/marketplace.json)
locked_commit=$(jq -r '.commit // empty' upstream.lock.json 2>/dev/null || true)
suffix=0
[[ "$current" == *-omp.* ]] && suffix=${current##*-omp.}
if [ "${current%-omp.*}" != "$version" ]; then
  next="$version-omp.1"
elif [ -n "$locked_commit" ] && [ "$locked_commit" != "$commit" ]; then
  next="$version-omp.$((suffix + 1))"
else
  next=$current
fi

mkdir -p plugin/skills plugin/agents upstream-licenses
before=$(ls plugin/skills)
rsync -a --delete "$tmp/up/plugins/pstack/skills/" plugin/skills/
after=$(ls plugin/skills)
for f in LICENSE LICENSE-cursor-team-kit NOTICE.md NOTICE-skills.md; do
  [ -f "$tmp/up/$f" ] && cp "$tmp/up/$f" "upstream-licenses/$f"
done
removed_agents=()
for a in "${verbatim_agents[@]}"; do
  if [ -f "$tmp/up/plugins/pstack/agents/$a.md" ]; then
    cp "$tmp/up/plugins/pstack/agents/$a.md" "plugin/agents/$a.md"
  else
    removed_agents+=("plugins/pstack/agents/$a.md")
  fi
done

jq --arg v "$next" '.plugins[0].version = $v' .omp-plugin/marketplace.json > "$tmp/catalog.json"
mv "$tmp/catalog.json" .omp-plugin/marketplace.json
jq -n --arg repo "$repo" --arg tag "$tag" --arg commit "$commit" --arg version "$version" \
  '{repo: $repo, tag: $tag, commit: $commit, version: $version}' > upstream.lock.json

echo "synced $tag (${commit:0:7})"
comm -13 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | sed '/^$/d; s/^/added: /'
comm -23 <(printf '%s\n' "$before") <(printf '%s\n' "$after") | sed '/^$/d; s/^/removed: /'

recorded=$(jq -c '.files // {}' port.lock.json 2>/dev/null || echo '{}')
unparsed_json=$(printf '%s\n' ${unparsed[@]+"${unparsed[@]}"} | jq -R 'select(. != "")' | jq -s .)
jq -nr --argjson new "$files_json" --argjson old "$recorded" --argjson unparsed "$unparsed_json" '
  ($new | to_entries[] | select($old[.key] != .value) | "port: " + .key),
  ($old | keys[] | select($new[.] == null and (IN($unparsed[]) | not)) | "port: " + . + " (removed upstream)"),
  ($unparsed[] | "port: " + . + " (ported part not found; update ported_part in scripts/sync.sh)")' | sort
for p in ${removed_agents[@]+"${removed_agents[@]}"}; do
  echo "port: $p (removed upstream)"
done
