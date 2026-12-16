#!/usr/bin/env bash
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
tag=$(gh api repos/we-promise/sure/releases/latest --jq .tag_name)
[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
version=${tag#v}
commit=$(gh api "repos/we-promise/sure/commits/$tag" --jq .sha)
[[ $commit =~ ^[0-9a-f]{40}$ ]]
code=$(git rev-parse HEAD)
if [[ -f release.json ]]; then
  old=$(jq -r .version release.json)
  [[ $(printf '%s\n' "$old" "$version" | sort -V | tail -1) == "$version" ]]
  if [[ $(jq -r .upstream release.json) == "$commit" ]] && git diff --quiet "$(jq -r .code release.json)" HEAD -- Dockerfile extension ci; then
    echo "Already validated $version"
    exit 0
  fi
fi
base=ghcr.io/we-promise/sure
docker pull "$base:$version"
image=$(docker image inspect "$base:$version" -f '{{index .RepoDigests 0}}')
[[ $image =~ ^ghcr.io/we-promise/sure@sha256:[0-9a-f]{64}$ ]]
[[ $(docker image inspect "$image" -f '{{index .Config.Labels "org.opencontainers.image.revision"}}') == "$commit" ]]
docker build --no-cache --build-arg BASE="$image" -t sure-candidate .
(
  assets=$(mktemp -d)
  cid=$(docker create sure-candidate)
  trap 'docker rm -v "$cid" >/dev/null; find "$assets" -depth -delete' EXIT
  docker cp "$cid:/rails/public/assets/." "$assets/"
  node ci/cashflow_test.mjs "$assets"
)
bash ci/smoke.sh sure-candidate
# Mirror the exact published source under a prefix to keep upstream workflows inert.
git fetch --depth=1 https://github.com/we-promise/sure.git "refs/tags/$tag"
[[ $(git rev-parse 'FETCH_HEAD^{commit}') == "$commit" ]]
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
if ! git rev-parse --verify -q origin/upstream:source >/dev/null 2>&1 || [[ $(git rev-parse origin/upstream:source) != $(git rev-parse "$commit^{tree}") ]]; then
  tree=$(printf '040000 tree %s\tsource\n' "$(git rev-parse "$commit^{tree}")" | git mktree)
  parent=()
  if git rev-parse --verify -q origin/upstream; then parent=(-p origin/upstream); fi
  mirror=$(git commit-tree "$tree" "${parent[@]}" -m "Sync Sure $tag ($commit)")
  git push origin "$mirror:refs/heads/upstream"
fi
jq -n --arg code "$code" --arg version "$version" --arg upstream "$commit" --arg base "$image" \
  '{code:$code,version:$version,upstream:$upstream,base:$base}' > release.json
git add release.json
git commit -m "Promote tested Sure $tag"
git push origin HEAD:main
