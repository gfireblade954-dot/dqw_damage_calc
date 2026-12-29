/// 効果の一覧。項目、段階の上限、バフ武器、ゾーンの職業などを表で持つ。
/// 計算式は damage_calc.dart にある。出典は NOTES.md を参照。
library;

/// 「詳細」の中の見出し。効果の section が null なら、常に表示する項目
enum Section {
  status('攻撃力・守備力'),
  slash('①に足す効果'),
  attr('②に足す効果'),
  species('③に足す効果'),
  resist('敵の耐性'),
  other('そのほかの倍率'),
  crit('会心'),
  finish('最後に掛ける倍率');

  const Section(this.label);
  final String label;
}

/// 数値の入力欄
enum Num {
  atk('攻撃力', hint: '例: 1200', isPercent: false),
  def('守備力  ※実測推定値', hint: '例: 400', isPercent: false),
  skill('スキル倍率', hint: '例: 230'),
  weak('④ 弱点&耐性（敵側）', hint: '空欄=等倍(100)'),

  magic('攻撃魔力（攻魔複合・剣魔合一）', section: Section.status, isPercent: false),
  slashOther('①その他（テンション対象外）', section: Section.slash),
  bond('なかまモンスターの絆', section: Section.species),
  speciesUp('武器の系統強化（光の大剣など）', hint: '例: 40', section: Section.species),
  slashResist('斬撃・体技耐性', hint: '空欄=等倍(100)', section: Section.resist),
  slashHard('斬撃・体技耐性強化で減る割合', section: Section.resist),
  attrHard('属性耐性強化で減る割合', section: Section.resist),
  romanceUp('大海の浪漫のダメージUP', section: Section.other),
  awedUp('威圧状態の敵へのダメージUP', section: Section.other),
  painful('痛恨の一撃', hint: '空欄=魔人なら100', section: Section.crit),
  critGuard('会心ガードで減る割合', section: Section.crit),
  skillUp('特定スキルのダメージUP', section: Section.finish),
  dualWield('二刀流で残る割合', hint: '空欄=補正なし(100)', section: Section.finish);

  const Num(this.label, {this.hint = '0', this.section, this.isPercent = true});
  final String label;
  final String hint;
  final Section? section;

  /// false なら整数の値（攻撃力など）、true なら %
  final bool isPercent;
}

/// 複数入力できる補正。どれもテンションとゾーンの倍率が掛かる
enum Bonus {
  slash('① 斬撃&体技ダメージアップ'),
  attr('② 属性ダメージアップ'),
  species('③ 系統特効'),
  critDmg('会心ダメージアップ'),
  target('特定の相手へのダメージUP', section: Section.other);

  const Bonus(this.label, {this.section});
  final String label;
  final Section? section;
}

/// 段階のある効果。pct は段階ごとの効果量（%）
enum Stage {
  atk('攻撃力', min: -3, max: 2, limitMax: 3, step: 20),
  def('敵の守備力', min: -3, max: 3, step: 20),
  skillDmg('スキルダメージ', min: -2, max: 2, step: 20),
  slashDmg('斬撃・体技ダメージ', min: -3, max: 2, limitMax: 3, step: 20),
  flash('会心のひらめき', max: 2, step: 40),

  levelUp('レベルアップ', max: 20, section: Section.status),
  dragonBlood('竜の血', max: 5, table: [0, 0, 10, 20, 40, 60], section: Section.status),
  enemyLevelDown('敵のレベルダウン', max: 10, section: Section.status),
  knight('騎士道精神', max: 4, table: [0, 40, 50, 60, 70], section: Section.slash),
  forceCharge('フォースチャージ', max: 6, step: 30, section: Section.attr),

  /// 強化の段階で効果が変わる。画面では一覧から選ぶ
  uprootMind('根絶やしマインド', max: 3, step: 60, section: Section.species),
  slashWeaken('斬撃・体技耐性の低下', min: -3, max: 3, section: Section.resist),
  attrWeaken('属性耐性の低下', min: -3, max: 3, step: 20, section: Section.resist),
  allAttrWeaken('全属性耐性の低下', min: -3, max: 3, step: 20, section: Section.resist),
  weakness('衰弱', max: 3, table: [0, 10, 15, 20], section: Section.resist),
  despair('戦意喪失', max: 3, table: [0, 5, 10, 25], section: Section.resist),
  freeze('凍結', max: 2, table: [0, 10, 15], section: Section.resist),
  karma('因果', max: 6, step: 20, section: Section.other),
  awed('敵の威圧', max: 3, section: Section.other);

  const Stage(this.label,
      {this.min = 0,
      required this.max,
      this.limitMax,
      this.step = 0,
      this.table,
      this.section});
  final String label;
  final int min;
  final int max;

  /// 限界突破中の上限。null なら限界突破の対象外
  final int? limitMax;
  final int step;
  final List<int>? table;
  final Section? section;

  int maxFor(bool limitBreak) => limitBreak ? (limitMax ?? max) : max;

  /// n 段階の効果量（%）
  int pct(int n) {
    // 斬撃・体技耐性だけは、下げると1段階35%、上げると1段階20%
    if (this == Stage.slashWeaken) return n >= 0 ? 35 * n : 20 * n;
    return table?[n] ?? step * n;
  }
}

/// あり・なしの効果。pct は足す効果量（%）
enum Flag {
  limitBreak('限界突破'),
  multiHit('全体・多段の会心（1.6〜2.0倍）'),

