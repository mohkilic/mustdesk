import 'package:flutter_hbb/common/company_groups.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> names(List<CompanyGroup<List<String>>> groups) =>
      groups.map((g) => '${g.name}:${g.items.length}').toList();

  test('a company typed in another case or spacing is one group', () {
    final groups = groupByCompany<List<String>>([
      ['WHITE BURGER'],
      ['White  Burger '],
      ['Mado'],
      ['İstanbul Ofis'],
      ['ISTANBUL OFIS'],
      [],
    ], (tags) => tags);
    expect(names(groups),
        ['İstanbul Ofis:2', 'Mado:1', 'WHITE BURGER:2', ':1']);
  });

  test('a device with two tags is listed once, under its first', () {
    final groups = groupByCompany<List<String>>([
      ['Mado', 'Divan'],
    ], (tags) => tags);
    expect(names(groups), ['Mado:1']);
  });
}
