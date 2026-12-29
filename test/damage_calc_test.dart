// 計算のテスト。期待値は、誤差の出ない分数の計算（Python）で求めた。
import 'package:dqw_damage_calc/damage_calc.dart';
import 'package:dqw_damage_calc/effects.dart';
import 'package:flutter_test/flutter_test.dart';

/// 攻撃力1000、守備力0（基礎値500）を基準に、一部の効果だけを変えて計算する
DamageResult calc({
  int atk = 1000,
  int def = 0,
  int magic = 0,
  Map<Num, int> nums = const {},
  Map<Bonus, List<int>> bonuses = const {},
  Map<Stage, int> stages = const {},
  Set<Flag> flags = const {},
  Tension tension = Tension.none,
  Tension enemyTension = Tension.none,
  Charge charge = Charge.none,
  ZoneJob? zoneSelf,
  List<ZoneJob?> zoneAllies = const [],
}) =>
    calcDamage(DamageInput(
      atk: atk,
      def: def,
      magic: magic,
      nums: nums,
      bonuses: bonuses,
      stages: stages,
      flags: flags,
      tension: tension,
      enemyTension: enemyTension,
      charge: charge,
      zoneSelf: zoneSelf,
      zoneAllies: zoneAllies,
    ));

void main() {
  test('乱数と会心の幅: 資料の式を手計算した例', () {
    final r = calc(def: 500, nums: {
      Num.skill: 40000,
      Num.weak: 15000,
    }, bonuses: {
      Bonus.slash: [5000],
      Bonus.attr: [6000],
      Bonus.species: [2000],
    });
    expect(r.base, 375);
    expect(r.normal, (min: 6048, mid: 6480, max: 6894));
    expect(r.crit, (min: 9676, mid: 10368, max: 11031));
    expect(r.superCrit, (min: 13910, mid: 16200, max: 18615));
  });

  test('全体・多段の会心は 1.6〜2.0倍', () {
    // 基礎値500の乱数の幅は 467〜532
    expect(calc(flags: {Flag.multiHit}).crit, (min: 747, mid: 900, max: 1064));
  });

  test('ギガスラッシュの例（解説サイトの計算例と同じ1,302）', () {
    final r = calc(atk: 388, nums: {
      Num.skill: 23000,
      Num.weak: 15000,
    }, bonuses: {
      Bonus.slash: [3900],
      Bonus.attr: [4000],
    });
    expect(r.normal.mid, 1302);
  });

  group('攻撃力と守備力', () {
    test('基礎値は、引き算のあとで1回だけ切り捨てる', () {
      expect(calc(atk: 1000, def: 403).base, 399); // 500 - 100.75
      expect(calc(atk: 1001, def: 401).base, 400); // 500.5 - 100.25
    });

    test('段階と竜の血、レベルアップは足し算', () {
      expect(calc(stages: {Stage.atk: 3}).base, 800);
      expect(calc(stages: {Stage.atk: 1, Stage.dragonBlood: 5}).base, 900);
      // 1.04^10 = 1.480… → 1.48倍
      expect(calc(stages: {Stage.atk: 1, Stage.levelUp: 10}).base, 840);
    });

    test('攻魔複合と剣魔合一は、攻撃魔力を1回分ずつ足す', () {
      expect(calc(magic: 600).base, 500);
      expect(calc(magic: 600, flags: {Flag.magicCombo}).base, 800);
      expect(calc(magic: 600, flags: {Flag.magicCombo, Flag.swordMagic}).base, 1100);
    });

    test('守備力の変化、熟睡、直撃、レベルダウン', () {
      expect(calc(def: 1000, stages: {Stage.def: -2}).base, 350);
      expect(calc(def: 1000, stages: {Stage.def: -2}, flags: {Flag.sleep}).base, 425);
      expect(calc(def: 1000, flags: {Flag.directHit}).base, 500);
      // 0.96^2 = 0.9216 → 93%
      expect(calc(def: 1000, stages: {Stage.enemyLevelDown: 2}).base, 267);
    });

    test('攻撃力不足: 攻撃力×1.75 が守備力以下になると、別の式になる', () {
      expect(calc(def: 1749).atkShort, false);
      final short = calc(def: 1750);
      expect(short.atkShort, true);
      expect(short.normal, (min: 0, mid: 31, max: 62)); // 0〜1000/16
      expect(calc(def: 1996).normal.max, 62);
      expect(calc(def: 1997).normal, (min: 0, mid: 0, max: 1));
    });
  });

  group('補正の重なり方', () {
    test('スキルダメージと斬撃・体技ダメージは、足し合わせて+80%', () {
      expect(calc(stages: {Stage.skillDmg: 2}).normal.mid, 700);
      expect(calc(stages: {Stage.skillDmg: 2, Stage.slashDmg: 2}).normal.mid, 900);
    });

    test('会心ダメージアップは足し算、ひらめきは掛け算。通常には掛からない', () {
      final r = calc(stages: {Stage.flash: 2}, bonuses: {
        Bonus.critDmg: [3000]
      });
      expect(r.normal.mid, 500);
      expect(r.crit.mid, 1710); // 500 × (1.6 + 0.3) × 1.8
    });

    test('痛恨: 魔人なら+100%。数値の入力があれば、足さずにそちらを使う', () {
      expect(calc(flags: {Flag.demonMan}).normal.mid, 500);
      expect(calc(flags: {Flag.demonMan}).crit.mid, 1300); // 500 × (1.6 + 1.0)
      expect(
          calc(flags: {Flag.demonMan}, nums: {Num.painful: 6000}).crit.mid, 1100);
      expect(calc(nums: {Num.painful: 6000}).crit.mid, 1100);
    });

    test('実際のダメージ（NOTES.md の攻撃力1399の記録）が、計算の幅に入る', () {
      DamageResult real([Map<Stage, int> stages = const {}]) => calc(
            atk: 1399,
            def: 1220,
            nums: {Num.skill: 15000},
            bonuses: {
              Bonus.slash: [300, 3300],
              Bonus.species: [1400]
            },
            flags: {Flag.demonMan},
            stages: stages,
          );
      void contains(DamageRange r, int damage) =>
          expect(damage, inInclusiveRange(r.min, r.max));
      contains(real().normal, 961);
      contains(real({Stage.slashDmg: 2}).crit, 3051);
      contains(real({Stage.slashDmg: 2, Stage.skillDmg: 2}).crit, 3591);
    });

    test('実際のダメージ（天超えし竜牙、敵3体）が、根絶やしとマインドの足し算で幅に入る', () {
      DamageRange real(Set<Flag> flags, int mind) => calc(
            atk: 1399,
            def: 1220,
            nums: {Num.skill: 110000},
            bonuses: {
              Bonus.slash: [300, 3300],
              Bonus.species: [1400]
            },
            flags: flags,
            stages: {Stage.uprootMind: mind},
          ).normal;
      final both = real({Flag.uproot}, 3);
      expect(10355, inInclusiveRange(both.min, both.max));
      // どちらか片方だけでは届かない
      expect(real({Flag.uproot}, 0).max, lessThan(10355));
      expect(real({}, 3).max, lessThan(10355));
    });

    test('実際のダメージ（魔剣士）が、剣魔合一とフォースブラストの計算の幅に入る', () {
      // もとのイオ耐性は75%。守備力1240は、実際のダメージから逆算した値
      DamageResult real(int skill, int species, Flag flag) => calc(
            atk: 1173,
            def: 1240,
            magic: 682,
            nums: {Num.skill: skill, Num.weak: 7500},
            bonuses: {
              Bonus.slash: [300, 2900],
              Bonus.attr: [1300, 1400, 1600],
              Bonus.species: [species]
            },
            flags: {flag, Flag.forcedWeak},
          );
      void contains(DamageRange r, List<int> damages) {
        for (final d in damages) {
          expect(d, inInclusiveRange(r.min, r.max));
        }
      }

      contains(real(100000, 900, Flag.swordMagic).normal, [15842, 16434]);
      contains(real(100000, 1400, Flag.swordMagic).superCrit, [41135, 45770]);
      contains(real(130000, 900, Flag.forceBlast).normal, [16291, 16542]);
    });

    test('強制耐性ダウンは、敵の属性耐性に50%を足す', () {
      const f = {Flag.forcedWeak};
      expect(calc(flags: f).normal.mid, 750); // 等倍 → 150%
      expect(calc(flags: f, nums: {Num.weak: 7500}).normal.mid, 625); // 75 → 125%
      expect(calc(flags: f, nums: {Num.weak: 0}).normal.mid, 250); // 無効 → 50%
    });

    test('怒りと激怒は、大きいほうだけ', () {
      expect(calc(flags: {Flag.anger, Flag.fury}).normal.mid, 850);
    });

    test('根絶やし、マインド、武器の効果は、足し合わせて系統の補正に掛ける', () {
      const species = {
        Bonus.species: [2000]
      };
      int mid({Set<Flag> f = const {}, int mind = 0, int weapon = 0}) => calc(
            flags: f,
            stages: {Stage.uprootMind: mind},
            nums: {Num.speciesUp: weapon},
            bonuses: species,
          ).normal.mid;
      expect(mid(f: {Flag.uproot}), 900); // 1 + 4 × 0.2
      expect(mid(mind: 1), 660); // 1 + 1.6 × 0.2
      expect(mid(mind: 3), 780); // 1 + 2.8 × 0.2
      expect(mid(f: {Flag.uproot}, mind: 3, weapon: 4000), 1120); // 1 + 6.2 × 0.2
      // 系統の補正がない敵には効かない
      expect(calc(flags: {Flag.uproot}, stages: {Stage.uprootMind: 3}).normal.mid, 500);
    });

    test('斬撃・体技耐性は、低下が1段階35%、上昇が1段階20%', () {
      expect(calc(stages: {Stage.slashWeaken: 2}).normal.mid, 850);
      expect(calc(stages: {Stage.slashWeaken: -2}).normal.mid, 300);
    });

    test('威圧: 大海の浪漫のときだけ、段階で倍率が変わる', () {
      expect(calc(stages: {Stage.awed: 2}).normal.mid, 500);
      expect(calc(stages: {Stage.awed: 2}, flags: {Flag.romance}).normal.mid, 1000);
      expect(calc(stages: {Stage.awed: 1}, nums: {Num.awedUp: 1000}).normal.mid, 550);
      expect(calc(nums: {Num.awedUp: 1000}).normal.mid, 500);
    });

    test('会心ガードは会心だけ、二刀流は最後に掛けて切り上げ', () {
      final guard = calc(nums: {Num.critGuard: 5000});
      expect(guard.normal.mid, 500);
      expect(guard.crit.mid, 400);
      expect(calc(atk: 1002, nums: {Num.dualWield: 6000}).normal.mid, 301); // 300.6
    });
  });

  group('テンションとゾーン', () {
    test('補正値を1件ずつ1.5倍し、1%未満を切り捨てる', () {
      final r = calc(tension: Tension.sht, bonuses: {
        Bonus.slash: [1500, 1500]
      });
      expect(r.normal.mid, 720); // 15% → 22% が2件で +44%
    });

    test('自分がゾーンなら1.5倍と職業ボーナス。職業ボーナスは1.5倍にしない', () {
      final r = calc(zoneSelf: ZoneJob.godHand, bonuses: {
        Bonus.slash: [2000]
      });
      expect(r.normal.mid, 1400); // 1 + 0.3 + 1.5
    });

    test('ゾーンとテンションは重ならず、高いほう', () {
      DamageResult zone(Tension t) => calc(zoneSelf: ZoneJob.other, tension: t, bonuses: {
            Bonus.slash: [2000]
          });
      expect(zone(Tension.t20).normal.mid, 650);
      expect(zone(Tension.sht).normal.mid, 650);
      expect(zone(Tension.slt).normal.mid, 650);
    });

    test('違う職業は足し合わせ、同じ職業は1回だけ', () {
      expect(
          zoneBonus(ZoneJob.demonMan,
              [ZoneJob.demonMan, ZoneJob.archMage, ZoneJob.archMage])[ZoneType.crit],
          299);
      expect(zoneBonus(null, [ZoneJob.dragon, null, ZoneJob.godHand])[ZoneType.slash], 90);
    });

    test('味方だけがゾーンなら、補正値は1.5倍にならない', () {
      final r = calc(zoneAllies: [ZoneJob.dragon], bonuses: {
        Bonus.slash: [2000]
      });
      expect(r.normal.mid, 825); // 1 + 0.2 + 0.45
    });

    test('属性フォース中は、装備などの補正とゾーンが半分', () {
      final r = calc(zoneSelf: ZoneJob.magicKnight, flags: {
        Flag.force
      }, bonuses: {
        Bonus.attr: [4000]
      });
      expect(r.normal.mid, 1025); // 1 + 0.2 × 1.5 + 0.75
    });

    test('敵のテンションは、弱点を減らし、耐性を強める', () {
      DamageResult enemy(int weak) =>
          calc(enemyTension: Tension.sht, nums: {Num.weak: weak});
      expect(enemy(15000).normal.mid, 625); // 150% → 125%
      expect(enemy(5000).normal.mid, 125); // 50% → 25%
      expect(enemy(10000).normal.mid, 500);
    });
  });

  test('段階の上限: 限界突破で3になるのは、攻撃力と斬撃・体技ダメージだけ', () {
    expect([for (final s in [Stage.atk, Stage.slashDmg, Stage.skillDmg, Stage.flash]) s.maxFor(false)],
        [2, 2, 2, 2]);
    expect([for (final s in [Stage.atk, Stage.slashDmg, Stage.skillDmg, Stage.flash]) s.maxFor(true)],
        [3, 3, 2, 2]);
  });
}
