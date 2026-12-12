#!/usr/bin/env bash
set -euo pipefail
workspace=$(mktemp -d)
trap 'rm -rf "$workspace"' EXIT
git clone -q --depth=1 https://github.com/Abosulte/ygopro-ftd.git "$workspace/ftd"
after=$(sed -n 's/^CORE=//p' "$workspace/ftd/upstream.lock")
[[ $after =~ ^[0-9a-f]{40}$ ]]
git init -q "$workspace/core"
git -C "$workspace/core" fetch -q --depth=1 https://github.com/mycard/ygopro-core.git "$after"
git -C "$workspace/core" checkout -q --detach FETCH_HEAD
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
build=true
if ! git diff --cached --quiet; then
    git config user.name 'github-actions[bot]'
    git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
    git commit -m "Sync FTD sources with upstream $after"
    git push origin HEAD:ftd
elif [[ $GITHUB_EVENT_NAME == schedule ]]; then
    build=false
fi
echo "revision=$(git rev-parse HEAD)" >> "$GITHUB_OUTPUT"
echo "build=$build" >> "$GITHUB_OUTPUT"
