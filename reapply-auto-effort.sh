#!/usr/bin/env bash
set -euo pipefail

INSTALLED="/Users/leox/.gemini/config/plugins/agy-powertools"
REPO_DIR="/Users/leox/.gemini/antigravity/scratch/agy-powertools"
FEATURE_BRANCH="feat/auto-reasoning-effort"

if grep -q "betaAutoEffort" "$INSTALLED/lib/settings.mjs" 2>/dev/null; then
  echo "已内置，无需补"
  exit 0
fi

VERSION=$(node -e "console.log(JSON.parse(require('fs').readFileSync('$INSTALLED/package.json','utf8')).version || '')")
if [ -z "$VERSION" ]; then
  echo "无法读取已安装的 agy-powertools 版本"
  exit 1
fi

cd "$REPO_DIR"
git fetch upstream --tags

BASE_REF="v${VERSION}"
if ! git rev-parse "$BASE_REF" >/dev/null 2>&1; then
  BASE_REF="upstream/main"
fi

TMP_WT=$(mktemp -d /tmp/agy-reapply-XXXXXX)
cleanup() {
  git worktree remove --force "$TMP_WT" >/dev/null 2>&1 || rm -rf "$TMP_WT"
}
trap cleanup EXIT

git worktree add --detach "$TMP_WT" "$BASE_REF" >/dev/null 2>&1
cd "$TMP_WT"

if ! git merge --no-commit --no-ff "origin/$FEATURE_BRANCH" >/dev/null 2>&1; then
  git merge --abort >/dev/null 2>&1 || true
  echo "上游改动冲突，需要更新分支"
  exit 1
fi

CHANGED=$(cd "$REPO_DIR" && git diff --name-only upstream/main..."origin/$FEATURE_BRANCH" | grep -v '^tests/' || true)
for f in $CHANGED; do
  if [ -f "$TMP_WT/$f" ]; then
    mkdir -p "$(dirname "$INSTALLED/$f")"
    perl -pe 's/\r?\n/\r\n/' "$TMP_WT/$f" > "$INSTALLED/$f"
    case "$f" in
      *.js|*.mjs) node --check "$INSTALLED/$f" ;;
    esac
  fi
done

echo "完成，请 Cmd+R 刷新 Antigravity"
