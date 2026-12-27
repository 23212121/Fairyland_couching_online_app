import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

class CatalogEmbed extends StatelessWidget {
  const CatalogEmbed({super.key, required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    final viewType = 'catalog-embed-${url.hashCode}';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final iframe = html.IFrameElement()
        ..src = url
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allowFullscreen = true
        ..setAttribute('allowfullscreen', 'true')
        ..allow = 'accelerometer; clipboard-write; encrypted-media; gyroscope; picture-in-picture';
      return iframe;
    });
    return HtmlElementView(viewType: viewType);
  }
}
