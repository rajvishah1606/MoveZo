import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:flutter/material.dart';
import '../../../core/utils/image_url_resolver.dart';

class EditableAvatar extends StatelessWidget {
  final String avatarUrl;
  final VoidCallback onCameraTap;
  final bool isLoading;

  const EditableAvatar({
    super.key,
    required this.avatarUrl,
    required this.onCameraTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF2563EB), width: 2),
          ),
          child: SizedBox(
            width: 108,
            height: 108,
            child: ClipOval(child: _AvatarImage(avatarUrl: avatarUrl)),
          ),
        ),
        Positioned(
          bottom: 4,
          right: 4,
          child: CircleAvatar(
            radius: 14,
            backgroundColor: const Color(0xFF2563EB),
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.camera_alt, color: Colors.white, size: 14),
              onPressed: isLoading ? null : onCameraTap,
            ),
          ),
        ),
        if (isLoading)
          const Positioned.fill(
            child: Center(
              child: SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ),
          ),
      ],
    );
  }
}

class _AvatarImage extends StatelessWidget {
  const _AvatarImage({required this.avatarUrl});

  final String avatarUrl;

  @override
  Widget build(BuildContext context) {
    final resolvedUrl = ImageUrlResolver.resolve(avatarUrl);
    if (resolvedUrl.isEmpty) return _fallback();
    return Image.network(
      resolvedUrl,
      fit: BoxFit.cover,
      width: 108,
      height: 108,
      errorBuilder: (_, _, _) => _fallback(),
    );
  }

  Widget _fallback() => const ColoredBox(
    color: Color(0xFFF1F5F9),
    child: AppImageIcon(CommonImages.user, size: 52, color: Color(0xFF64748B)),
  );
}
