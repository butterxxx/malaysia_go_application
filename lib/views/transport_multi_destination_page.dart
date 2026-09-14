import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/transport_multi_destination_controller.dart';
import '../models/transport_location_model.dart';
import '../models/transport_multi_destination_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_multi_destination_widget.dart';
import 'transport_multi_destination_route_details_page.dart';
import 'transportation_details_page.dart';

class TransportMultiDestinationPage extends StatefulWidget {
  final TransportLocationModel origin;
  final List<TransportLocationModel> destinations;

  const TransportMultiDestinationPage({
    super.key,
    required this.origin,
    required this.destinations,
  });

  @override
  State<TransportMultiDestinationPage> createState() =>
      _TransportMultiDestinationPageState();
}

class _TransportMultiDestinationPageState
    extends State<TransportMultiDestinationPage> {
  late final TransportMultiDestinationController controller;

  double? _detailsHeight;

  @override
  void initState() {
    super.initState();

    controller = TransportMultiDestinationController(
      origin: widget.origin,
      destinations: widget.destinations,
    );

    controller.addListener(_refresh);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.loadPlan();
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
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
                  'This optimized route has already been saved.',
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

  Future<void> _changeTransport(int legIndex) async {
    final TransportMultiDestinationPlan? plan = controller.plan;

    if (plan == null || legIndex < 0 || legIndex >= plan.legs.length) {
      return;
    }

    final TransportMultiDestinationLeg leg = plan.legs[legIndex];

    final TransportRecommendationModel? selected =
    await Navigator.push<TransportRecommendationModel>(
      context,
      MaterialPageRoute(
        builder: (_) => TransportMultiDestinationRouteDetailsPage(leg: leg),
      ),
    );

    if (selected == null || !mounted) {
      return;
    }

    await controller.applyRecommendation(
      legIndex: legIndex,
      recommendation: selected,
    );
  }

  Future<void> _viewDetail(int legIndex) async {
    final TransportMultiDestinationPlan? plan = controller.plan;

    if (plan == null || legIndex < 0 || legIndex >= plan.legs.length) {
      return;
    }

    final TransportMultiDestinationLeg leg = plan.legs[legIndex];

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportationDetailsPage(
          route: leg.selectedRecommendation,
          originName: leg.from.name,
          originLatitude: leg.from.latitude,
          originLongitude: leg.from.longitude,
          destinationName: leg.to.name,
          destinationLatitude: leg.to.latitude,
          destinationLongitude: leg.to.longitude,
          onSave: (TransportRecommendationModel recommendation) async {
            await controller.saveLeg(legIndex);
          },
        ),
      ),
    );
  }

  Future<void> _savePlan() async {
    try {
      await controller.savePlan();

      if (!mounted) {
        return;
      }

      await _showSaveSuccessDialog();
    } catch (error) {
      if (!mounted) {
        return;
      }

      final Object duplicateSource =
      controller.errorMessage == null ? error : Exception(controller.errorMessage);

      if (_isDuplicateSaveError(duplicateSource)) {
        await _showDuplicateRouteDialog();
        return;
      }

      await _showSaveFailedDialog();
    }
  }

  void _updateDetailsHeight({
    required double dragDelta,
    required double defaultHeight,
    required double minHeight,
    required double maxHeight,
  }) {
    final double currentHeight = _detailsHeight ?? defaultHeight;

    final double nextHeight = (currentHeight - dragDelta)
        .clamp(minHeight, maxHeight)
        .toDouble();

    setState(() {
      _detailsHeight = nextHeight;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FD),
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
            size: 20,
          ),
        ),
        title: const Text(
          'Optimized Route',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (controller.loading && controller.plan == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: TransportModuleColors.brightBlue),
            SizedBox(height: 14),
            Text(
              'Optimising your route...',
              style: TextStyle(
                color: Color(0xFF718096),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (controller.plan == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.route_outlined,
                color: Color(0xFF8290A3),
                size: 50,
              ),
              const SizedBox(height: 12),
              Text(
                controller.errorMessage ?? 'Unable to prepare route.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF718096), fontSize: 12),
              ),
              const SizedBox(height: 15),
              ElevatedButton(
                onPressed: controller.loadPlan,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    final TransportMultiDestinationPlan plan = controller.plan!;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double totalHeight = constraints.maxHeight;

        const double minHeight = 175;

        final double maxHeight = math.max(
          minHeight,
          math.min(totalHeight * 0.72, totalHeight - 235),
        );

        final double defaultHeight = totalHeight * 0.44;

        final double detailsHeight = (_detailsHeight ?? defaultHeight)
            .clamp(minHeight, maxHeight)
            .toDouble();

        final double mapHeight = totalHeight - detailsHeight;

        return TransportMultiDestinationWidget(
          plan: plan,
          mapHeight: mapHeight,
          detailsHeight: detailsHeight,
          updatingLegIndex: controller.updatingLegIndex,
          saving: controller.saving,
          onChangeTransport: _changeTransport,
          onViewDetail: _viewDetail,
          onSave: _savePlan,
          onDragUpdate: (double delta) {
            _updateDetailsHeight(
              dragDelta: delta,
              defaultHeight: defaultHeight,
              minHeight: minHeight,
              maxHeight: maxHeight,
            );
          },
        );
      },
    );
  }
}
