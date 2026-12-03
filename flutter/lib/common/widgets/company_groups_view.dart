import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/ab_model.dart';
import 'package:get/get.dart';

import '../../common.dart';
import '../../models/peer_model.dart';
import '../company_groups.dart';

final _openCompanies = <String>{}.obs;

/// The address book as collapsible company rows. A search or a tag filter opens every row,
/// so no match is hidden in a closed one.
class CompanyGroupsView extends StatelessWidget {
  final List<Peer> peers;
  final Widget Function(Peer peer) buildPeer;
  final bool showAll;
  final bool isList;
  final double space;

  const CompanyGroupsView(
      {Key? key,
      required this.peers,
      required this.buildPeer,
      required this.showAll,
      required this.isList,
      required this.space})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final groups = groupByCompany<Peer>(peers, (p) => p.tags);
    return Obx(() {
      final items = <Widget>[];
      for (final group in groups) {
        final open = showAll || _openCompanies.contains(group.key);
        items.add(_header(context, group, open));
        if (!open) continue;
        if (isList) {
          items.addAll(group.items.map((p) =>
              buildPeer(p).marginOnly(left: 24, right: space, bottom: space / 2)));
        } else {
          items.add(Wrap(
            spacing: space,
            runSpacing: space / 2,
            children: group.items.map(buildPeer).toList(),
          ).marginOnly(left: 24, right: space, bottom: space));
        }
      }
      return ListView.builder(
        itemCount: items.length,
        itemBuilder: (_, i) => items[i],
      );
    });
  }

  Widget _header(BuildContext context, CompanyGroup<Peer> group, bool open) {
    final online = group.items.where((p) => p.online).length;
    final name = group.name.isEmpty ? translate(kUntagged) : group.name;
    return InkWell(
      onTap: showAll
          ? null
          : () => open
              ? _openCompanies.remove(group.key)
              : _openCompanies.add(group.key),
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(children: [
          Icon(open ? Icons.expand_more : Icons.chevron_right, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const Icon(Icons.computer, size: 16),
          const SizedBox(width: 4),
          Text('${group.items.length}'),
          const SizedBox(width: 16),
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
                shape: BoxShape.circle, color: Colors.green),
          ),
          const SizedBox(width: 4),
          Text('$online'),
        ]),
      ),
    ).marginOnly(right: space, bottom: space / 2);
  }
}
