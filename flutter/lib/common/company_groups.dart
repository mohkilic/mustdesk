/// MustDesk tags every customer with its company name, so the technician's address book
/// lists customers by company. Names differing only in case or spacing are one company,
/// and a device is listed once, under its first tag. Untagged devices come last, under `''`.
List<CompanyGroup<T>> groupByCompany<T>(
    List<T> items, List<dynamic> Function(T item) tagsOf) {
  final groups = <String, CompanyGroup<T>>{};
  for (final item in items) {
    final tag = tagsOf(item)
        .map((t) => t.toString().trim().replaceAll(RegExp(r'\s+'), ' '))
        .firstWhere((t) => t.isNotEmpty, orElse: () => '');
    groups
        .putIfAbsent(companyKey(tag), () => CompanyGroup<T>(tag))
        .items
        .add(item);
  }
  return groups.entries.map((e) => e.value).toList()
    ..sort((a, b) => a.name.isEmpty
        ? 1
        : b.name.isEmpty
            ? -1
            : a.key.compareTo(b.key));
}

/// Turkish dotted and dotless i fold to `i`, so `İSTANBUL`, `ISTANBUL` and `istanbul` match.
String companyKey(String name) =>
    name.replaceAll(RegExp('[İIı]'), 'i').toLowerCase();

class CompanyGroup<T> {
  final String name;
  final List<T> items = [];

  CompanyGroup(this.name);

  String get key => companyKey(name);
}
