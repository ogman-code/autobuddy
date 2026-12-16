import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/document_types.dart';

String documentLabel(AppLocalizations l, DocumentCategory c) => switch (c) {
  DocumentCategory.invoice => l.dcInvoice,
  DocumentCategory.serviceBook => l.dcServiceBook,
  DocumentCategory.inspection => l.dcInspection,
  DocumentCategory.insurance => l.exInsurance,
  DocumentCategory.registration => l.dcRegistration,
  DocumentCategory.title => l.dcTitle,
  DocumentCategory.purchase => l.dcPurchase,
  DocumentCategory.warranty => l.dcWarranty,
  DocumentCategory.other => l.catOther,
};

IconData documentIcon(DocumentCategory c) => switch (c) {
  DocumentCategory.invoice => Icons.receipt_long_rounded,
  DocumentCategory.serviceBook => Icons.menu_book_rounded,
  DocumentCategory.inspection => Icons.verified_rounded,
  DocumentCategory.insurance => Icons.shield_rounded,
  DocumentCategory.registration => Icons.badge_rounded,
  DocumentCategory.title => Icons.article_rounded,
  DocumentCategory.purchase => Icons.handshake_rounded,
  DocumentCategory.warranty => Icons.workspace_premium_rounded,
  DocumentCategory.other => Icons.description_rounded,
};
