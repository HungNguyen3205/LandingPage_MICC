#!/usr/bin/env bash
# Build trang và đẩy bản build lên nhánh `deploy` của origin, để server chỉ cần `git pull` (không cần Node trên hosting).
# Chạy từ thư mục gốc dự án:  bash scripts/publish-deploy.sh
# File token api/config.local.php KHÔNG BAO GIỜ được đưa lên nhánh deploy (repo công khai) — server giữ bản riêng.
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"

if [ -n "$(git status --porcelain)" ]; then
  echo "Còn thay đổi chưa commit. Commit (và push main) trước rồi chạy lại." >&2
  exit 1
fi

SRC_SHA="$(git rev-parse --short HEAD)"
npm run build
rm -f dist/api/config.local.php

WT="$(mktemp -d)"
cleanup() { git worktree remove --force "$WT" >/dev/null 2>&1 || true; }
trap cleanup EXIT

git fetch -q origin
if git ls-remote --exit-code --heads origin deploy >/dev/null 2>&1; then
  git worktree add -q -B deploy "$WT" origin/deploy
else
  git worktree add -q --detach "$WT"
  git -C "$WT" checkout -q --orphan deploy
fi

# Thay toàn bộ nội dung nhánh bằng dist/ mới (kể cả file ẩn .htaccess)
git -C "$WT" rm -rqf --ignore-unmatch . >/dev/null
cp -r dist/. "$WT"/
rm -f "$WT/api/config.local.php"
# Script chạy trên server: cd ~/micc-deploy && bash deploy.sh (rsync bỏ qua file này, không lên thư mục web)
cp scripts/server-deploy.sh "$WT/deploy.sh"

if git -C "$WT" ls-files --others --cached | grep -q "config.local.php"; then
  echo "DỪNG: config.local.php lọt vào nhánh deploy." >&2
  exit 1
fi

git -C "$WT" add -A
if git -C "$WT" diff --cached --quiet; then
  echo "Bản build không đổi so với nhánh deploy, không cần đẩy."
  exit 0
fi
git -C "$WT" commit -q -m "Build từ main@${SRC_SHA}"
git -C "$WT" push -q origin HEAD:deploy
echo "Đã đẩy bản build main@${SRC_SHA} lên origin/deploy."
