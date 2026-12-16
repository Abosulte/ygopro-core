#!/usr/bin/env bash
set -euo pipefail
workspace=$(mktemp -d)
trap 'rm -rf "$workspace"' EXIT
git clone -q --depth=1 --branch develop https://github.com/Abosulte/ygopro-ftd.git "$workspace/ftd"
after=$(sed -n 's/^CORE=//p' "$workspace/ftd/upstream.lock")
[[ $after =~ ^[0-9a-f]{40}$ ]]
before=$(cat .ftd-upstream)
if [[ $before != "$after" ]]; then
    git fetch --no-tags https://github.com/mycard/ygopro-core.git "$after"
    git merge-base --is-ancestor "$before" "$after"
    # Keep the upstream commit in history, with the server-patched tree below.
    git merge --no-ff --no-commit -s ours "$after"
fi
mkdir "$workspace/core"
git archive "$after" -- '*.cpp' '*.h' | tar -x -C "$workspace/core"
git -C "$workspace/core" apply "$workspace/ftd/patches/core.patch"
# Keep this fork's build files. Synchronize the complete C++ source set.
for source in *.cpp *.h; do
    if [[ ! -f "$workspace/core/$source" ]]; then git rm -- "$source"; fi
done
cp "$workspace/core/"*.cpp "$workspace/core/"*.h .
printf '%s\n' "$after" > .ftd-upstream
cp "$workspace/ftd/native/rules408.h" .
git -C "$workspace/ftd" rev-parse HEAD > .ftd-server
git add -- *.cpp *.h .ftd-upstream .ftd-server
