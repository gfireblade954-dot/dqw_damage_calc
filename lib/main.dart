import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'damage_calc.dart';
import 'effects.dart';
import 'row_input.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DQWダメージ計算', // ブラウザのタイトル。ホーム画面での名前とそろえる
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFB5451B)),
        useMaterial3: true,
      ),
      home: const DamageCalcPage(),
    );
  }
}

// ──────────────────────────────────────────────
// メイン画面
// ──────────────────────────────────────────────
class DamageCalcPage extends StatefulWidget {
  const DamageCalcPage({super.key});
  @override
  State<DamageCalcPage> createState() => _DamageCalcState();
}

class _DamageCalcState extends State<DamageCalcPage> {
  // 3行分の入力状態
  final List<RowInput> rows = List.generate(3, (_) => RowInput());

  @override
  void dispose() {
    for (final r in rows) { r.dispose(); }
    super.dispose();
  }

  /// 全行クリア
  void clearAll() => setState(() {
        for (final r in rows) { r.clear(); }
      });

  // 守備力プリセット定義（仮想敵/周回/ボス）
  static const _presets = [
    (label: '仮想敵', sub: '500',  def: 500),
    (label: '周回',   sub: '1200', def: 1200),
    (label: 'ボス',   sub: '1500', def: 1500),
  ];

  static const _labelStyle = TextStyle(fontSize: 12);
  static const _noteStyle = TextStyle(fontSize: 10, color: Colors.grey);

  // ──────────── 数値の入力欄 ────────────
  InputDecoration _dec(String hint, {String? suffix}) => InputDecoration(
        hintText: hint,
        suffixText: suffix,
        isDense: true,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      );

