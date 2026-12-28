import 'package:radiomadhuban/domain/models/storage_limit.dart';
import 'package:radiomadhuban/l10n/generated/app_localizations.dart';

/// `500 MB` or `1 GB`.
String storageLimitText(AppLocalizations l10n, StorageLimit limit) =>
    switch (limit) {
      StorageLimit.mb500 => l10n.sizeMegabytes(500),
      StorageLimit.gb1 => l10n.sizeGigabytes(1),
      StorageLimit.gb2 => l10n.sizeGigabytes(2),
    };
