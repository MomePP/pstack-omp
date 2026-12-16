#!/usr/bin/env bash
# Runs scripts/sync.sh against a local fixture upstream with tags.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
failures=0

assert() { # description command...
  local what=$1
  shift
  if ! "$@"; then
    failures=$((failures + 1))
    echo "FAILED: $what"
  fi
}

git_q() { git -c user.name=t -c user.email=t@t -c commit.gpgsign=false -c tag.gpgsign=false "$@" >/dev/null; }

up="$tmp/upstream"
mkdir -p "$up/plugins/pstack/skills/a" "$up/plugins/pstack/skills/b" "$up/plugins/pstack/agents"
printf -- '---\nname: a\ndescription: a\n---\n' > "$up/plugins/pstack/skills/a/SKILL.md"
printf -- '---\nname: b\ndescription: b\n---\n' > "$up/plugins/pstack/skills/b/SKILL.md"
printf 'agent\n' > "$up/plugins/pstack/agents/x.md"
printf 'verbatim\n' > "$up/plugins/pstack/agents/comment-sicko.md"
printf '0.0.1\n' > "$up/VERSION"
printf 'upstream license\n' > "$up/LICENSE"
git_q -C "$up" init -b main
git_q -C "$up" add -A
git_q -C "$up" commit -m one
git_q -C "$up" tag v0.0.1

work="$tmp/work"
mkdir -p "$work/.omp-plugin"
cp -R "$repo/scripts" "$work/scripts"
cp "$repo/.omp-plugin/marketplace.json" "$work/.omp-plugin/marketplace.json"
git_q -C "$work" init -b main
export PSTACK_CLAUDE_REPO="$up"

version() { jq -r '.plugins[0].version' "$work/.omp-plugin/marketplace.json"; }

out=$(cd "$work" && bash scripts/sync.sh)
assert "first sync copies skills" test -f "$work/plugin/skills/a/SKILL.md" -a -f "$work/plugin/skills/b/SKILL.md"
assert "lock records tag" test "$(jq -r .tag "$work/upstream.lock.json")" = v0.0.1
assert "lock records version" test "$(jq -r .version "$work/upstream.lock.json")" = 0.0.1
assert "catalog version bumped to 0.0.1-omp.1" test "$(version)" = 0.0.1-omp.1
assert "upstream license copied" test -f "$work/upstream-licenses/LICENSE"
assert "reports added a" grep -qx 'added: a' <<<"$out"
assert "reports added b" grep -qx 'added: b' <<<"$out"
assert "verbatim agent copied into plugin/agents" cmp -s "$up/plugins/pstack/agents/comment-sicko.md" "$work/plugin/agents/comment-sicko.md"
assert "missing port.lock reports every watched file" grep -qx 'port: plugins/pstack/agents/x.md' <<<"$out"
assert "verbatim agent is never reported" test -z "$(grep 'comment-sicko' <<<"$out" || true)"
assert "sync never writes port.lock.json" test ! -e "$work/port.lock.json"

ack=$(cd "$work" && bash scripts/sync.sh --ack v0.0.1)
assert "ack prints the tag and file count" test "$ack" = "acked v0.0.1: 1 files"
assert "ack records the tag" test "$(jq -r .tag "$work/port.lock.json")" = v0.0.1
assert "ack records watched files without the verbatim agent" test "$(jq -c '.files | keys' "$work/port.lock.json")" = '["plugins/pstack/agents/x.md"]'

git_q -C "$work" add -A
git_q -C "$work" commit -m synced
(cd "$work" && bash scripts/sync.sh >/dev/null)
assert "rerun on same tag changes nothing" test -z "$(git -C "$work" status --porcelain)"

rm -rf "$up/plugins/pstack/skills/b"
mkdir -p "$up/plugins/pstack/skills/c"
printf -- '---\nname: c\ndescription: c\n---\n' > "$up/plugins/pstack/skills/c/SKILL.md"
printf '0.0.2\n' > "$up/VERSION"
git_q -C "$up" add -A
git_q -C "$up" commit -m two
git_q -C "$up" tag v0.0.2

