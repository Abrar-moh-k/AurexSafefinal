import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../../core/constants/app_constants.dart';

class Product3DViewer extends StatelessWidget {
  const Product3DViewer({
    super.key,
    required this.modelUrl,
    this.fallbackImageUrl,
  });

  final String modelUrl;
  final String? fallbackImageUrl;

  bool get _isSupportedModel {
    final path = Uri.tryParse(modelUrl)?.path.toLowerCase() ?? modelUrl.toLowerCase();
    return path.endsWith('.glb') || path.endsWith('.gltf');
  }

  @override
  Widget build(BuildContext context) {
    if (modelUrl.trim().isEmpty || !_isSupportedModel) {
      return _fallback(context, 'ط§ظ„ط¹ط±ط¶ ط«ظ„ط§ط«ظٹ ط§ظ„ط£ط¨ط¹ط§ط¯ ط؛ظٹط± ظ…طھط§ط­ ظ„ظ‡ط°ط§ ط§ظ„ظ…ظ†طھط¬.');
    }

    return Container(
      height: 310,
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(AppColors.border)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          ModelViewer(
            src: modelUrl,
            alt: 'ظ†ظ…ظˆط°ط¬ ط«ظ„ط§ط«ظٹ ط§ظ„ط£ط¨ط¹ط§ط¯ ظ„ظ„ظ…ظ†طھط¬',
            ar: false,
            autoRotate: true,
            cameraControls: true,
            disableZoom: false,
            backgroundColor: Colors.white,
          ),
          Positioned(
            top: 10,
            right: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.90),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                child: Text(
                  'ط§ط³ط­ط¨ ظ„ظ„طھط¯ظˆظٹط± â€¢ ظ‚ط±ظ‘ط¨ ظ„ظ„طھظƒط¨ظٹط±',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback(BuildContext context, String message) {
    return Container(
      height: 240,
      margin: const EdgeInsets.fromLTRB(18, 8, 18, 10),
      decoration: BoxDecoration(
        color: const Color(AppColors.surface),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(AppColors.border)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (fallbackImageUrl != null && fallbackImageUrl!.isNotEmpty)
            Expanded(
              child: Image.network(
                fallbackImageUrl!,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.inventory_2_outlined, size: 64, color: Color(AppColors.brandBurgundy)),
              ),
            )
          else
            const Icon(Icons.view_in_ar_outlined, size: 64, color: Color(AppColors.brandBurgundy)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

