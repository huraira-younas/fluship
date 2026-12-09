import 'package:fluship/shared/models/distribution/distribution_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const testers = [
    DistributionEmail(name: 'Ana', email: 'ana@x.com', groups: ['QA']),
    DistributionEmail(groups: ['QA', 'Client'], email: 'bo@x.com', name: 'Bo'),
    DistributionEmail(name: 'Cy', email: 'cy@x.com'),
  ];

  test('lists each group once, sorted', () {
    expect(testers.groupNames, ['Client', 'QA']);
  });

  test('picks exactly one group', () {
    final client = testers.onlyGroup('Client');

    expect([for (final t in client) t.enabled], [false, true, false]);
    expect(client.isOnlyGroup('Client'), isTrue);
    expect(client.isOnlyGroup('QA'), isFalse);
  });

  test('keeps groups through JSON and reads old testers without them', () {
    final bo = testers[1];
    expect(DistributionEmail.fromJson(bo.toJson()), bo);
    expect(
      DistributionEmail.fromJson(const {'email': 'z@x.com', 'name': 'Z'})
          .groups,
      isEmpty,
    );
  });
}
