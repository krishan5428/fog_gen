/// FogShield panels as sold: Trade and MRP price list, Jan 2026.
/// Accessories (fluid bags, stands, batteries, AVR) are not panels and are
/// not listed. See docs/PLAN_PANEL_MODELS.md.
enum FogShieldProduct {
  pro('FogShield Pro'),
  nexus('FogShield Nexus');

  const FogShieldProduct(this.title);
  final String title;
}

class FogShieldModel {
  const FogShieldModel({
    required this.product,
    required this.code,
    required this.cubicFeet,
  });

  final FogShieldProduct product;

  /// Price-list model code, e.g. "SEC FSG1A MG4I". Saved as `pnl_model`.
  final String code;

  /// Fogging volume in cubic feet.
  final int cubicFeet;

  /// MG4I: IP + GSM → IP form. MG4: 4G → G4 (MQTT) form.
  bool get hasIp => code.endsWith('MG4I');

  /// "MG4I" or "MG4".
  String get variant => code.split(' ').last;

  /// Saved as `panel_name`: product, size and variant. Unique per model.
  /// "cu ft" rather than "ft³" so the name is plain ASCII in the database.
  String get panelName => '${product.title} $cubicFeet cu ft ($variant)';

  /// Shown under the model in the list.
  String get connectionLabel =>
      hasIp ? 'IP, SMS fallback' : 'MQTT, SMS fallback';
}

class FogShieldModels {
  FogShieldModels._();

  static const List<FogShieldModel> all = [
    // FogShield Pro — GSM, 4G & IP
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1A MG4I',
      cubicFeet: 4590,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1B MG4I',
      cubicFeet: 7000,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1E MG4I',
      cubicFeet: 17500,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1H MG4I',
      cubicFeet: 28000,
    ),
    // FogShield Pro — GSM & 4G
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1A MG4',
      cubicFeet: 4590,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1B MG4',
      cubicFeet: 7000,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1E MG4',
      cubicFeet: 17500,
    ),
    FogShieldModel(
      product: FogShieldProduct.pro,
      code: 'SEC FSG1H MG4',
      cubicFeet: 28000,
    ),
    // FogShield Nexus — IP, 4G, SMS & voice
    FogShieldModel(
      product: FogShieldProduct.nexus,
      code: 'SEC FSAG1A MG4I',
      cubicFeet: 4590,
    ),
    FogShieldModel(
      product: FogShieldProduct.nexus,
      code: 'SEC FSAG1B MG4I',
      cubicFeet: 7000,
    ),
    // FogShield Nexus — 4G, SMS & voice
    FogShieldModel(
      product: FogShieldProduct.nexus,
      code: 'SEC FSAG1A MG4',
      cubicFeet: 4590,
    ),
    FogShieldModel(
      product: FogShieldProduct.nexus,
      code: 'SEC FSAG1B MG4',
      cubicFeet: 7000,
    ),
  ];

  static List<FogShieldModel> of(FogShieldProduct product) =>
      all.where((m) => m.product == product).toList();

  /// The model a saved `panel_name` belongs to; null for older names
  /// ("FogShield Pro", "FogShield Edge", FireNex G4 names).
  static FogShieldModel? byPanelName(String panelName) {
    for (final m in all) {
      if (m.panelName == panelName.trim()) return m;
    }
    return null;
  }
}
