import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:time_manager/main.dart';
import 'package:time_manager/model.dart';

final monday = DateTime(2026, 12, 14);
final base = dayIndex(monday) * 24;

Future<Schedule> saved() async => Schedule.decode(
    (await SharedPreferences.getInstance()).getString(storageKey));

Future<void> open(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(TimeManagerApp(today: monday));
  await tester.pumpAndSettle();
}

void main() {
  test('blocks overlap and survive saving', () {
    final s = Schedule([Block(start: base + 22, length: 7, name: 'نوم')]);
    expect(s.isFree(base + 28, 1), isFalse);
    expect(s.isFree(base + 29, 1), isTrue);
    expect(Schedule.decode(s.encode()).at(base + 24)!.name, 'نوم');
    expect(mondayOf(dayIndex(monday)), dayIndex(monday));
  });

  testWidgets('long press and drag in the day view', (tester) async {
    await open(tester, const Size(360, 800));
    final g = await tester.startGesture(tester.getCenter(find.text('05:00').first));
    await tester.pump(const Duration(milliseconds: 700));
    await g.moveTo(tester.getCenter(find.text('07:00').first));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final block = (await saved()).blocks.single;
    expect(block.start, base + 5);
    expect(block.length, 3);
  });

  testWidgets('drag across midnight in the week view', (tester) async {
    await open(tester, const Size(800, 360));
    final row = tester.getRect(find.byKey(const ValueKey('week-row-0')));
    Offset column(int c) =>
        Offset(row.left + (c + 0.5) * row.width / 24, row.center.dy);
    // الأعمدة 19..22 هي الساعات 22، 23، 00، 1
    final g = await tester.startGesture(column(19));
    await g.moveTo(column(20));
    await g.moveTo(column(22));
    await g.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    final block = (await saved()).blocks.single;
    expect(block.start, base + 22);
    expect(block.length, 4);
  });
}
