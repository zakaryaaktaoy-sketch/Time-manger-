import 'dart:convert';

/// الوقت يقاس بالساعات منذ اثنين مرجعي، فتعبر القطع منتصف الليل والأسابيع تلقائياً.
final DateTime epoch = DateTime.utc(2024, 1, 1); // يوم اثنين

int dayIndex(DateTime d) =>
    DateTime.utc(d.year, d.month, d.day).difference(epoch).inDays;

int mondayOf(int day) => day - day % 7;

DateTime dateOf(int day) => epoch.add(Duration(days: day));

/// ترتيب أعمدة الجدول: 3 ... 23 ثم 00 1 2
int hourOfColumn(int column) => (column + 3) % 24;

class Block {
  Block({required this.start, required this.length, this.name = '', this.color = 0});

  int start;
  int length;
  String name;
  int color;

  int get end => start + length;
  bool covers(int hour) => hour >= start && hour < end;

  Map<String, dynamic> toJson() =>
      {'s': start, 'l': length, 'n': name, 'c': color};

  factory Block.fromJson(Map<String, dynamic> j) => Block(
      start: j['s'] as int,
      length: j['l'] as int,
      name: j['n'] as String,
      color: j['c'] as int);
}

class Schedule {
  Schedule([List<Block>? blocks]) : blocks = blocks ?? [];

  final List<Block> blocks;

  Block? at(int hour) {
    for (final b in blocks) {
      if (b.covers(hour)) return b;
    }
    return null;
  }

  bool isFree(int start, int length, [Block? except]) => !blocks.any(
      (b) => b != except && start < b.end && b.start < start + length);

  String encode() => jsonEncode([for (final b in blocks) b.toJson()]);

  factory Schedule.decode(String? text) => Schedule(text == null
      ? null
      : [
          for (final j in jsonDecode(text) as List)
            Block.fromJson(j as Map<String, dynamic>)
        ]);
}
