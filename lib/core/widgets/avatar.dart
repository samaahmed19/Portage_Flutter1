import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../di/locator.dart';
import '../network/api_client.dart';

/// A person's photo, loaded with the session token (photos are never public URLs).
/// Keyed by user id + photo version, so a new upload refreshes every avatar at once.
class AppAvatar extends StatefulWidget {
  const AppAvatar({super.key, required this.userId, required this.name, required this.hasPhoto, required this.version, this.radius = 22});

  final String userId;
  final String name;
  final bool hasPhoto;
  final int version;
  final double radius;

  @override
  State<AppAvatar> createState() => _AppAvatarState();
}

class _AppAvatarState extends State<AppAvatar> {
  static final Map<String, Uint8List> _cache = {};
  Uint8List? _bytes;

  String get _key => '${widget.userId}:${widget.version}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AppAvatar old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId || old.version != widget.version || old.hasPhoto != widget.hasPhoto) _load();
  }

  Future<void> _load() async {
    if (!widget.hasPhoto) {
      setState(() => _bytes = null);
      return;
    }
    final cached = _cache[_key];
    if (cached != null) {
      setState(() => _bytes = cached);
      return;
    }
    final res = await sl<ApiClient>().bytes('/accounts/${widget.userId}/photo');
    res.fold((_) => null, (b) {
      _cache[_key] = b;
      if (mounted) setState(() => _bytes = b);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = widget.name.trim().isEmpty ? '?' : widget.name.trim().characters.first.toUpperCase();
    return CircleAvatar(
      radius: widget.radius,
      backgroundColor: scheme.primaryContainer,
      foregroundImage: _bytes == null ? null : MemoryImage(_bytes!),
      child: Text(initial, style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w600, fontSize: widget.radius * 0.8)),
    );
  }
}
