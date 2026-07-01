import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/realtime_sync_service.dart';
import '../../services/resort_content_service.dart';

/// Provides live resort CMS data to customer screens with realtime refresh.
class ResortContentScope extends InheritedWidget {
  const ResortContentScope({
    super.key,
    required this.data,
    required this.loading,
    required this.refresh,
    required super.child,
  });

  final ResortContentData? data;
  final bool loading;
  final Future<void> Function() refresh;

  static ResortContentScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<ResortContentScope>();
  }

  static ResortContentData? dataOf(BuildContext context) =>
      maybeOf(context)?.data;

  @override
  bool updateShouldNotify(ResortContentScope oldWidget) =>
      oldWidget.data != data || oldWidget.loading != loading;
}

/// Host widget that loads content and listens for Supabase realtime updates.
class ResortContentHost extends StatefulWidget {
  const ResortContentHost({super.key, required this.child});

  final Widget child;

  @override
  State<ResortContentHost> createState() => _ResortContentHostState();
}

class _ResortContentHostState extends State<ResortContentHost> {
  ResortContentData? _data;
  bool _loading = true;
  StreamSubscription<void>? _contentSub;
  StreamSubscription<void>? _catalogSub;

  @override
  void initState() {
    super.initState();
    _load();
    _contentSub =
        RealtimeSyncService.instance.subscribeContent(() => _load());
    _catalogSub =
        RealtimeSyncService.instance.subscribeRoomCatalog(() => _load());
  }

  @override
  void dispose() {
    _contentSub?.cancel();
    _catalogSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await ResortContentService.instance.load();
      if (mounted) {
        setState(() {
          _data = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResortContentScope(
      data: _data,
      loading: _loading,
      refresh: _load,
      child: widget.child,
    );
  }
}