out=$(cd "$work" && bash scripts/sync.sh)
assert "removed upstream skill deleted" test ! -e "$work/plugin/skills/b"
assert "new upstream skill copied" test -f "$work/plugin/skills/c/SKILL.md"
assert "latest tag picked" test "$(jq -r .tag "$work/upstream.lock.json")" = v0.0.2
assert "catalog version bumped to 0.0.2-omp.1" test "$(version)" = 0.0.2-omp.1
assert "reports removed b" grep -qx 'removed: b' <<<"$out"
assert "reports added c" grep -qx 'added: c' <<<"$out"
assert "skill-only upstream change reports nothing to port" test -z "$(grep '^port: ' <<<"$out" || true)"

jq '.plugins[0].version = "0.0.2-omp.3"' "$work/.omp-plugin/marketplace.json" > "$tmp/cat.json"
mv "$tmp/cat.json" "$work/.omp-plugin/marketplace.json"
(cd "$work" && bash scripts/sync.sh v0.0.2 >/dev/null)
assert "local version kept on same upstream version" test "$(version)" = 0.0.2-omp.3

git_q -C "$work" add -A
git_q -C "$work" commit -m local-bump
rm "$work/upstream.lock.json"
(cd "$work" && bash scripts/sync.sh v0.0.2 >/dev/null)
assert "missing lock does not reset the local suffix" test "$(version)" = 0.0.2-omp.3

printf 'changed\n' >> "$up/plugins/pstack/skills/c/SKILL.md"
printf 'changed\n' >> "$up/plugins/pstack/agents/x.md"
printf 'changed\n' >> "$up/plugins/pstack/agents/comment-sicko.md"
git_q -C "$up" commit -am retag
git_q -C "$up" tag v0.0.2.1
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1)
assert "same upstream VERSION, new commit bumps the suffix" test "$(version)" = 0.0.2-omp.4
assert "changed watched file is reported to port" grep -qx 'port: plugins/pstack/agents/x.md' <<<"$out"
assert "changed verbatim agent is copied" cmp -s "$up/plugins/pstack/agents/comment-sicko.md" "$work/plugin/agents/comment-sicko.md"
assert "changed verbatim agent is not reported" test -z "$(grep 'comment-sicko' <<<"$out" || true)"

git_q -C "$work" add -A
git_q -C "$work" commit -m synced-retag
ack=$(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1)
assert "ack reports the file count" test "$ack" = "acked v0.0.2.1: 1 files"
assert "ack touches only port.lock.json" test "$(git -C "$work" status --porcelain)" = ' M port.lock.json'
git_q -C "$work" add -A
git_q -C "$work" commit -m acked
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1)
assert "sync after ack reports nothing to port" test -z "$(grep '^port: ' <<<"$out" || true)"
assert "sync after ack changes nothing" test -z "$(git -C "$work" status --porcelain)"
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1 >/dev/null)
assert "ack is idempotent" test -z "$(git -C "$work" status --porcelain)"

omp="$up/plugins/pstack/omp"
tools="$up/plugins/pstack/skills/poteto-mode/references/omp-tools.md"
mkdir -p "$omp" "$(dirname "$tools")"
write_index() { # adapter-text code-line [mandate-file] [instructions-body]
  printf 'const mandate = read("%s");\nconst adapter = `m\n%s`;\nfunction instructions(routed) {\n  %s\n}\n%s\n' \
    "${3:-context.md}" "$1" "${4:-return routed ? adapter + mandate : adapter;}" "$2" > "$omp/index.mjs"
}
write_tools() { # tools-row model-text notes-row
  printf '# OMP tool mapping\n\n%s\n\n## Model names\n\n%s\n\n## Per-skill notes\n\n%s\n' "$1" "$2" "$3" > "$tools"
}
tag_up() { git_q -C "$up" add -A; git_q -C "$up" commit -m "$1"; git_q -C "$up" tag "$1"; }
ports() { grep '^port: ' <<<"$1" || true; }

