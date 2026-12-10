import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/data/pojo/panel_data.dart';
import '../../../utils/auth_helper.dart';
import '../../cubit/mappings/panel_sim_number_cubit.dart';
import '../../cubit/mappings/site_cubit.dart';
import '../../cubit/panel/panel_cubit.dart';
import 'package:fog_gen_new/core/logging/app_logger.dart';

class PanelListViewModel extends ChangeNotifier {
  // State Variables
  String currentFilterType = 'ALL';

  /// Site chip on Home; null = all sites.
  String? siteFilter;
  int? userId;
  List<PanelData> _allPanels = [];
  List<PanelData> filteredPanelList = [];
  bool loadFailed = false;

  /// Every panel of the user, whatever the filter.
  List<PanelData> get allPanels => List.unmodifiable(_allPanels);

  /// Site names for the Home chips (sorted, no blanks).
  List<String> get sites => _extractSiteNames(_allPanels);

  /// A filter hides some panels.
  bool get isFiltered => siteFilter != null || currentFilterType != 'ALL';

  // -- Initialization Logic --

  Future<void> initialLoad(BuildContext context) async {
    final fetchedId = await SharedPreferenceHelper.getUserId();
    if (fetchedId != null && context.mounted) {
      AppLogger.d("used userId: $fetchedId");
      userId = fetchedId;
      fetchPanels(context);
    }
  }

  void fetchPanels(BuildContext context) {
    if (userId != null) {
      context.read<PanelCubit>().getPanel(userId: userId.toString());
    }
  }

  // -- State Handlers (Called from BlocListener in UI) --

  void handleLoading() {
    loadFailed = false;
    notifyListeners();
  }

  void handleSuccess(BuildContext context, List<PanelData> panels) {
    _allPanels = panels;
    loadFailed = false;

    // Apply current filter immediately upon fresh data
    _applyFilterInternal();

    // Extract and update dependent Cubits
    final siteNames = _extractSiteNames(panels);
    final simNumbers = _extractPanelSimNumbers(panels);

    context.read<SiteCubit>().setSites(siteNames);
    context.read<PanelSimNumberCubit>().setPanelSimNumbers(simNumbers);

    notifyListeners();
  }

  void handleFailure() {
    loadFailed = true;
    notifyListeners();
  }

  // -- Logic / Helpers --

  void setFilter(String newFilter) {
    currentFilterType = newFilter;
    _applyFilterInternal();
    notifyListeners();
  }

  void setSite(String? site) {
    siteFilter = site;
    _applyFilterInternal();
    notifyListeners();
  }

  /// Back to every panel (site chip and type filter).
  void clearFilters() {
    siteFilter = null;
    currentFilterType = 'ALL';
    _applyFilterInternal();
    notifyListeners();
  }

  void _applyFilterInternal() {
    // A site that's gone (panel deleted/renamed) no longer filters.
    if (siteFilter != null && !sites.contains(siteFilter)) siteFilter = null;
    final type = currentFilterType.toUpperCase();
    filteredPanelList = _allPanels.where((panel) {
      final typeOk = type == 'ALL' || panel.panelType.toUpperCase() == type;
      final siteOk = siteFilter == null || panel.siteName.trim() == siteFilter;
      return typeOk && siteOk;
    }).toList();
  }

  List<String> _extractSiteNames(List<PanelData> panels) {
    return panels
        .map((panel) => panel.siteName.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  List<String> _extractPanelSimNumbers(List<PanelData> panels) {
    return panels
        .map((panel) => panel.panelSimNumber.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }
}
