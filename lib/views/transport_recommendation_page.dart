import 'package:flutter/material.dart';

import '../controllers/transport_recommendation_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_recommendation_widget.dart';
import 'transport_recommendation_results_page.dart';
import 'transportation_details_page.dart';

class TransportRecommendationPage
    extends StatefulWidget {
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
  State<TransportRecommendationPage>
  createState() =>
      _TransportRecommendationPageState();
}

class _TransportRecommendationPageState
    extends State<
        TransportRecommendationPage> {
  late final TransportRecommendationController
  controller;

  late String originName;
  late double originLatitude;
  late double originLongitude;

  late String destinationName;
  late double destinationLatitude;
  late double destinationLongitude;

  @override
  void initState() {
    super.initState();

    originName =
        widget.originName;

    originLatitude =
        widget.originLatitude;

    originLongitude =
        widget.originLongitude;

    destinationName =
        widget.destinationName;

    destinationLatitude =
        widget.destinationLatitude;

    destinationLongitude =
        widget.destinationLongitude;

    controller =
        TransportRecommendationController();

    controller.addListener(
      _refresh,
    );

    WidgetsBinding.instance
        .addPostFrameCallback(
          (_) {
        _load();
      },
    );
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _load() {
    debugPrint(
      'ORIGIN: $originName | '
          '$originLatitude, $originLongitude',
    );

    debugPrint(
      'DESTINATION: $destinationName | '
          '$destinationLatitude, $destinationLongitude',
    );

    return controller.loadRecommendations(
      originLatitude: originLatitude,
      originLongitude: originLongitude,
      destinationLatitude: destinationLatitude,
      destinationLongitude: destinationLongitude,
    );
  }

  Future<void> _swap() async {
    if (controller.isLoading) {
      return;
    }

    final String oldName =
        originName;

    final double oldLat =
        originLatitude;

    final double oldLon =
        originLongitude;

    setState(() {
      originName =
          destinationName;

      originLatitude =
          destinationLatitude;

      originLongitude =
          destinationLongitude;

      destinationName =
          oldName;

      destinationLatitude =
          oldLat;

      destinationLongitude =
          oldLon;
    });

    await _load();
  }

  void _openDetails(
      TransportRecommendationModel route,
      ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
            TransportationDetailsPage(
              route:
              route,
              originName:
              originName,
              destinationName:
              destinationName,
              onSave:
              _save,
            ),
      ),
    );
  }

  void _openResults() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) =>
            TransportRecommendationResultsPage(
              originName:
              originName,
              destinationName:
              destinationName,
              recommendations:
              controller
                  .filteredResults,
              onSave:
              _save,
            ),
      ),
    );
  }

  Future<void> _save(
      TransportRecommendationModel route,
      ) async {
    try {
      await controller
          .saveRecommendation(
        recommendation:
        route,
        originName:
        originName,
        originLatitude:
        originLatitude,
        originLongitude:
        originLongitude,
        destinationName:
        destinationName,
        destinationLatitude:
        destinationLatitude,
        destinationLongitude:
        destinationLongitude,
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .hideCurrentSnackBar();

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content:
          Text(
            'Route saved successfully.',
          ),
          behavior:
          SnackBarBehavior
              .floating,
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content:
          Text(
            error
                .toString()
                .replaceFirst(
              'Exception: ',
              '',
            ),
          ),
          behavior:
          SnackBarBehavior
              .floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    controller.removeListener(
      _refresh,
    );

    controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
      TransportModuleColors
          .pageBackground,
      appBar:
      AppBar(
        backgroundColor:
        Colors.white,
        surfaceTintColor:
        Colors.white,
        elevation:
        0,
        leading:
        IconButton(
          onPressed:
              () {
            Navigator.pop(
              context,
            );
          },
          icon:
          const Icon(
            Icons
                .arrow_back_ios_new_rounded,
            color:
            TransportModuleColors
                .primaryBlue,
            size:
            18,
          ),
        ),
        title:
        const Text(
          'Transportation Recommendation',
          style:
          TextStyle(
            color:
            TransportModuleColors
                .primaryBlue,
            fontSize:
            16,
            fontWeight:
            FontWeight
                .w900,
          ),
        ),
        centerTitle:
        true,
      ),
      body:
      SafeArea(
        top:
        false,
        child:
        TransportRecommendationWidget(
          controller:
          controller,
          originName:
          originName,
          destinationName:
          destinationName,
          onRetry:
          controller.retry,
          onSwap:
          _swap,
          onViewAll:
          _openResults,
          onOpenDetails:
          _openDetails,
          onSave:
          _save,
        ),
      ),
    );
  }
}