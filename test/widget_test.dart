// 画面のテスト。入力から表示までがつながっていることを確かめる。
import 'package:dqw_damage_calc/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 3行のカードがすべて収まる大きさの画面で開く
  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp());
  }

  // 1行目の 攻撃力・守備力・スキル倍率 を入力する（基礎500、最終1000になる値）
  Future<void> fillFirstRow(WidgetTester tester) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '1200');
    await tester.enterText(fields.at(1), '400');
    await tester.enterText(fields.at(2), '200');
    await tester.pump();
  }

  const guide = '攻撃力・守備力・スキル倍率を入力';

  testWidgets('入力すると、最終ダメージ・乱数の幅・会心を表示する', (tester) async {
    await open(tester);
    expect(find.text(guide), findsNWidgets(3));

    await fillFirstRow(tester);
    expect(find.text('1,000'), findsOneWidget);
    expect(find.text('最小 940 〜 最大 1,060'), findsOneWidget);
    expect(find.text('1,600'), findsOneWidget);
    expect(find.text('2,500'), findsOneWidget);
  });

  testWidgets('妖精の円月輪とラーミアのムチは、両方選んでも+40%のまま', (tester) async {
    await open(tester);
    await fillFirstRow(tester);
    await tester.tap(find.text('妖精の円月輪').first);
    await tester.pump();
    expect(find.text('1,400'), findsOneWidget);
    await tester.tap(find.text('ラーミアのムチ').first);
    await tester.pump();
    expect(find.text('1,400'), findsOneWidget);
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
}
