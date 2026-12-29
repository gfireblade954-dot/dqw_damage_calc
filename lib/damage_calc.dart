/// ダメージの計算。Flutter に依存しないので、画面なしでテストできる。
///
/// 切り捨ての直前に小数の誤差が出ると、結果が1ずれることがある。
/// そのため、% は 0.01% を1とする整数（以下「bp」）で持ち、BigInt の分数で計算する。
library;

import 'effects.dart';

/// 100% を表す bp
const int full = 10000;

/// 1回分の計算に使う入力。書かなかった項目は「効果なし」になる
class DamageInput {
  const DamageInput({
    required this.atk,
    required this.def,
    this.magic = 0,
    this.nums = const {},
    this.bonuses = const {},
    this.stages = const {},
    this.flags = const {},
    this.tension = Tension.none,
    this.enemyTension = Tension.none,
    this.charge = Charge.none,
    this.zoneSelf,
    this.zoneAllies = const [],
  });

  final int atk;
  final int def;
  final int magic;

  /// % の入力（bp）。atk、def、magic は上の項目を使う
  final Map<Num, int> nums;
  final Map<Bonus, List<int>> bonuses;
  final Map<Stage, int> stages;
  final Set<Flag> flags;
  final Tension tension;
  final Tension enemyTension;
  final Charge charge;

  /// ゾーンに入っている職業。null ならゾーンではない
  final ZoneJob? zoneSelf;
  final List<ZoneJob?> zoneAllies;
}

/// ダメージの幅。mid は、乱数の足し引きがなく、会心の倍率が中央のときの値
typedef DamageRange = ({int min, int mid, int max});

typedef DamageResult = ({
  int base,
  bool atkShort, // 攻撃力不足で、別の式になっている
  DamageRange normal,
  DamageRange crit,
  DamageRange superCrit,
});

/// 補正値に掛ける倍率（%）。自分がゾーンなら1.5倍で、テンションとは高いほうを使う
int allyRate(DamageInput i) =>
    i.zoneSelf != null && i.tension.ally < 150 ? 150 : i.tension.ally;

/// ゾーンの職業ボーナスの合計（%）。同じ職業は1回だけで、自分の分を優先する
Map<ZoneType, int> zoneBonus(ZoneJob? self, List<ZoneJob?> allies) {
  final sum = {for (final t in ZoneType.values) t: 0};
  if (self != null) sum[self.type] = self.type.self;
  for (final job in allies.nonNulls.toSet()) {
    if (job != self) sum[job.type] = sum[job.type]! + job.type.ally;
  }
  return sum;
}

