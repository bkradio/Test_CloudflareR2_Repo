import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:radiomadhuban/config/media_config.dart';
import 'package:radiomadhuban/data/services/episodes/catalog_source.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

/// The sample list shipped with the app, used until a bucket address is set.
class SampleCatalogSource implements CatalogSource {
  SampleCatalogSource({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  @override
  Future<CatalogDownload> download() async {
    try {
      final text = await _bundle.loadString(MediaConfig.sampleCatalogAsset);
      return CatalogDownloaded(EpisodeCatalog.fromJson(jsonDecode(text)));
    } on Object {
      return const CatalogRejected();
    }
  }
}
