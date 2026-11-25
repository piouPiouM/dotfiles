#!/usr/bin/env bash
# mise description="Update all Claude Code plugin marketplaces and installed plugins"

set -uo pipefail

claude plugin marketplace update || exit

declare _mkts _installs
declare -a _failed=()

_mkts=$(claude plugin marketplace list --json | jq -c '[.[].name]') || exit

# `claude plugin update` only checks the scope it detects from the cwd, so each
# install is updated from its own project directory with an explicit scope.
# Only marketplace-backed installs can be updated: managed, `@builtin` and
# `@skills-dir` plugins are skipped.
_installs=$(
  claude plugin list --json |
    jq -r --arg home "$HOME" --argjson mkts "$_mkts" \
      '.[]
       | select(.scope != "managed" and ((.id | split("@") | last) as $m | $mkts | index($m)))
       | [.scope, (.projectPath // $home), .id] | @tsv'
) || exit

while IFS=$'\t' read -r _scope _dir _id; do
  [[ -n $_id ]] || continue
  if [[ ! -d $_dir ]]; then
    printf 'skip %s (%s): %s no longer exists\n' "$_id" "$_scope" "$_dir" >&2
    continue
  fi
  (cd "$_dir" && claude plugin update -y -s "$_scope" "$_id" < /dev/null) ||
    _failed+=("$_id ($_scope: $_dir)")
done <<< "$_installs"

if ((${#_failed[@]})); then
  printf 'failed: %s\n' "${_failed[@]}" >&2
  exit 1
fi