DamageResult calcDamage(DamageInput i) {
  // ── 入力を読む小さな関数。効果量はどれも bp で返す ──
  int st(Stage s) => i.stages[s] ?? 0;
  int stBp(Stage s) => s.pct(st(s)) * 100;
  bool on(Flag f) => i.flags.contains(f);
  int flBp(Flag f) => on(f) ? f.pct * 100 : 0;
  int num(Num n, [int empty = 0]) => i.nums[n] ?? empty;

  // テンションの倍率を1件ずつ掛け、1%未満を切り捨てる。等倍なら入力のまま使う
  int scaled(int bp, int rate) => rate == 100 ? bp : bp * rate ~/ full * 100;
  final rate = allyRate(i);
  final half = on(Flag.force);
  int bonus(Bonus b) => (i.bonuses[b] ?? const []).fold(0, (sum, v) {
        // 属性フォース中は、②の装備などの補正が半分（1%未満切り捨て）
        final bp = b == Bonus.attr && half ? v ~/ 200 * 100 : v;
        return sum + scaled(bp, rate);
      });
  final zone = zoneBonus(i.zoneSelf, i.zoneAllies);

  // ── 攻撃力と守備力（どちらも100倍した整数） ──
  final lvUp = _powPct(104, st(Stage.levelUp), ceil: false);
  int leveled(int v) => v * lvUp ~/ 100;
  // 攻魔複合と剣魔合一は、それぞれ攻撃魔力を1回分足す
  final magicTimes = (on(Flag.magicCombo) ? 1 : 0) + (on(Flag.swordMagic) ? 1 : 0);
  final atk = i.atk * (Stage.atk.pct(st(Stage.atk)) + stBp(Stage.dragonBlood) ~/ 100) +
      leveled(i.atk) * 100 +
      leveled(i.magic) * magicTimes * 100;

  final lvDown = _powPct(96, st(Stage.enemyLevelDown), ceil: true);
  var def = (i.def * lvDown ~/ 100) * 100 + i.def * Stage.def.pct(st(Stage.def));
  if (on(Flag.sleep)) def ~/= 2;
  if (on(Flag.directHit) || def < 0) def = 0;

  // ── 基礎値と乱数 ──
  final base = ((2 * atk - def) / 400).floor(); // 攻撃力/2 - 守備力/4
  final atkShort = atk * 175 <= def * 100; // 攻撃力×1.75 ≦ 守備力
  final int lo, mid, hi;
  if (!atkShort) {
    final low = base - (base + 15) ~/ 16 - 1; // base + floor(-base/16 - 1)
    lo = low < 0 ? 0 : low;
    mid = base;
    hi = base + base ~/ 16 + 1;
  } else {
    lo = 0;
    hi = atk * 2 - 400 < def ? 1 : atk ~/ 1600; // 攻撃力/16
    mid = hi ~/ 2;
  }

  // ── 補正値1（Rp）。会心は最後に行ごとに掛ける ──
  final anger = on(Flag.fury) ? flBp(Flag.fury) : flBp(Flag.anger); // 同時には掛からない
  final slash = bonus(Bonus.slash) +
      stBp(Stage.skillDmg) +
      stBp(Stage.slashDmg) +
      stBp(Stage.knight) +
      num(Num.slashOther) +
      flBp(Flag.cheer) +
      flBp(Flag.critStance) +
      anger +
      flBp(Flag.demon) +
      zone[ZoneType.slash]! * 100;
  final zoneAttr = zone[ZoneType.attr]!;
  final attr = bonus(Bonus.attr) +
      (half ? zoneAttr ~/ 2 : zoneAttr) * 100 +
      stBp(Stage.forceCharge) +
      flBp(Flag.forceBurst) +
      flBp(Flag.attrBurst) +
      flBp(Flag.forceBlast);
  final species = bonus(Bonus.species) + num(Num.bond);
  final speciesUp =
      flBp(Flag.uproot) + stBp(Stage.uprootMind) + num(Num.speciesUp);

  // 敵の耐性は、100% からの差にテンションの倍率を掛ける（弱点と耐性で向きが逆）
  int resist(int bp) {
    final diff = bp - full;
    final e = i.enemyTension.enemy;
    return full + scaled(diff, diff > 0 ? 100 - e : 100 + e);
  }

  final awed = st(Stage.awed);
  final romance = on(Flag.romance);
  final awedRate = (romance ? const [100, 150, 200, 300][awed] : 100) * 100 +
      (romance ? num(Num.romanceUp) : 0) +
      (awed > 0 ? num(Num.awedUp) : 0);

  final rp = _Rate()
    ..mul(resist(num(Num.weak, full) + flBp(Flag.forcedWeak)))
    ..mul(resist(num(Num.slashResist, full)))
    ..mul(num(Num.skill, full))
    ..mul(full + slash)
    ..mul(full + attr)
    // 根絶やし系と武器の効果は、足し合わせて系統の補正に掛ける:
    // 100% + (100% + 根絶やし + マインド + 武器) × 系統
    ..mul(full * full + (full + speciesUp) * species, full * full)
    ..mul(full +
        stBp(Stage.slashWeaken) +
        stBp(Stage.weakness) +
        stBp(Stage.despair) +
        stBp(Stage.freeze))
    ..mul(full - num(Num.slashHard))
    ..mul(full + stBp(Stage.attrWeaken))
    ..mul(full + stBp(Stage.allAttrWeaken))
    ..mul(full - num(Num.attrHard))
    ..mul(full + stBp(Stage.karma) + flBp(Flag.karmaMax))
    ..mul(awedRate)
    ..mul(full + bonus(Bonus.target));

  // ── 補正値2〜5。会心ガードは会心のときだけ掛ける ──
  _Rate finish(bool isCrit) => _Rate()
    ..mul(full + num(Num.skillUp))
    ..mul(i.charge.pct * 100)
    ..mul(on(Flag.guard) ? full ~/ 2 : full)
    ..mul(isCrit ? full - num(Num.critGuard) : full);
  final dual = _Rate()..mul(num(Num.dualWield, full));

  int damage(int x, int? critPct) {
    final r = rp.copy();
    if (critPct != null) {
      r
        ..mul(full + stBp(Stage.flash))
        ..mul(critPct * 100 +
            bonus(Bonus.critDmg) +
            zone[ZoneType.crit]! * 100 +
            // 痛恨は、数値の入力があればそれを使い、空欄なら魔人のチェックで決める
            num(Num.painful, flBp(Flag.demonMan)));
    }
    return dual.ceil(finish(critPct != null).floor(r.floor(BigInt.from(x)))).toInt();
  }

  DamageRange range([int? low, int? middle, int? high]) =>
      (min: damage(lo, low), mid: damage(mid, middle), max: damage(hi, high));

  return (
    base: base < 0 ? 0 : base,
    atkShort: atkShort,
    normal: range(),
    crit: on(Flag.multiHit) ? range(160, 180, 200) : range(160, 160, 160),
    superCrit: range(230, 250, 270),
  );
}

/// (pct/100)^n を%にした整数。1%未満は切り捨て（ceil なら切り上げ）
int _powPct(int pct, int n, {required bool ceil}) {
  final num = BigInt.from(pct).pow(n) * BigInt.from(100);
  final den = BigInt.from(100).pow(n);
  return ((ceil ? num + den - BigInt.one : num) ~/ den).toInt();
}

/// 掛け合わせた倍率を、誤差の出ない分数で持つ
class _Rate {
  BigInt _num = BigInt.one;
  BigInt _den = BigInt.one;

  /// 倍率を掛ける。マイナスになる倍率は0とみなす
  void mul(int num, [int den = full]) {
    _num *= BigInt.from(num < 0 ? 0 : num);
    _den *= BigInt.from(den);
  }

  _Rate copy() => _Rate()
    .._num = _num
    .._den = _den;

  BigInt floor(BigInt x) => x * _num ~/ _den;
  BigInt ceil(BigInt x) => (x * _num + _den - BigInt.one) ~/ _den;
}
