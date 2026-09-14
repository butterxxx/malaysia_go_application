import 'package:flutter/material.dart';

import '../controllers/transport_recommendation_controller.dart';
import '../models/transport_location_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_location_matcher.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_recommendation_widget.dart';
import 'transport_recommendation_results_page.dart';
import 'transportation_details_page.dart';

class TransportRecommendationPage extends StatefulWidget {
  final String originName;
  final double originLatitude;
  final double originLongitude;

  final String destinationName;
  final double destinationLatitude;
  final double destinationLongitude;

  const TransportRecommendationPage({
    super.key,
    required this.originName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationName,
    required this.destinationLatitude,
    required this.destinationLongitude,
  });

  @override
  State<TransportRecommendationPage> createState() =>
      _TransportRecommendationPageState();
}

class _TransportRecommendationPageState
    extends State<TransportRecommendationPage> {
  late final TransportRecommendationController controller;

  late String originName;
  late double originLatitude;
  late double originLongitude;

  late String destinationName;
  late double destinationLatitude;
  late double destinationLongitude;

  @override
  void initState() {
    super.initState();

    originName = widget.originName;
    originLatitude = widget.originLatitude;
    originLongitude = widget.originLongitude;

    destinationName = widget.destinationName;
    destinationLatitude = widget.destinationLatitude;
    destinationLongitude = widget.destinationLongitude;

    controller = TransportRecommendationController();

    controller.initialiseLocationEditors(
      originName: originName,
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationName: destinationName,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );

    controller.addListener(_refresh);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _load({bool forceRefresh = false}) {
    return controller.loadRecommendations(
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
      forceRefresh: forceRefresh,
    );
  }

  TransportLocationModel get _currentOrigin {
    return TransportLocationModel(
      name: originName,
      latitude: originLatitude,
      longitude: originLongitude,
    );
  }

  TransportLocationModel get _currentDestination {
    return TransportLocationModel(
      name: destinationName,
      latitude: destinationLatitude,
      longitude: destinationLongitude,
    );
  }

  bool _samePlace(
      TransportLocationModel first,
      TransportLocationModel second,
      ) {
    return TransportLocationMatcher.isSamePlace(
      first,
      second,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _applyOrigin(TransportLocationModel location) async {
    final TransportLocationModel oldOrigin = _currentOrigin;

    if (_samePlace(location, _currentDestination)) {
      controller.restoreOriginEditor(oldOrigin);
      _showMessage(
        'The destination cannot be the same as your starting point.',
      );
      return;
    }

    controller.selectOrigin(location);

    setState(() {
      originName = location.name;
      originLatitude = location.latitude;
      originLongitude = location.longitude;
    });

    await _load();
  }

  Future<void> _applyDestination(TransportLocationModel location) async {
    final TransportLocationModel oldDestination = _currentDestination;

    if (_samePlace(location, _currentOrigin)) {
      controller.restoreDestinationEditor(oldDestination);
      _showMessage(
        'The destination cannot be the same as your starting point.',
      );
      return;
    }

    controller.selectDestination(location);

    setState(() {
      destinationName = location.name;
      destinationLatitude = location.latitude;
      destinationLongitude = location.longitude;
    });

    await _load();
  }

  Future<void> _resolveOrigin() async {
    if (controller.isLoading || controller.isResolvingOrigin) {
      return;
    }

    final TransportLocationModel? location = await controller.resolveOrigin();

    if (!mounted) {
      return;
    }

    if (location == null) {
      controller.restoreOriginEditor(_currentOrigin);
      _showMessage('Unable to find that starting point.');
      return;
    }

    await _applyOrigin(location);
  }

  Future<void> _resolveDestination() async {
    if (controller.isLoading || controller.isResolvingDestination) {
      return;
    }

    final TransportLocationModel? location = await controller
        .resolveDestination();

    if (!mounted) {
      return;
    }

    if (location == null) {
      controller.restoreDestinationEditor(_currentDestination);
      _showMessage('Unable to find that destination.');
      return;
    }

    await _applyDestination(location);
  }

  Future<void> _swap() async {
    if (controller.isLoading) {
      return;
    }

    final TransportLocationModel oldOrigin = _currentOrigin;
    final TransportLocationModel oldDestination = _currentDestination;

    setState(() {
      originName = oldDestination.name;
      originLatitude = oldDestination.latitude;
      originLongitude = oldDestination.longitude;

      destinationName = oldOrigin.name;
      destinationLatitude = oldOrigin.latitude;
      destinationLongitude = oldOrigin.longitude;
    });

    controller.setEditorLocations(
      origin: oldDestination,
      destination: oldOrigin,
    );

    await _load();
  }

  void _openDetails(TransportRecommendationModel route) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportationDetailsPage(
          route: route,
          originName: originName,
          destinationName: destinationName,
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
          onSave: _save,
          saveFeedbackHandledExternally: true,
        ),
      ),
    );
  }

  void _openResults() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportRecommendationResultsPage(
          originName: originName,
          destinationName: destinationName,
          originLatitude: originLatitude,
          originLongitude: originLongitude,
          destinationLatitude: destinationLatitude,
          destinationLongitude: destinationLongitude,
          recommendations: controller.filteredResults,
          onSave: _save,
        ),
      ),
    );
  }

  Future<void> _save(TransportRecommendationModel route) async {
    try {
      await controller.saveRecommendation(
        recommendation: route,
        originName: originName,
        originLatitude: originLatitude,
        originLongitude: originLongitude,
        destinationName: destinationName,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      if (!mounted) {
        return;
      }

      await _showSaveSuccessDialog();
    } catch (error) {
      if (!mounted) {
        return;
      }

      if (_isDuplicateSaveError(error)) {
        await _showDuplicateRouteDialog();
        return;
      }

      await _showSaveFailedDialog();
    }
  }


  Future<void> _showSaveSuccessDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/ky/reminder_success.png',
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Route Saved',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Your transportation route has been saved successfully.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF5F6F82),
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'You can view it anytime from Saved Routes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF8794A5),
                    fontSize: 13,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TransportModuleColors.brightBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showSaveFailedDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/tiger_with_cross.png',
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Unable to Save Route',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unable to save route. Please try again.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF5F6F82),
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TransportModuleColors.brightBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showDuplicateRouteDialog() async {
    if (!mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/tiger_with_cross.png',
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 18),
                const Text(
                  'Route Already Saved',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: TransportModuleColors.primaryBlue,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'This route has already been saved.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF5F6F82),
                    fontSize: 15,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TransportModuleColors.brightBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'OK',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isDuplicateSaveError(Object error) {
    final String message = error
        .toString()
        .replaceFirst('Exception: ', '')
        .toLowerCase();

    return message.contains('already been saved') ||
        message.contains('already saved') ||
        message.contains('duplicate') ||
        message.contains('unique constraint') ||
        message.contains('duplicate key');
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TransportModuleColors.pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: TransportModuleColors.primaryBlue,
            size: 18,
          ),
        ),
        title: const Text(
          'Transportation Recommendation',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: TransportRecommendationWidget(
          controller: controller,
          originName: originName,
          destinationName: destinationName,
          onRetry: controller.retry,
          onSwap: _swap,
          onOriginSelected: _applyOrigin,
          onDestinationSelected: _applyDestination,
          onOriginSubmitted: _resolveOrigin,
          onDestinationSubmitted: _resolveDestination,
          onViewAll: _openResults,
          onOpenDetails: _openDetails,
          onSave: _save,
        ),
      ),
    );
  }
}