  /// 整数、または % の入力欄。% は小数とマイナスも入力できる
  Widget _field(Key key, TextEditingController c, String hint,
          {required bool isPercent, VoidCallback? onChanged}) =>
      TextField(
        key: key,
        controller: c,
        keyboardType: isPercent
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(isPercent ? r'[0-9.\-]' : r'[0-9]')),
          LengthLimitingTextInputFormatter(7),
        ],
        decoration: _dec(hint, suffix: isPercent ? '%' : null),
        onChanged: (_) => setState(() => onChanged?.call()),
      );

  /// 見出しつきの入力欄
  Widget _numField(int rowIdx, Num n, {VoidCallback? onChanged}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(n.label, style: _labelStyle),
            const SizedBox(height: 4),
            _field(Key('$rowIdx-${n.name}'), rows[rowIdx].nums[n]!, n.hint,
                isPercent: n.isPercent, onChanged: onChanged),
          ],
        ),
      );

  // ──────────── 複数入力できる補正（+追加/×削除） ────────────
  Widget _buildBonusGroup(int rowIdx, Bonus b) {
    final entries = rows[rowIdx].bonuses[b]!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(b.label, style: _labelStyle),
          const SizedBox(height: 4),
          ...List.generate(entries.length, (ei) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              Expanded(
                child: _field(Key('$rowIdx-${b.name}-$ei'), entries[ei], '0',
                    isPercent: true),
              ),
              // 2つ以上あるとき×ボタン表示
              if (entries.length > 1)
                IconButton(
                  icon: const Icon(Icons.close, size: 16),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => entries.removeAt(ei).dispose()),
                ),
            ]),
          )),
          TextButton.icon(
            onPressed: () => setState(() => entries.add(TextEditingController())),
            icon: const Icon(Icons.add, size: 13),
            label: const Text('追加', style: TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }

  // ──────────── 段階（−/＋ボタン） ────────────
  Widget _buildStage(int rowIdx, Stage s) {
    final row = rows[rowIdx];
    final n = row.stages[s]!;
    final pct = s.pct(n);
    // 上限と下限では、ボタンを押せないようにする
    Widget button(String id, IconData icon, int d, bool enabled) => IconButton(
          key: Key('$rowIdx-${s.name}-$id'),
          icon: Icon(icon, size: 18),
          visualDensity: VisualDensity.compact,
          onPressed: enabled ? () => setState(() => row.addStage(s, d)) : null,
        );
    return Row(children: [
      Expanded(
        child: Text.rich(TextSpan(
          text: s.label,
          style: _labelStyle,
          children: [
            if (pct != 0)
              TextSpan(text: '  ${pct > 0 ? '+' : ''}$pct%', style: _noteStyle),
          ],
        )),
      ),
      button('dec', Icons.remove, -1, n > s.min),
      SizedBox(
        width: 24,
        child: Text('$n',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontWeight: n == 0 ? FontWeight.normal : FontWeight.bold)),
      ),
      button('inc', Icons.add, 1, n < row.maxOf(s)),
    ]);
  }

  // ──────────── あり・なし ────────────
  Widget _buildFlag(int rowIdx, Flag f) {
    final row = rows[rowIdx];
    return FilterChip(
      key: Key('$rowIdx-${f.name}'),
      label: _buttonLabel(f.label),
      selected: row.flags.contains(f),
      onSelected: (v) => setState(() => row.setFlag(f, v)),
      visualDensity: VisualDensity.compact,
    );
  }

  // ──────────── 一覧から1つ選ぶ ────────────
  Widget _buildSelect<T>(Key key, String label, T value,
          Map<T, String> items, ValueChanged<T> onSelect) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InputDecorator(
          decoration: _dec('').copyWith(
            labelText: label,
            contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              key: key,
              value: value,
              isDense: true,
              isExpanded: true,
              style: TextStyle(
                  fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
              items: [
                for (final e in items.entries)
                  DropdownMenuItem(
                    value: e.key,
                    child: Text(e.value, overflow: TextOverflow.ellipsis),
                  ),
              ],
              // null も「なし」として選べるので、T に合わせて渡す
              onChanged: (v) => setState(() => onSelect(v as T)),
            ),
          ),
        ),
      );

  static final _tensionItems = {for (final t in Tension.values) t: t.label};

  // 根絶やしマインドの選択肢: なし、+60%、+120%、+180%
  static final _mindItems = {
    for (var n = 0; n <= Stage.uprootMind.max; n++)
      n: n == 0 ? 'なし' : '+${Stage.uprootMind.pct(n)}%',
  };

  // ──────────── 計算結果表示 ────────────
  Widget _buildResult(int rowIdx) {
    final row = rows[rowIdx];
    final res = row.calc();

    if (res == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          '攻撃力・守備力・スキル倍率を入力',
          style: TextStyle(fontSize: 11, color: Colors.grey),
        ),
      );
    }

    // 各結果行（選択中の会心種別をハイライト）
    final scheme = Theme.of(context).colorScheme;
    Widget line(String label, DamageRange d, CritType type) {
      final sel = row.critType == type;
      return Container(
        margin: const EdgeInsets.only(bottom: 2),
        decoration: sel
            ? BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(4),
              )
            : null,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label,
                style: TextStyle(
                  fontSize: sel ? 13 : 12,
                  color: sel ? null : Colors.grey.shade600,
                )),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _fmt(d.mid),
                  style: TextStyle(
                    fontSize: sel ? 20 : 14,
                    fontWeight: sel ? FontWeight.bold : FontWeight.normal,
                    color: sel ? scheme.primary : Colors.grey.shade700,
                  ),
                ),
                Text('${_fmt(d.min)} 〜 ${_fmt(d.max)}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('基礎ダメージ',
                style: TextStyle(fontSize: 11, color: Colors.grey)),
            Text(_fmt(res.base),
                style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
        if (res.atkShort)
          Text('攻撃力不足: 敵の守備力が高く、ダメージがほとんど通りません',
              style: TextStyle(fontSize: 11, color: scheme.error)),
        const SizedBox(height: 4),
        line('通常',   res.normal,    CritType.none),
        line('会心',   res.crit,      CritType.crit),
        line('超会心', res.superCrit, CritType.superCrit),
      ],
    );
  }

  // カンマ区切り数値フォーマット
  String _fmt(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    final offset = s.length % 3;
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (i - offset) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  // ──────────── バフ武器（押すと段階を足す） ────────────
  Widget _buildBuffWeapons(int rowIdx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('バフ武器（押すと上の段階に足す）', style: _labelStyle),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final w in buffWeapons)
                Tooltip(
                  message: w.effect,
                  child: ActionChip(
                    key: Key('$rowIdx-${w.label}'),
                    label: _buttonLabel(w.label),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => setState(() => rows[rowIdx].applyWeapon(w)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
      );

  // ──────────── ゾーンとテンション ────────────
  Widget _buildZone(int rowIdx) {
    final row = rows[rowIdx];
    final jobs = <ZoneJob?, String>{
      null: 'なし',
      for (final j in ZoneJob.values) j: j.label,
    };
    Widget job(int i) => Expanded(
          child: _buildSelect<ZoneJob?>(Key('$rowIdx-zone-$i'),
              i == 0 ? '自分' : '味方$i', row.zone[i], jobs, (v) => row.zone[i] = v),
        );

    // 計算に入る効果を1行にまとめて見せる
    final bonus = zoneBonus(row.zone.first, row.zone.sublist(1));
    final effects = [
      if (row.zone.first != null) '補正値×1.5',
      for (final t in ZoneType.values)
        if (bonus[t]! > 0) '${t.label}+${bonus[t]}%',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('ゾーン中の職業', style: _labelStyle),
        const SizedBox(height: 8),
        Row(children: [job(0), const SizedBox(width: 8), job(1)]),
        Row(children: [job(2), const SizedBox(width: 8), job(3)]),
        if (effects.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text('ゾーンの効果: ${effects.join(' / ')}',
                style: const TextStyle(fontSize: 11)),
          ),
        _buildSelect(Key('$rowIdx-tension'), '自分のテンション', row.tension,
            _tensionItems, (v) => row.tension = v),
      ],
    );
  }

  // ──────────── 詳細（畳んでおく項目） ────────────
  Widget _buildDetails(int rowIdx) {
    final row = rows[rowIdx];
    final count = row.detailCount;

    // 1つの見出しの中身。effects.dart で section を指定した項目を並べる
    Widget section(Section sec) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 8),
              child: Text(sec.label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold)),
            ),
            if (sec == Section.resist)
              _buildSelect(Key('$rowIdx-enemyTension'), '敵のテンション',
                  row.enemyTension, _tensionItems, (v) => row.enemyTension = v),
            if (sec == Section.species)
              _buildSelect(Key('$rowIdx-uprootMind'), Stage.uprootMind.label,
                  row.stages[Stage.uprootMind]!, _mindItems,
                  (v) => row.stages[Stage.uprootMind] = v),
            if (sec == Section.finish)
              _buildSelect(Key('$rowIdx-charge'), 'きあいため系（最初の1撃）',
                  row.charge, {for (final c in Charge.values) c: c.label},
                  (v) => row.charge = v),
            for (final s in Stage.values)
              if (s.section == sec && s != Stage.uprootMind)
                _buildStage(rowIdx, s),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final f in Flag.values)
                if (f.section == sec) _buildFlag(rowIdx, f),
            ]),
            const SizedBox(height: 8),
            for (final n in Num.values)
              if (n.section == sec) _numField(rowIdx, n),
            for (final b in Bonus.values)
              if (b.section == sec) _buildBonusGroup(rowIdx, b),
          ],
        );

    return ExpansionTile(
      key: Key('$rowIdx-details'),
      title: Text(count == 0 ? '詳細' : '詳細（$count件設定中）',
          style: const TextStyle(fontSize: 13)),
      tilePadding: EdgeInsets.zero,
      dense: true,
      children: [for (final sec in Section.values) section(sec)],
    );
  }

  // ──────────── コピーボタン ────────────
  Widget _buildCopyButtons(int rowIdx) {
    final btns = <Widget>[];
    if (rowIdx > 0) {
      btns.add(OutlinedButton.icon(
        onPressed: () => setState(() => rows[rowIdx].copyFrom(rows[rowIdx - 1])),
        icon: const Icon(Icons.arrow_back, size: 13),
        label: Text('行$rowIdxからコピー',
            style: const TextStyle(fontSize: 11)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ));
    }
    if (rowIdx < 2) {
      btns.add(OutlinedButton.icon(
        onPressed: () => setState(() => rows[rowIdx + 1].copyFrom(rows[rowIdx])),
        icon: const Icon(Icons.arrow_forward, size: 13),
        label: Text('行${rowIdx + 2}へコピー',
            style: const TextStyle(fontSize: 11)),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ));
    }
    return Wrap(spacing: 4, runSpacing: 4, children: btns);
  }

  // ──────────── 1段のボタンの文字 ────────────
  // 下の2段ラベルと同じ理由で、文字数から見積もった幅と高さを最初から確保する
  Widget _buttonLabel(String label) {
    final width = label.runes.fold(0.0, (w, c) => w + (c > 0xFF ? 11.5 : 7));
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: width, minHeight: 18),
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(label, style: const TextStyle(fontSize: 11)),
      ),
    );
  }

  // ──────────── 選択ボタンの2段ラベル ────────────
  // 日本語フォントの読み込み前に幅が決まると文字が切れるため、
  // 全角3文字（11px × 3）が入る幅を最初から確保する
  Widget _chipLabel(String label, String sub) => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: const TextStyle(fontSize: 11)),
            Text(sub, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ),
      );

  // ──────────── 1行カード ────────────
  Widget _buildRowCard(int rowIdx) {
    final row = rows[rowIdx];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ヘッダー行
            Row(children: [
              Text('行 ${rowIdx + 1}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(width: 8),
              Expanded(child: _buildCopyButtons(rowIdx)),
            ]),

            // 計算結果（入力しながらリアルタイム確認できるよう上部に配置）
            _buildResult(rowIdx),
            const SizedBox(height: 10),

            _numField(rowIdx, Num.atk),

            // 守備力プリセット（守備力ラベルの上）
            Row(
              children: List.generate(_presets.length, (i) => Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ChoiceChip(
                  label: _chipLabel(_presets[i].label, _presets[i].sub),
                  selected: row.presetIdx == i,
                  onSelected: (_) => setState(() {
                    row.nums[Num.def]!.text = _presets[i].def.toString();
                    row.nums[Num.weak]!.text = '100';
                    row.presetIdx = i;
                  }),
                  visualDensity: VisualDensity.compact,
                ),
              )),
            ),
            const SizedBox(height: 4),
            // 手動変更時はプリセットハイライトを解除
            _numField(rowIdx, Num.def, onChanged: () => row.presetIdx = null),
            _numField(rowIdx, Num.skill),

            // 会心種別
            const Text('会心種別', style: _labelStyle),
            const SizedBox(height: 4),
            SegmentedButton<CritType>(
              segments: [
                for (final t in CritType.values)
                  ButtonSegment(value: t, label: Text(t.label)),
              ],
              selected: {row.critType},
              onSelectionChanged: (v) =>
                  setState(() => row.critType = v.first),
              style: const ButtonStyle(
                  visualDensity: VisualDensity.compact),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 4, runSpacing: 4, children: [
              _buildFlag(rowIdx, Flag.multiHit),
              _buildFlag(rowIdx, Flag.demonMan),
            ]),
            if (row.flags.contains(Flag.demonMan))
              const Text('スキルの会心と超会心に足す。通常攻撃の会心には乗らないので外す',
                  style: _noteStyle),
            const SizedBox(height: 8),

            // 段階とバフ武器
            const Text('バフとデバフの段階', style: _labelStyle),
            for (final s in Stage.values)
              if (s.section == null) _buildStage(rowIdx, s),
            Row(children: [
              _buildFlag(rowIdx, Flag.limitBreak),
              const SizedBox(width: 8),
              const Expanded(
                  child: Text('攻撃力と斬撃・体技ダメージの上限が3になる',
                      style: _noteStyle)),
            ]),
            const SizedBox(height: 8),
            _buildBuffWeapons(rowIdx),

            _buildZone(rowIdx),

            // ①②③と会心ダメージアップ
            const Text('テンションやゾーンの分は自動で掛かるので、普段の値を1件ずつ入力',
                style: _noteStyle),
            const SizedBox(height: 4),
            for (final b in Bonus.values)
              if (b.section == null) ...[
                _buildBonusGroup(rowIdx, b),
                if (b == Bonus.attr)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Align(
                        alignment: Alignment.centerLeft,
                        child: _buildFlag(rowIdx, Flag.force)),
                  ),
              ],

            // ④ 弱点&耐性
            _numField(rowIdx, Num.weak),
            const Text('弱点=150  /  等倍=100  /  耐性=50', style: _noteStyle),
            const SizedBox(height: 4),
            Align(
                alignment: Alignment.centerLeft,
                child: _buildFlag(rowIdx, Flag.forcedWeak)),
            const Text('変異フォース、メラガイアーなど。攻撃と同じ属性のときに選ぶ',
                style: _noteStyle),
            _buildDetails(rowIdx),
          ],
        ),
      ),
    );
  }

  // ──────────── メインビルド ────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('DQW ダメージ計算'),
        actions: [
          TextButton(onPressed: clearAll, child: const Text('全クリア')),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          LayoutBuilder(builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            final cards = List.generate(3, _buildRowCard);
            if (isWide) {
              // PC: 3列横並び
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: cards.asMap().entries.map((e) => Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left:  e.key == 0 ? 0 : 6,
                      right: e.key == 2 ? 0 : 6,
                    ),
                    child: e.value,
                  ),
                )).toList(),
              );
            }
            // スマホ: 縦1列
            return Column(
              children: cards
                  .map((c) =>
                      Padding(padding: const EdgeInsets.only(bottom: 12), child: c))
                  .toList(),
            );
          }),
          const SizedBox(height: 12),
          const Text('有志の検証をもとにした目安です。ゲーム内のダメージと異なる場合があります。',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
        ]),
      ),
    );
  }
}
