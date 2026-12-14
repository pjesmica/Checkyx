import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'org_logo.dart';

/// Gornja traka ekrana: znak aplikacije, naslov i naziv firme.
PreferredSizeWidget screenAppBar(
  BuildContext context, {
  required String title,
  List<Widget>? actions,
  bool showBrand = true,
}) {
  final scheme = Theme.of(context).colorScheme;
  final orgName = context.watch<AuthProvider>().organization?.name;

  return AppBar(
    toolbarHeight: 64,
    titleSpacing: showBrand ? 16 : null,
    title: Row(
      children: [
        if (showBrand) ...[
          const OrgIcon(size: 30),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              if (orgName != null)
                Text(
                  orgName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
    actions: actions,
    bottom: PreferredSize(
      preferredSize: const Size.fromHeight(1),
      child: Divider(height: 1, color: scheme.outlineVariant),
    ),
  );
}