write_index "Read skill URLs." "export default function () {}"
write_tools "| Agent | task |" "Use the sheet." "| loop | none |"
tag_up v0.0.2.1.1
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.1)
assert "new index.mjs is reported" grep -qx 'port: plugins/pstack/omp/index.mjs' <<<"$out"
assert "new omp-tools.md is reported" grep -qx 'port: plugins/pstack/skills/poteto-mode/references/omp-tools.md' <<<"$out"
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.1 >/dev/null)
assert "whole-file lock values are git blob shas" \
  test "$(jq -r '.files["plugins/pstack/agents/x.md"]' "$work/port.lock.json")" = "$(git -C "$up" rev-parse HEAD:plugins/pstack/agents/x.md)"
git_q -C "$work" add -A
git_q -C "$work" commit -m acked-omp

write_index "Read skill URLs." "export default function (omp) { omp.on('tool_call', () => {}); }"
printf 'export const guard = 1;\n' > "$omp/model-guard.mjs"
write_tools "| Agent | task |" "Pass model from the sheet." "| loop | none |"
tag_up v0.0.2.1.2
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.2)
assert "extension code, a new .mjs and the model section hold nothing" test -z "$(ports "$out")"

write_index "Read skill URLs, never install paths." "export default function (omp) { omp.on('tool_call', () => {}); }"
tag_up v0.0.2.1.3
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.3)
assert "a changed adapter text is reported alone" test "$(ports "$out")" = 'port: plugins/pstack/omp/index.mjs'
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.3 >/dev/null)

write_index $'Use \\`task\\`;\nRead skill URLs.' "export default function (omp) { omp.on('tool_call', () => {}); }"
touch "$omp/.gitkeep"
tag_up v0.0.2.1.3.1
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.3.1 >/dev/null)
assert "an empty watched file acks" test "$(jq -r '.tag' "$work/port.lock.json")" = v0.0.2.1.3.1
write_index $'Use \\`task\\`;\nRead skill URLs only.' "export default function (omp) { omp.on('tool_call', () => {}); }"
tag_up v0.0.2.1.3.2
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.3.2)
assert "adapter text after an escaped backtick is hashed" test "$(ports "$out")" = 'port: plugins/pstack/omp/index.mjs'
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.3.2 >/dev/null)

write_index $'Use \\`task\\`;\nRead skill URLs only.' "export default function (omp) { omp.on('tool_call', () => {}); }" omp-context.md
tag_up v0.0.2.1.3.3
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.3.3)
assert "a changed mandate file is reported" test "$(ports "$out")" = 'port: plugins/pstack/omp/index.mjs'
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.3.3 >/dev/null)

write_index $'Use \\`task\\`;\nRead skill URLs only.' "export default function (omp) { omp.on('tool_call', () => {}); }" omp-context.md "return adapter + mandate;"
tag_up v0.0.2.1.3.4
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.3.4)
assert "a changed instructions() body is reported" test "$(ports "$out")" = 'port: plugins/pstack/omp/index.mjs'

printf 'agent\n' > "$up/plugins/pstack/agents/ünï.md"
tag_up v0.0.2.1.3.5
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.3.5)
assert "a non-ASCII agent path is reported" grep -qx 'port: plugins/pstack/agents/ünï.md' <<<"$out"
ln -s missing.md "$up/plugins/pstack/agents/dangling.md"
tag_up v0.0.2.1.3.6
rc=0
(cd "$work" && bash scripts/sync.sh v0.0.2.1.3.6 >/dev/null 2>&1) || rc=$?
assert "an unreadable watched file fails the sync" test "$rc" -ne 0
git_q -C "$up" rm plugins/pstack/agents/ünï.md plugins/pstack/agents/dangling.md
git_q -C "$up" commit -m drop-edge-agents

