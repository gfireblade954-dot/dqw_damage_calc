/// 1行分の入力。項目は effects.dart の一覧から作るので、
/// 項目を足しても、クリアとコピーの処理を書き足す必要はない。
library;

import 'package:flutter/widgets.dart';

import 'damage_calc.dart';
import 'effects.dart';

/// 画面で選んでいる会心の種類（結果の強調に使う）
enum CritType {
  none('なし'),
  crit('会心'),
  superCrit('超会心');

  const CritType(this.label);
  final String label;
}

class RowInput {
  final Map<Num, TextEditingController> nums = {
    for (final n in Num.values) n: TextEditingController()
  };
  final Map<Bonus, List<TextEditingController>> bonuses = {
    for (final b in Bonus.values) b: [TextEditingController()]
  };
  final Map<Stage, int> stages = {for (final s in Stage.values) s: 0};
  final Set<Flag> flags = {};
  CritType critType = CritType.none;
  Tension tension = Tension.none;
  Tension enemyTension = Tension.none;
  Charge charge = Charge.none;

  /// ゾーンに入っている職業。先頭が自分、残りが味方。null はゾーンではない
  List<ZoneJob?> zone = List.filled(4, null);

  /// 守備力のプリセット（null は未選択か、手で変更したあと）
  int? presetIdx;

  void dispose() {
    for (final c in [...nums.values, ...bonuses.values.expand((l) => l)]) {
      c.dispose();
    }
  }

  void clear() {
    final empty = RowInput();
    copyFrom(empty);
    empty.dispose();
  }

  void copyFrom(RowInput src) {
    for (final n in Num.values) {
      nums[n]!.text = src.nums[n]!.text;
    }
    for (final b in Bonus.values) {
      for (final c in bonuses[b]!) {
        c.dispose();
      }
      bonuses[b] = [
        for (final c in src.bonuses[b]!) TextEditingController(text: c.text)
      ];
    }
    stages.addAll(src.stages);
    flags
      ..clear()
      ..addAll(src.flags);
    critType = src.critType;
    tension = src.tension;
    enemyTension = src.enemyTension;
    charge = src.charge;
    zone = [...src.zone];
    presetIdx = src.presetIdx;
  }

  // ──────────── 段階とバフ武器 ────────────

  int maxOf(Stage s) => s.maxFor(flags.contains(Flag.limitBreak));

  void addStage(Stage s, int n) =>
      stages[s] = (stages[s]! + n).clamp(s.min, maxOf(s));

  /// あり・なしを切り替える。限界突破を外すと、3段階の効果は2段階に戻る
  void setFlag(Flag f, bool on) {
    on ? flags.add(f) : flags.remove(f);
    for (final s in Stage.values) {
      addStage(s, 0);
    }
  }

  /// バフ武器のボタン。限界突破を先に入れてから、段階を足す
  void applyWeapon(BuffWeapon w) {
    if (w.limitBreak) setFlag(Flag.limitBreak, true);
    w.stages.forEach(addStage);
  }

  // ──────────── 計算 ────────────

  /// % の入力を 0.01% 単位の整数にする。空欄や不正な値は null
  static int? _bp(TextEditingController c) {
    final v = double.tryParse(c.text);
    return v == null ? null : (v * 100).round();
  }

  /// 攻撃力、守備力、スキル倍率がそろっていなければ null
  DamageResult? calc() {
    final atk = int.tryParse(nums[Num.atk]!.text);
    final def = int.tryParse(nums[Num.def]!.text);
    final skill = _bp(nums[Num.skill]!);
    if (atk == null || def == null || skill == null) return null;
    if (atk <= 0 || skill <= 0) return null;
    return calcDamage(DamageInput(
      atk: atk,
      def: def,
      magic: int.tryParse(nums[Num.magic]!.text) ?? 0,
      nums: {
        for (final n in Num.values)
          if (n.isPercent) n: ?_bp(nums[n]!)
      },
      bonuses: {
        for (final b in Bonus.values)
          b: [for (final c in bonuses[b]!) _bp(c) ?? 0]
      },
      stages: stages,
      flags: flags,
      tension: tension,
      enemyTension: enemyTension,
      charge: charge,
      zoneSelf: zone.first,
      zoneAllies: zone.sublist(1),
    ));
  }

  /// 「詳細」の中で設定している項目の数。畳んだままでも気づけるように表示する
  int get detailCount =>
      Num.values
          .where((n) => n.section != null && nums[n]!.text.isNotEmpty)
          .length +
      Bonus.values
          .where((b) =>
              b.section != null && bonuses[b]!.any((c) => c.text.isNotEmpty))
          .length +
      stages.entries.where((e) => e.key.section != null && e.value != 0).length +
      flags.where((f) => f.section != null).length +
      (enemyTension != Tension.none ? 1 : 0) +
      (charge != Charge.none ? 1 : 0);
}
