// 計算ロジックのテスト。期待値は、誤差の出ない分数の計算（Python）で求めた。
import 'package:dqw_damage_calc/damage_calc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('攻撃力UP: 1段階につき+20%、3段階で頭打ち', () {
    expect([for (int s = 0; s <= 5; s++) calcBuffedAtk(1000, s)],
        [1000, 1200, 1400, 1600, 1600, 1600]);
  });

  test('基礎ダメージ: 攻撃力と守備力を別々に切り捨て、最小は1', () {
    expect(calcBase(1201, 403), 500); // 600 - 100
    expect(calcBase(100, 1500), 1);
  });

  test('最終ダメージ: SPEC.md のギガスラの例', () {
    expect(calcFinal(194, 230, [39, 40, 0], 150), 1302);
  });

  test('会心・超会心: ケキちゃんがあればさらに×1.4', () {
    expect(calcCrit(1000), 1600);
    expect(calcSuper(1000), 2500);
    expect(calcCrit(1000, keki: true), 2240);
    expect(calcSuper(1000, keki: true), 3500);
  });

  test('乱数の幅は94%〜106%', () {
    expect([calcMin(1302), calcMax(1302)], [1223, 1380]);
  });

  // 小数のまま計算すると、どれも1小さくなる値
  test('割り切れる値が、小数の誤差で1小さくならない', () {
    expect(calcBuffedAtk(45, 2), 63);
    expect(calcFinal(210, 485, [0, 0, 0], 200), 2037);
    expect(calcFinal(335, 280, [0, 0, 0], 200), 1876);
    expect(calcCrit(225, keki: true), 504);
    expect(calcSuper(18, keki: true), 63);
    expect(calcMin(2150), 2021);
  });
}
