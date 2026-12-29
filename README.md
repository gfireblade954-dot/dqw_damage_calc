# DQW ダメージ計算

ドラクエウォークの物理ダメージと攻魔複合ダメージを計算し、3パターンを並べて比べるツールです。

公開ページ: https://gfireblade954-dot.github.io/dqw_damage_calc/

## 機能

- 攻撃力、守備力、スキル倍率などから、通常、会心、超会心のダメージとその幅を計算します。
- バフとデバフの段階、バフ武器、ゾーン、テンション、各種のダメージアップ、弱点と耐性を計算に入れられます。
- 入力した内容を隣の行にコピーして、条件を変えながら比べられます。

計算式は、有志が公開している検証資料などをもとにしています。結果は目安で、ゲーム内のダメージと異なる場合があります。

## 開発

Flutter を Puro 経由で使います。

```bash
~/.puro/bin/puro flutter analyze        # 静的解析
~/.puro/bin/puro flutter test           # テスト
~/.puro/bin/puro flutter run -d chrome  # ローカルで起動
./deploy.sh                             # ビルドして GitHub Pages に公開（push まで実行）
```

仕様は [SPEC.md](SPEC.md) にあります。
