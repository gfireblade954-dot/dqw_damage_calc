// 画面のテスト。入力から表示までがつながっていることを確かめる。
import 'package:dqw_damage_calc/effects.dart';
import 'package:dqw_damage_calc/main.dart';
import 'package:dqw_damage_calc/row_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 3行のカードがすべて収まる大きさの画面で開く
  Future<void> open(WidgetTester tester, {double width = 1500}) async {
    tester.view.physicalSize = Size(width, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
  }

  Future<void> enter(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  // 1行目の 攻撃力・守備力・スキル倍率 を入力する（基礎500、通常1000になる値）
  Future<void> fillFirstRow(WidgetTester tester) async {
    await enter(tester, '0-atk', '1200');
    await enter(tester, '0-def', '400');
    await enter(tester, '0-skill', '200');
  }

  const guide = '攻撃力・守備力・スキル倍率を入力';

  testWidgets('入力すると、通常・会心・超会心と、それぞれの幅を表示する', (tester) async {
    await open(tester);
    expect(find.text(guide), findsNWidgets(3));

    await fillFirstRow(tester);
    expect(find.text('1,000'), findsOneWidget);
    expect(find.text('934 〜 1,064'), findsOneWidget);
    expect(find.text('1,600'), findsOneWidget);
    expect(find.text('2,500'), findsOneWidget);
    expect(find.text('2,148 〜 2,872'), findsOneWidget);
  });

  testWidgets('バフ武器を押すと段階が入り、−ボタンで戻せる', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tap(tester, '0-妖精の円月輪');
    expect(find.text('1,400'), findsOneWidget);
    await tap(tester, '0-ラーミアのムチ');
    expect(find.text('1,800'), findsOneWidget); // 足し合わせて+80%
    await tap(tester, '0-slashDmg-dec');
    expect(find.text('1,600'), findsOneWidget);
  });

  testWidgets('魔人を選ぶと会心に+100%、痛恨の数値を入れるとそちらを使う', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tap(tester, '0-demonMan');
    expect(find.text('1,000'), findsOneWidget); // 通常は変わらない
    expect(find.text('2,600'), findsOneWidget); // 会心 1.6+1.0
    expect(find.text('3,500'), findsOneWidget); // 超会心 2.5+1.0
    await tap(tester, '0-details');
    await enter(tester, '0-painful', '60');
    expect(find.text('2,200'), findsOneWidget); // 会心 1.6+0.6
  });

  testWidgets('根絶やしのボタンとマインドの選択が、系統の補正に掛かる', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await enter(tester, '0-species-0', '20');
    await tap(tester, '0-details');
    await tap(tester, '0-uproot');
    expect(find.text('1,800'), findsOneWidget); // 1000 × (1 + 4 × 0.2)
    await tap(tester, '0-uprootMind');
    await tester.tap(find.text('+180%').last);
    await tester.pumpAndSettle();
    expect(find.text('2,160'), findsOneWidget); // 1000 × (1 + 5.8 × 0.2)
    expect(find.text('詳細（2件設定中）'), findsOneWidget);
  });

  testWidgets('強制耐性ダウンを選ぶと、④に50%を足す', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await enter(tester, '0-weak', '75');
    expect(find.text('750'), findsOneWidget);
    await tap(tester, '0-forcedWeak');
    expect(find.text('1,250'), findsOneWidget); // 1000 × 1.25
  });

  testWidgets('ゾーンの職業を選ぶと、効果の説明とダメージに反映する', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tap(tester, '0-zone-0');
    await tester.tap(find.text('ゴッドハンド').last);
    await tester.pumpAndSettle();
    expect(find.text('ゾーンの効果: 補正値×1.5 / ①+150%'), findsOneWidget);
    expect(find.text('2,500'), findsOneWidget); // 通常 1000 × 2.5
  });

  testWidgets('詳細は、畳んだままでも設定中の件数が分かる', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tap(tester, '0-details');
    await tap(tester, '0-cheer');
    expect(find.text('1,800'), findsOneWidget);
    await enter(tester, '0-dualWield', '60');
    expect(find.text('1,080'), findsOneWidget);
    await tester.ensureVisible(find.text('詳細（2件設定中）'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('詳細（2件設定中）'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('0-cheer')), findsNothing);
    expect(find.text('詳細（2件設定中）'), findsOneWidget);
  });

  testWidgets('隣の行へコピーし、全クリアで消える', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tester.tap(find.text('行2へコピー'));
    await tester.pump();
    expect(find.text('1,000'), findsNWidgets(2));

    await tester.tap(find.text('全クリア'));
    await tester.pump();
    expect(find.text(guide), findsNWidgets(3));
  });

  testWidgets('スマホの幅でも、詳細を開いてはみ出さない', (tester) async {
    await open(tester, width: 360);
    await fillFirstRow(tester);
    await tap(tester, '0-details');
    expect(tester.takeException(), isNull);
  });

  group('RowInput', () {
    test('コピーは全項目を写し、元の行とは独立している。クリアで初期値に戻る', () {
      final a = RowInput(), b = RowInput();
      for (final n in Num.values) {
        a.nums[n]!.text = '10';
      }
      for (final x in Bonus.values) {
        a.bonuses[x]!.first.text = '10';
      }
      a.flags.addAll(Flag.values);
      for (final s in Stage.values) {
        a.addStage(s, 1);
      }
      a
        ..critType = CritType.crit
        ..tension = Tension.t5
        ..enemyTension = Tension.t5
        ..charge = Charge.kiai
        ..zone[1] = ZoneJob.ninja
        ..presetIdx = 1;
      final count = a.detailCount;
      expect(count, greaterThan(0));

      b.copyFrom(a);
      expect(b.detailCount, count);
      expect(b.calc(), a.calc());
      expect([b.critType, b.tension, b.zone[1], b.presetIdx],
          [CritType.crit, Tension.t5, ZoneJob.ninja, 1]);

      a.clear();
      expect(a.detailCount, 0);
      expect(a.calc(), isNull);
      expect([a.critType, a.tension, a.zone[1], a.presetIdx],
          [CritType.none, Tension.none, null, null]);
      expect(b.detailCount, count);
      expect(b.stages[Stage.atk], 1);
    });

    test('限界突破: 3段階まで上がり、外すと2段階に戻る', () {
      final r = RowInput()..addStage(Stage.atk, 5);
      expect(r.stages[Stage.atk], 2);
      r
        ..setFlag(Flag.limitBreak, true)
        ..addStage(Stage.atk, 5);
      expect(r.stages[Stage.atk], 3);
      r.setFlag(Flag.limitBreak, false);
      expect(r.stages[Stage.atk], 2);
    });
  });
}
