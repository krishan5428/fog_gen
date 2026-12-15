import 'package:flutter/material.dart';
import '../../constants/fogshield_models.dart';
import '../../constants/strings.dart';
import '../../features/mqtt/screens/add_mqtt_panel.dart';
import '../screens/add_panel/add_ip_gprs_panel.dart';
import '../widgets/vertical_gap.dart';
import 'package:fog_gen_new/app/design_tokens.dart';

/// Add panel, step 1: product (Pro / Nexus); step 2: price-list model.
/// MG4I (IP + GSM) → IP form; MG4 (4G) → G4 (MQTT) form.
/// See docs/PLAN_PANEL_MODELS.md.
class PanelTypeDialog extends StatefulWidget {
  const PanelTypeDialog({super.key});

  @override
  State<PanelTypeDialog> createState() => _PanelTypeDialogState();
}

class _PanelTypeDialogState extends State<PanelTypeDialog> {
  FogShieldProduct? _product;

  static const _logos = {
    FogShieldProduct.pro: 'assets/images/pro_logo.png',
    FogShieldProduct.nexus: 'assets/images/nexus_logo.png',
  };

  @override
  Widget build(BuildContext context) {
    final product = _product;
    return Dialog(
      backgroundColor: context.tokens.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildTitle(
                    product == null ? 'Select FOG PANEL Type' : product.title,
                    onBack: product == null
                        ? null
                        : () => setState(() => _product = null),
                  ),
                  const SizedBox(height: 25),
                  if (product == null)
                    for (final p in FogShieldProduct.values)
                      _buildCard(
                        imagePath: _logos[p]!,
                        title: p.title,
                        aspectRatio: 6 / 3,
                        onTap: () => setState(() => _product = p),
                      )
                  else
                    for (final m in FogShieldModels.of(product))
                      _buildModelTile(context, m),
                ],
              ),
            ),
          ),

          // Floating close button
          Positioned(
            top: -10,
            right: -10,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: context.tokens.surface,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppPalette.shadowStrong,
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(Icons.close, size: 20, color: context.tokens.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitle(String text, {VoidCallback? onBack}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: context.tokens.ink,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          if (onBack != null)
            GestureDetector(
              onTap: onBack,
              child: Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(
                  Icons.arrow_back,
                  color: context.tokens.onInk,
                  size: 18,
                ),
              ),
            ),
          Expanded(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.tokens.onInk,
                fontWeight: FontWeight.bold,
                fontSize: 14,
                letterSpacing: 0.5,
              ),
            ),
          ),
          if (onBack != null) const SizedBox(width: 26),
        ],
      ),
    );
  }

  /// Model card: device name (price-list code), size below it, a small
  /// connection icon on the left and the arrow centred on the right.
  Widget _buildModelTile(BuildContext context, FogShieldModel model) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        key: ValueKey('model-${model.code}'),
        color: context.tokens.surface,
        elevation: 1.5,
        shadowColor: AppPalette.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: context.tokens.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => model.hasIp
                    ? AddPanelFormScreen(
                        panelType: 'FOGGER PANEL',
                        panelName: model.panelName,
                      )
                    : AddMqttPanelPage(
                        panelType: fourGComPanelType,
                        panelName: model.panelName,
                      ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // IP model (MG4I) or 4G model (MG4).
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.tokens.ink.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    model.hasIp ? Icons.lan : Icons.cell_tower,
                    color: context.tokens.ink,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        model.code,
                        style: TextStyle(
                          color: context.tokens.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${model.cubicFeet} cu ft',
                        style: TextStyle(
                          color: context.tokens.inkSoft,
                          fontWeight: FontWeight.w500,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right, color: context.tokens.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard({
    required String imagePath,
    required String title,
    required double aspectRatio,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Card(
        elevation: 3,
        shadowColor: AppPalette.shadow,
        color: context.tokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: context.tokens.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: aspectRatio,
                  child: Image.asset(imagePath, fit: BoxFit.contain),
                ),
                const VerticalSpace(),
                Text(
                  title,
                  style: TextStyle(
                    color: context.tokens.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
