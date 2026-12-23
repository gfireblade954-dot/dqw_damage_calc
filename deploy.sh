#!/bin/bash
# GitHub Pages へのデプロイ。最後に git push まで実行する
set -e
cd "$(dirname "$0")"

# Flutter は Puro 経由で実行する
flutter() { "$HOME/.puro/bin/puro" flutter "$@"; }

# 静的解析とテスト。どちらかが失敗したら、ここで止まる
flutter analyze
flutter test

# Flutter web ビルド（GitHub Pages 用の base-href を指定）
flutter build web --release --base-href /dqw_damage_calc/

# build/web の中身を docs フォルダにコピー
rm -rf docs
cp -r build/web docs

# docs に差分がなければ、commit も push もせずに終わる
git add docs
if git diff --cached --quiet -- docs; then
  echo "docs に差分がないため、デプロイせずに終了します"
  exit 0
fi

# Git コミットと push（コミットするのは docs だけ）
git commit -m "deploy" -- docs
git push
