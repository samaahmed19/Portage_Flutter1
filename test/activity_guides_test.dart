import 'package:flutter_test/flutter_test.dart';
import 'package:smart_portage/features/guides/data/guides_repository.dart';

void main() {
  test('a guide round-trips and an overview parses with the center approval', () {
    final content = {
      'goal': 'يرفع راسه',
      'materials': ['لعبة ملونة'],
      'steps': ['حطيه على بطنه', 'وريه اللعبة قدامه', 'امدحيه'],
      'easier': 'شيلي اللعبة أقرب',
      'harder': 'ارفعي اللعبة شوية',
      'successSign': 'يرفع راسه لوحده',
      'safety': 'خليكي جنبه',
      'summary': 'العبي معاه على بطنه كل يوم',
    };
    expect(GuideContent.fromJson(content).toJson(), content);
    final o = GuidesOverview.fromJson({
      'aiEnabled': true,
      'canGenerate': true,
      'total': 2,
      'withGuide': 1,
      'approved': 1,
      'job': {'status': 'running', 'total': 1, 'done': 0, 'failed': 0},
      'items': [
        {'activityId': 'a1', 'domainId': 'motor', 'itemNo': 1, 'textAr': 'يرفع راسه', 'guide': {'id': 'g1', 'approved': true, 'newerDraft': false, 'content': content, 'draft': content, 'edited': false}},
        {'activityId': 'a2', 'domainId': 'motor', 'itemNo': 2, 'textAr': 'يقعد', 'guide': null},
      ],
    });
    expect(o.items.first.guide!.approved, isTrue);
    expect(o.items.last.guide, isNull);
    expect(o.job!.running, isTrue);
  });
}