  /// 魔人のスキルの会心は痛恨になる。+100% は実際のダメージから逆算した値
  demonMan('魔人（痛恨+100%）', pct: 100),
  force('属性フォース中（②を半分にする）'),

  /// 変異フォースなど。敵の属性耐性に掛けずに足す（実際のダメージで確認）
  forcedWeak('強制耐性ダウン（④に+50%）', pct: 50),

  magicCombo('攻魔複合スキル', section: Section.status),
  swordMagic('剣魔合一', section: Section.status),
  sleep('敵が熟睡（守備力-50%）', section: Section.status),
  directHit('直撃（守備力0）', section: Section.status),
  cheer('おうえん +80%', pct: 80, section: Section.slash),
  critStance('会心必中のかまえ +50%', pct: 50, section: Section.slash),
  anger('怒り +50%', pct: 50, section: Section.slash),
  fury('激怒 +70%', pct: 70, section: Section.slash),
  demon('戦鬼開放 +35%', pct: 35, section: Section.slash),
  forceBurst('フォースバースト +50%', pct: 50, section: Section.attr),
  attrBurst('属性バースト +50%', pct: 50, section: Section.attr),
  forceBlast('フォースブラスト +125%', pct: 125, section: Section.attr),
  uproot('根絶やし +300%', pct: 300, section: Section.species),
  karmaMax('因果の極み +30%', pct: 30, section: Section.other),
  romance('大海の浪漫', section: Section.other),
  guard('敵が防御（半減）', section: Section.finish);

  const Flag(this.label, {this.pct = 0, this.section});
  final String label;
  final int pct;
  final Section? section;
}

/// テンション。ally は味方の補正値に掛ける%、enemy は敵の耐性の増減%
enum Tension {
  sht('スーパーハイテンション', 150, 50),
  t50('テンション50', 130, 30),
  t20('テンション20', 120, 20),
  t5('テンション5', 110, 10),
  none('なし', 100, 0),
  m5('テンション-5', 50, -10),
  m20('テンション-20', 35, -20),
  m50('テンション-50', 20, -30),
  slt('テンション-100', 5, -50);

  const Tension(this.label, this.ally, this.enemy);
  final String label;
  final int ally;
  final int enemy;
}

/// きあいため系。最初の1撃だけに掛かる倍率（%）
enum Charge {
  none('なし', 100),
  chikara('ちからため ×1.5', 150),
  kiai('きあいため ×2', 200),
  mezame('目覚めのきあいため ×2.1', 210),
  superKiai('超きあいため ×2.25', 225),
  yusha('勇者のきあいため ×2.3', 230),
  maou('大魔王のフルパワー ×2.5', 250);

  const Charge(this.label, this.pct);
  final String label;
  final int pct;
}

/// ゾーンの職業ボーナスの種類。self は自分、ally は味方がゾーンのときの%
enum ZoneType {
  slash('①', 150, 45),
  attr('②', 150, 45),
  crit('会心ダメージ', 230, 69),

  /// 会心率のボーナスなど、ダメージの計算に影響しないもの
  noDamage('', 0, 0);

  const ZoneType(this.label, this.self, this.ally);
  final String label;
  final int self;
  final int ally;
}

/// ゾーンに入っている職業
enum ZoneJob {
  godHand('ゴッドハンド', ZoneType.slash),
  timeSwordsman('時渡りの剣士', ZoneType.slash),
  dragon('ドラゴン', ZoneType.slash),
  battleMaster('バトルマスター', ZoneType.slash),
  superStar('スーパースター', ZoneType.slash),
  magicSwordsman('魔剣士', ZoneType.attr),
  elementalist('天地雷鳴士', ZoneType.attr),
  magicGunner('魔弾の剣士', ZoneType.attr),
  magicKnight('魔法戦士', ZoneType.attr),
  archMage('大魔道士', ZoneType.crit),
  demonMan('魔人', ZoneType.crit),
  pirate('海賊', ZoneType.crit),
  monsterMaster('まものマスター', ZoneType.crit),
  highPriest('大神官', ZoneType.noDamage),
  ninja('ニンジャ', ZoneType.noDamage),
  guardian('守り人', ZoneType.noDamage),
  sage('賢者', ZoneType.noDamage),
  ranger('レンジャー', ZoneType.noDamage),
  paladin('パラディン', ZoneType.noDamage),
  other('その他の職業', ZoneType.noDamage);

  const ZoneJob(this.label, this.type);
  final String label;
  final ZoneType type;
}

/// バフ武器のボタン。押すと stages の分だけ段階を足す
class BuffWeapon {
  const BuffWeapon(this.label, this.effect, this.stages, {this.limitBreak = false});
  final String label;
  final String effect;
  final Map<Stage, int> stages;
  final bool limitBreak;
}

/// 武器を足すときは、ここに1行足す
const buffWeapons = [
  BuffWeapon('風斬りのロンド', 'ケキちゃん: 会心のひらめき+1', {Stage.flash: 1}),
  BuffWeapon('バイキルト', 'ケキちゃんなど: 攻撃力+2', {Stage.atk: 2}),
  BuffWeapon('ホイホイカプセル', '攻撃力+1', {Stage.atk: 1}),
  BuffWeapon('妖精の円月輪', '斬撃・体技ダメージ+2', {Stage.slashDmg: 2}),
  BuffWeapon('ラーミアのムチ', 'スキルダメージ+2、限界突破', {Stage.skillDmg: 2}, limitBreak: true),
];
