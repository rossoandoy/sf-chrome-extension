#!/bin/bash
# sf-chrome-extension スキルを ~/.claude/skills/ にインストール
#
# 使い方:
#   git clone https://github.com/rossoandoy/sf-chrome-extension.git
#   cd sf-chrome-extension
#   bash install.sh

set -euo pipefail

SKILL_NAME="sf-chrome-extension"
SKILL_DIR="$HOME/.claude/skills/$SKILL_NAME"
REPO_DIR="$(cd "$(dirname "$0")" && pwd)/skills/$SKILL_NAME"

if [ ! -d "$REPO_DIR" ]; then
  echo "エラー: $REPO_DIR が見つかりません"
  exit 1
fi

if [ -L "$SKILL_DIR" ]; then
  echo "既存のシンボリックリンクを削除: $SKILL_DIR"
  rm "$SKILL_DIR"
elif [ -d "$SKILL_DIR" ]; then
  echo "既存のスキルディレクトリをバックアップ: ${SKILL_DIR}.bak"
  mv "$SKILL_DIR" "${SKILL_DIR}.bak"
fi

mkdir -p "$(dirname "$SKILL_DIR")"
ln -s "$REPO_DIR" "$SKILL_DIR"
echo "インストール完了: $SKILL_DIR -> $REPO_DIR"
echo ""
echo "Claude Code で /sf-chrome-extension を実行してスキルを使えます。"
echo "アップデートは git pull するだけで反映されます。"
