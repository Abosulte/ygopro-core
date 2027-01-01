#!/usr/bin/env bash
set -euo pipefail

# Retry reads only. Conflicts, validation failures and pushes must stop the run.
read_remote() {
    local delay
    for delay in 0 3 9; do
        sleep "$delay"
        if git -c http.lowSpeedLimit=256 -c http.lowSpeedTime=45 "$@"; then return 0; fi
    done
    return 1
}

workspace=$(mktemp -d)
trap 'rm -rf "$workspace"' EXIT
read_remote clone -q --depth=1 --branch main https://github.com/Abosulte/ygopro-ftd.git "$workspace/ftd"
after=$(sed -n 's/^CORE=//p' "$workspace/ftd/upstream.lock")
[[ $after =~ ^[0-9a-f]{40}$ ]]
before=$(cat .ftd-upstream)
[[ $before =~ ^[0-9a-f]{40}$ ]]
if [[ $before != "$after" ]]; then
    read_remote fetch --no-tags https://github.com/mycard/ygopro-core.git "$after"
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
mkdir -p expansions/script
cp "$workspace/ftd/expansions/script/special.lua" expansions/script/
git add -- *.cpp *.h .ftd-upstream expansions/script/special.lua