write_tools "| Agent | task |" "Pass model from the sheet." "| loop | bash sleep |"
tag_up v0.0.2.1.4
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.4)
assert "a changed row outside the model section is reported" grep -qx 'port: plugins/pstack/skills/poteto-mode/references/omp-tools.md' <<<"$out"

printf 'const adapter = build();\nexport default function () {}\n' > "$omp/index.mjs"
tag_up v0.0.2.1.5
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.1.5)
assert "a missing adapter is reported once, as unparsed" test "$(ports "$out" | grep -c 'index.mjs')" = 1
assert "the unparsed line names the fix" grep -qx 'port: plugins/pstack/omp/index.mjs (ported part not found; update ported_part in scripts/sync.sh)' <<<"$out"
rc=0
(cd "$work" && bash scripts/sync.sh --ack v0.0.2.1.5 >/dev/null 2>&1) || rc=$?
assert "ack refuses a file whose ported part is missing" test "$rc" -ne 0
git -C "$work" checkout -q -- .

printf 'new\n' > "$up/plugins/pstack/agents/y.md"
git_q -C "$up" add -A
git_q -C "$up" commit -m new-agent
git_q -C "$up" tag v0.0.2.2
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.2)
assert "new watched file is reported" grep -qx 'port: plugins/pstack/agents/y.md' <<<"$out"
assert "unchanged recorded file is not reported" test -z "$(grep 'x.md' <<<"$out" || true)"

git_q -C "$up" rm plugins/pstack/agents/x.md plugins/pstack/agents/y.md
git_q -C "$up" commit -m drop-agent
git_q -C "$up" tag v0.0.2.3
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.3)
assert "removed recorded file is reported" grep -qx 'port: plugins/pstack/agents/x.md (removed upstream)' <<<"$out"
assert "file never recorded is not reported as removed" test -z "$(grep 'y.md' <<<"$out" || true)"

git_q -C "$up" rm plugins/pstack/agents/comment-sicko.md
git_q -C "$up" commit -m drop-verbatim
git_q -C "$up" tag v0.0.2.4
out=$(cd "$work" && bash scripts/sync.sh v0.0.2.4)
assert "removed verbatim agent is reported" grep -qx 'port: plugins/pstack/agents/comment-sicko.md (removed upstream)' <<<"$out"
assert "removed verbatim agent keeps the local file" test -f "$work/plugin/agents/comment-sicko.md"

printf '0.0.3\n' > "$up/VERSION"
git_q -C "$up" commit -am three
git_q -C "$up" tag v0.0.3

for i in $(seq 4 80); do
  git_q -C "$up" tag "v0.0.$i"
done
rc=0
(cd "$work" && bash scripts/sync.sh >/dev/null 2>&1) || rc=$?
assert "auto tag selection does not fail when many tags exist" test "$rc" -eq 0
assert "auto tag selection picks the highest tag" test "$(jq -r .tag "$work/upstream.lock.json")" = v0.0.80

printf '{' > "$work/.omp-plugin/marketplace.json"
rc=0
(cd "$work" && bash scripts/sync.sh v0.0.3 >/dev/null 2>&1) || rc=$?
assert "invalid catalog fails the sync" test "$rc" -ne 0
assert "invalid catalog leaves the lock untouched" test "$(jq -r .tag "$work/upstream.lock.json")" = v0.0.80

rc=0
out=$(cd "$work" && bash scripts/sync.sh v9.9.9 2>&1) || rc=$?
assert "unknown tag fails" test "$rc" -ne 0
assert "unknown tag is named in the error" grep -q 'v9.9.9' <<<"$out"

rc=0
(cd "$work" && bash scripts/sync.sh --ack >/dev/null 2>&1) || rc=$?
assert "ack without a tag fails" test "$rc" -ne 0

if [ "$failures" -ne 0 ]; then
  echo "$failures assertion(s) failed"
  exit 1
fi
echo "all sync assertions passed"
