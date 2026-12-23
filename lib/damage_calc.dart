/// ダメージの計算。Flutter に依存しないので、画面なしでテストできる。
///
/// 切り捨ての直前に小数の誤差が出ると、結果が1小さくなることがある
/// （例: 45 × 1.4 = 62.99…）。そのため、倍率は % の整数で計算する。
library;

/// 攻撃力UP の最大段階（+60%）
const int maxAttackUpStage = 3;

/// 攻撃力UP を反映した攻撃力。1段階につき +20%、最大3段階
int calcBuffedAtk(int atk, int stage) =>
    atk * (100 + 20 * stage.clamp(0, maxAttackUpStage)) ~/ 100;

/// 基礎ダメージ = floor(攻撃力/2) - floor(守備力/4)、最小1
int calcBase(int atk, int def) {
  final v = (atk ~/ 2) - (def ~/ 4);
  return v < 1 ? 1 : v;
}

/// 最終ダメージ
/// - skillPct: スキル倍率%（230入力 → ×2.30）
/// - bonusPcts: ①②③ 各カテゴリの合計ボーナス%（(100+合計)/100 を乗算）
/// - weakPct:  ④弱点%（150入力 → ×1.50、空欄=100）
int calcFinal(int base, double skillPct, List<double> bonusPcts, double weakPct) {
  double d = base * skillPct / 100.0;
  for (final b in bonusPcts) {
    d *= (100.0 + b) / 100.0;
  }
  d *= weakPct / 100.0;
  // 入力が小数のこともあるので、ここは小数のまま計算し、誤差の分だけ足して切り捨てる
  return (d + 1e-6).floor();
}

/// 会心ダメージ = floor(最終 × 1.60)。ケキちゃんがあれば、さらに ×1.4
int calcCrit(int finalDmg, {bool keki = false}) => _critical(finalDmg, 160, keki);

/// 超会心ダメージ = floor(最終 × 2.50)。ケキちゃんがあれば、さらに ×1.4
int calcSuper(int finalDmg, {bool keki = false}) => _critical(finalDmg, 250, keki);

int _critical(int finalDmg, int pct, bool keki) =>
    finalDmg * pct * (keki ? 140 : 100) ~/ 10000;

/// 乱数の幅（最小94%〜最大106%）
int calcMin(int finalDmg) => finalDmg * 94 ~/ 100;
int calcMax(int finalDmg) => finalDmg * 106 ~/ 100;
