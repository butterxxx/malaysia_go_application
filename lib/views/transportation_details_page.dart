import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/transportation_details_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transportation_details_widget.dart';

class TransportationDetailsPage extends StatefulWidget {
  final TransportRecommendationModel route;

  final String originName;
  final String destinationName;

  final double originLatitude;
  final double originLongitude;
  final double destinationLatitude;
  final double destinationLongitude;

  final Future<void> Function(TransportRecommendationModel)? onSave;

  final bool simpleRouteMode;

  final bool saveFeedbackHandledExternally;

  const TransportationDetailsPage({
    super.key,
    required this.route,
    required this.originName,
    required this.destinationName,
    required this.originLatitude,
    required this.originLongitude,
    required this.destinationLatitude,
    required this.destinationLongitude,
    this.onSave,
    this.simpleRouteMode = false,
    this.saveFeedbackHandledExternally = false,
  });

  @override
  State<TransportationDetailsPage> createState() =>
      _TransportationDetailsPageState();
}

class _TransportationDetailsPageState extends State<TransportationDetailsPage> {
  late final TransportationDetailsController _controller;

  @override
  void initState() {
    super.initState();

    _controller = TransportationDetailsController();

    _controller.addListener(_refresh);

    if (widget.simpleRouteMode) {
      _controller.loadSimpleRoute(
        originLatitude: widget.originLatitude,
        originLongitude: widget.originLongitude,
        destinationLatitude: widget.destinationLatitude,
        destinationLongitude: widget.destinationLongitude,
      );

      return;
    }

    _controller.loadRoute(
      route: widget.route,
      originName: widget.originName,
      originLatitude: widget.originLatitude,
      originLongitude: widget.originLongitude,
      destinationName: widget.destinationName,
      destinationLatitude: widget.destinationLatitude,
      destinationLongitude: widget.destinationLongitude,
    );
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _goToCurrentLocation() async {
    final bool success = await _controller.goToCurrentLocation();

    if (!mounted || success) {
      return;
    }

    final String? message = _controller.locationError;

    if (message == null) {
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _saveRoute() async {
    if (widget.simpleRouteMode) {
      return;
    }

    final Future<void> Function(TransportRecommendationModel)? onSave =
        widget.onSave;

    if (onSave == null) {
      return;
    }

    try {
      await _controller.saveRoute(route: widget.route, onSave: onSave);

      if (!mounted) {
        return;
      }

      if (!widget.saveFeedbackHandledExternally) {
        await _showSaveSuccessDialog();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      if (widget.saveFeedbackHandledExternally) {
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
    _controller.removeListener(_refresh);

    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FD),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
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
        title: Text(
          widget.simpleRouteMode ? 'Route Details' : 'Transportation Details',
          style: const TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double totalHeight = constraints.maxHeight;

          const double minHeight = 165;

          final double maximumFactor = widget.simpleRouteMode ? 0.55 : 0.70;

          final double maxHeight = math.max(
            minHeight,
            math.min(totalHeight * maximumFactor, totalHeight - 245),
          );

          final double defaultHeight =
              totalHeight * (widget.simpleRouteMode ? 0.34 : 0.43);

          final double detailsHeight =
          (_controller.detailsHeight ?? defaultHeight)
              .clamp(minHeight, maxHeight)
              .toDouble();

          final double mapHeight = totalHeight - detailsHeight;

          return TransportationDetailsWidget(
            route: widget.route,
            originName: widget.originName,
            destinationName: widget.destinationName,
            mapHeight: mapHeight,
            detailsHeight: detailsHeight,
            controller: _controller,
            simpleRouteMode: widget.simpleRouteMode,
            onCurrentLocation: _goToCurrentLocation,
            onSave: _saveRoute,
            onDragUpdate: (double delta) {
              _controller.updateDetailsHeight(
                dragDelta: delta,
                defaultHeight: defaultHeight,
                minHeight: minHeight,
                maxHeight: maxHeight,
              );
            },
          );
        },
      ),
    );
  }
}
