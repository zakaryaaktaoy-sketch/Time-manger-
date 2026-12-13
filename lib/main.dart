import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';

const dayNames = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];

const blockColors = [
  Color(0xFFFFD58A),
  Color(0xFFFFAB9F),
  Color(0xFF7FD8C9),
  Color(0xFFF7A8D0),
  Color(0xFFD7C4A3),
  Color(0xFF4F5DAA),
];

Color textOn(Color c) => c.computeLuminance() < 0.3 ? Colors.white : Colors.black;

Color periodColor(int hour) {
  if (hour < 5 || hour >= 22) return const Color(0xFF9AACFF);
  if (hour < 12) return const Color(0xFF98C5FF);
  if (hour < 18) return const Color(0xFFC0ECAC);
  return const Color(0xFFC0A0F6);
}

String clock(int hour) => '${(hour % 24).toString().padLeft(2, '0')}:00';

const storageKey = 'blocks';

void main() => runApp(const TimeManagerApp());

class TimeManagerApp extends StatelessWidget {
  const TimeManagerApp({super.key, this.today});

  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منظم الوقت',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF2E3A8C)),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: HomeScreen(today: today ?? DateTime.now()),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.today});

  final DateTime today;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Schedule schedule = Schedule();
  SharedPreferences? prefs;
  late int day = dayIndex(widget.today);

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        prefs = p;
        schedule = Schedule.decode(p.getString(storageKey));
      });
    });
  }

  void save() {
    prefs?.setString(storageKey, schedule.encode());
    setState(() {});
  }

  /// يسحب المستخدم من ساعة إلى أخرى: إن كانت خالية تنشأ قطعة جديدة.
  void select(int first, int last) {
    final start = first < last ? first : last;
    final length = (first - last).abs() + 1;
    if (!schedule.isFree(start, length)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('هذا الوقت فيه قطعة أخرى')));
      return;
    }
    edit(Block(start: start, length: length), isNew: true);
  }

  Future<void> edit(Block block, {bool isNew = false}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlockEditor(
        block: block,
        schedule: schedule,
        isNew: isNew,
        onSave: (b) {
          if (isNew) {
            schedule.blocks.add(b);
          }
          save();
        },
        onDelete: () {
          schedule.blocks.remove(block);
          save();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final monday = mondayOf(day);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final sunday = dateOf(monday + 6);
    final title =
        '${dateOf(monday).day}/${dateOf(monday).month} – ${sunday.day}/${sunday.month}';
    final weekSwitch = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
            tooltip: 'الأسبوع السابق',
            onPressed: () => setState(() => day -= 7),
            icon: const Icon(Icons.chevron_left, textDirection: TextDirection.rtl)),
        Text(title, textDirection: TextDirection.ltr),
        IconButton(
            tooltip: 'الأسبوع التالي',
            onPressed: () => setState(() => day += 7),
            icon: const Icon(Icons.chevron_right, textDirection: TextDirection.rtl)),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            weekSwitch,
            if (!landscape)
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => day = monday + i),
                        child: Container(
                          height: 44,
                          margin: const EdgeInsets.all(2),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: monday + i == day
                                ? const Color(0xFF2E3A8C)
                                : const Color(0xFFF3F4F8),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: FittedBox(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Text(dayNames[i],
                                  style: TextStyle(
                                      color: monday + i == day
                                          ? Colors.white
                                          : Colors.black)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            if (!landscape)
              const Padding(
                padding: EdgeInsets.all(6),
                child: Text('اضغط مطولاً ثم اسحب من البداية إلى النهاية',
                    style: TextStyle(fontSize: 13)),
              ),
            Expanded(
              child: landscape
                  ? WeekGrid(
                      monday: monday,
                      schedule: schedule,
                      onSelect: select,
                      onOpen: edit)
                  : DayTimeline(
                      key: ValueKey(day),
                      day: day,
                      schedule: schedule,
                      onSelect: select,
                      onOpen: edit),
            ),
          ],
        ),
      ),
    );
  }
}

/// يوم عمودي يمتد إلى ظهر اليوم التالي حتى يمكن السحب عبر منتصف الليل.
class DayTimeline extends StatefulWidget {
  const DayTimeline(
      {super.key,
      required this.day,
      required this.schedule,
      required this.onSelect,
      required this.onOpen});

  static const rows = 36;
  static const rowHeight = 44.0;

  final int day;
  final Schedule schedule;
  final void Function(int first, int last) onSelect;
  final void Function(Block) onOpen;

  @override
  State<DayTimeline> createState() => _DayTimelineState();
}

