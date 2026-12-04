#!/bin/sh
# Bumps legacy.env / enhanced.env / DATA_VER to the latest upstream artifacts.
set -eu
cd "$(dirname "$0")"

# Retries transient failures (rate limits, upstream hiccups) a minute apart and names the URL that failed
fetch() {
    url=$1; shift
    curl -fsSL --retry 3 --retry-delay 60 --retry-all-errors "$@" "$url" \
        || { echo "fetch failed: $url" >&2; return 1; }
}

# Unauthenticated GitHub API calls share a 60/h limit per IP, which CI runners exhaust (403)
if [ -n "${GH_TOKEN:-}" ]; then set -- -H "Authorization: Bearer $GH_TOKEN"; else set --; fi

# ponytail: grep instead of jq so it runs anywhere (CI runner, Git Bash, busybox)
# The download URL no longer embeds the build number (cfx-downloads/prod/<uuid>/fx.tar.xz), so read it from "recommended"
legacy_json=$(fetch https://changelogs-live.fivem.net/api/changelog/versions/linux/server)
legacy=$(echo "$legacy_json" | grep -o '"recommended_download":"[^"]*"' | grep -o 'https://[^"]*')
legacy_num=$(echo "$legacy_json" | grep -o '"recommended":"[0-9]*"' | grep -o '[0-9][0-9]*')

# Enhanced has no public JSON feed; the docs download page embeds the current build in its Next.js data
enhanced=$(fetch https://docs.fivem.net/docs/server-download/ \
    | grep -o '"displayName":"cfx-server_linux_x64.tar.xz","subtitle":"build [0-9]*","downloadURL":"[^"]*"')
enhanced_num=$(echo "$enhanced" | grep -o 'build [0-9]*' | cut -d' ' -f2)
enhanced_url=$(echo "$enhanced" | grep -o 'https://[^"]*')

data=$(fetch https://api.github.com/repos/citizenfx/cfx-server-data/commits/master "$@" \
    | grep -m1 -o '"sha": *"[0-9a-f]\{40\}"' | grep -o '[0-9a-f]\{40\}')

[ -n "$legacy" ] && [ -n "$legacy_num" ] && [ -n "$enhanced_url" ] && [ -n "$enhanced_num" ] && [ -n "$data" ] \
    || { echo "failed to resolve versions" >&2; exit 1; }

printf 'FIVEM_NUM=%s\nFIVEM_URL=%s\n' "$legacy_num" "$legacy" > legacy.env
printf 'FIVEM_NUM=%s\nFIVEM_URL=%s\n' "$enhanced_num" "$enhanced_url" > enhanced.env
sed -i "s/^ARG DATA_VER=.*/ARG DATA_VER=$data/" Dockerfile
