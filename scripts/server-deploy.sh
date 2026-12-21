#!/usr/bin/env bash
# Chạy TRÊN SERVER:  cd ~/micc-deploy && bash deploy.sh        (thêm -n để chạy thử, không ghi gì)
# Kéo bản build mới nhất ở nhánh `deploy` rồi đồng bộ sang thư mục web.
# File này được scripts/publish-deploy.sh chép vào nhánh deploy thành deploy.sh. Sửa ở scripts/server-deploy.sh.
# Bọc trong hàm: bash đọc hết hàm trước khi chạy, nên `git reset` có ghi đè chính file này cũng không sao.
main() {
  set -euo pipefail
  local DRY=""
  [ "${1:-}" = "-n" ] && DRY="n"

  cd "$(dirname "$0")"

  # Thư mục web trên hosting. Đặt WEB=... trước lệnh để chỉ định chỗ khác.
  WEB="${WEB:-$HOME/vinhomeshaivanbaydanang.vn}"
  # Chốt an toàn: chỉ đồng bộ (có xóa file) vào thư mục đang có token thật api/config.local.php
  if [ ! -f "$WEB/api/config.local.php" ] || [ "$(cd "$WEB" && pwd)" = "$(cd "$HOME" && pwd)" ]; then
    echo "DỪNG: $WEB không phải thư mục web (thiếu api/config.local.php)." >&2
    exit 1
  fi

  echo "→ Kéo bản build mới nhất..."
  git fetch -q --depth 1 origin deploy
  git reset -q --hard origin/deploy
  echo "  $(git log -1 --format='%s (%cr)')"

  echo "→ Đồng bộ sang $WEB ${DRY:+(CHẠY THỬ, không ghi gì)}"
  local log; log="$(mktemp)"
  rsync -a${DRY} --delete --itemize-changes \
    --exclude '.git' --exclude 'deploy.sh' --exclude 'api/config.local.php' \
    --exclude '.well-known' --exclude 'cgi-bin' --exclude 'error_log' \
    ./ "$WEB"/ > "$log"
  sed -n 's/^\*deleting */  xóa: /p; s/^>f[^ ]* */  cập nhật: /p' "$log"
  rm -f "$log"

  if [ -n "$DRY" ]; then
    echo "Chạy thử xong. Bỏ -n để deploy thật."
  else
    echo "✓ Deploy xong."
  fi
}
main "$@"
exit