class _DayTimelineState extends State<DayTimeline> {
  final scroll = ScrollController(initialScrollOffset: 3 * DayTimeline.rowHeight);
  final content = GlobalKey();
  final viewport = GlobalKey();
  Timer? timer;
  Offset finger = Offset.zero;
  int? first;
  int? last;

  int get base => widget.day * 24;

  int rowAt(Offset global) {
    final box = content.currentContext!.findRenderObject() as RenderBox;
    final y = box.globalToLocal(global).dy;
    return (y / DayTimeline.rowHeight).floor().clamp(0, DayTimeline.rows - 1);
  }

  void autoScroll() {
    final box = viewport.currentContext!.findRenderObject() as RenderBox;
    final y = box.globalToLocal(finger).dy;
    final step = y < 50 ? -8.0 : (y > box.size.height - 50 ? 8.0 : 0.0);
    if (step == 0) return;
    scroll.jumpTo((scroll.offset + step)
        .clamp(0.0, scroll.position.maxScrollExtent));
    setState(() => last = rowAt(finger));
  }

  void finish({bool cancelled = false}) {
    timer?.cancel();
    final a = first, b = last;
    setState(() => first = last = null);
    if (!cancelled && a != null && b != null) {
      widget.onSelect(base + a, base + b);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    scroll.dispose();
    super.dispose();
  }

  bool selected(int row) {
    final a = first, b = last;
    if (a == null || b == null) return false;
    return row >= (a < b ? a : b) && row <= (a < b ? b : a);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      key: viewport,
      controller: scroll,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final hour = base + rowAt(d.globalPosition);
          final block = widget.schedule.at(hour);
          if (block != null) {
            widget.onOpen(block);
          } else {
            widget.onSelect(hour, hour);
          }
        },
        onLongPressStart: (d) {
          finger = d.globalPosition;
          setState(() => first = last = rowAt(finger));
          timer = Timer.periodic(
              const Duration(milliseconds: 30), (_) => autoScroll());
        },
        onLongPressMoveUpdate: (d) {
          finger = d.globalPosition;
          setState(() => last = rowAt(finger));
        },
        onLongPressEnd: (_) => finish(),
        onLongPressCancel: () => finish(cancelled: true),
        child: Column(
          key: content,
          children: [for (var i = 0; i < DayTimeline.rows; i++) row(i)],
        ),
      ),
    );
  }

  Widget row(int i) {
    final hour = base + i;
    final block = widget.schedule.at(hour);
    final color = selected(i)
        ? const Color(0xFF2E3A8C)
        : block != null
            ? blockColors[block.color]
            : periodColor(i % 24);
    final showName = block != null && (hour == block.start || i == 0);
    return SizedBox(
      height: DayTimeline.rowHeight,
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
              children: [
                Text(clock(i), textDirection: TextDirection.ltr),
                if (i == 24)
                  Text(dayNames[(widget.day + 1) % 7],
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.bold)),
              ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              // لا فاصل داخل القطعة الواحدة
              margin: EdgeInsets.only(
                  left: 8,
                  top: block != null && hour > block.start ? 0 : 3),
              color: color,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: showName
                  ? Text(
                      '${block.name.isEmpty ? 'قطعة' : block.name} · ${block.length} س',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: textOn(color)))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// الأسبوع كاملاً كما في جدول المستخدم: من 3 إلى 2، من اليسار إلى اليمين.
class WeekGrid extends StatefulWidget {
  const WeekGrid(
      {super.key,
      required this.monday,
      required this.schedule,
      required this.onSelect,
      required this.onOpen});

  final int monday;
  final Schedule schedule;
  final void Function(int first, int last) onSelect;
  final void Function(Block) onOpen;

  @override
  State<WeekGrid> createState() => _WeekGridState();
}

class _WeekGridState extends State<WeekGrid> {
  static const labelWidth = 52.0;
  int? dragDay;
  int? from;
  int? to;

  /// الساعة المطلقة التي يمثلها المربع
  int hourAt(int d, int column) =>
      (widget.monday + d) * 24 + hourOfColumn(column);

  /// السحب متصل زمنياً: ما بعد 23 يكمل في اليوم التالي
  void finish() {
    final d = dragDay, a = from, b = to;
    setState(() => dragDay = from = to = null);
    if (d == null || a == null || b == null) return;
    final left = a < b ? a : b;
    final right = a < b ? b : a;
    final start = hourAt(d, left);
    widget.onSelect(start, start + right - left);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          children: [
            Container(
              height: 30,
              color: const Color(0xFF9AACFF),
              child: Row(
                children: [
                  const SizedBox(width: labelWidth),
                  for (var c = 0; c < 24; c++)
                    Expanded(
                      child: Center(
                        child: FittedBox(
                            child: Text(hourOfColumn(c) == 0
                                ? '00'
                                : '${hourOfColumn(c)}')),
                      ),
                    ),
                ],
              ),
            ),
            for (var d = 0; d < 7; d++) Expanded(child: dayRow(d)),
          ],
        ),
      ),
    );
  }

  Widget dayRow(int d) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: labelWidth,
            color: const Color(0xFF9AACFF),
            alignment: Alignment.center,
            child: FittedBox(
                child: Text(dayNames[d], textDirection: TextDirection.rtl)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, size) {
              int columnAt(double x) =>
                  (x / (size.maxWidth / 24)).floor().clamp(0, 23);
              return GestureDetector(
                key: ValueKey('week-row-$d'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (e) {
                  final hour = hourAt(d, columnAt(e.localPosition.dx));
                  final block = widget.schedule.at(hour);
                  if (block != null) {
                    widget.onOpen(block);
                  } else {
                    widget.onSelect(hour, hour);
                  }
                },
                onHorizontalDragDown: (e) {
                  dragDay = d;
                  from = to = columnAt(e.localPosition.dx);
                },
                onHorizontalDragUpdate: (e) =>
                    setState(() => to = columnAt(e.localPosition.dx)),
                onHorizontalDragEnd: (_) => finish(),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (var c = 0; c < 24; c++) cell(d, c)],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget cell(int d, int c) {
    final hour = hourAt(d, c);
    final block = widget.schedule.at(hour);
    final a = from, b = to;
    final selected = dragDay == d &&
        a != null &&
        b != null &&
        a != b &&
        c >= (a < b ? a : b) &&
        c <= (a < b ? b : a);
    final joined = block != null && block.covers(hour + 1) && c != 20;
    return Expanded(
      child: Container(
        margin: EdgeInsets.only(right: joined ? 0 : 2),
        color: selected
            ? const Color(0xFF2E3A8C)
            : block != null
                ? blockColors[block.color]
                : periodColor(hourOfColumn(c)),
      ),
    );
  }
}

class BlockEditor extends StatefulWidget {
  const BlockEditor(
      {super.key,
      required this.block,
      required this.schedule,
      required this.isNew,
      required this.onSave,
      required this.onDelete});

  final Block block;
  final Schedule schedule;
  final bool isNew;
  final void Function(Block) onSave;
  final VoidCallback onDelete;

  @override
  State<BlockEditor> createState() => _BlockEditorState();
}

class _BlockEditorState extends State<BlockEditor> {
  late final name = TextEditingController(text: widget.block.name);
  late int start = widget.block.start;
  late int length = widget.block.length;
  late int color = widget.block.color;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  bool get free => widget.schedule
      .isFree(start, length, widget.isNew ? null : widget.block);

  Widget stepper(String label, String value, VoidCallback? minus, VoidCallback? plus) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
            tooltip: 'إنقاص $label', onPressed: minus, icon: const Icon(Icons.remove)),
        SizedBox(
            width: 90,
            child: Text(value,
                textAlign: TextAlign.center, textDirection: TextDirection.rtl)),
        IconButton(
            tooltip: 'زيادة $label', onPressed: plus, icon: const Icon(Icons.add)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'اسم القطعة')),
            stepper(
                'البداية',
                '${dayNames[(start ~/ 24) % 7]} ${clock(start)}',
                () => setState(() => start--),
                () => setState(() => start++)),
            stepper(
                'المدة',
                '$length ساعة',
                length > 1 ? () => setState(() => length--) : null,
                length < 24 ? () => setState(() => length++) : null),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (var i = 0; i < blockColors.length; i++)
                  Semantics(
                    button: true,
                    label: 'اللون ${i + 1}',
                    child: InkWell(
                      onTap: () => setState(() => color = i),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                            color: blockColors[i], shape: BoxShape.circle),
                        child: color == i
                            ? Icon(Icons.check, color: textOn(blockColors[i]))
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            if (!free)
              const Text('هذا الوقت فيه قطعة أخرى',
                  style: TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: !free
                        ? null
                        : () {
                            widget.block
                              ..start = start
                              ..length = length
                              ..color = color
                              ..name = name.text.trim();
                            widget.onSave(widget.block);
                            Navigator.pop(context);
                          },
                    child: const Text('حفظ'),
                  ),
                ),
                if (!widget.isNew)
                  TextButton(
                    onPressed: () {
                      widget.onDelete();
                      Navigator.pop(context);
                    },
                    child: const Text('حذف', style: TextStyle(color: Colors.red)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
