import 'package:flutter/material.dart';

import '../controllers/transport_saved_routes_controller.dart';
import '../models/transport_recommendation_model.dart';
import '../models/transport_saved_route_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_saved_routes_widget.dart';
import 'transport_multi_destination_page.dart';
import 'transportation_details_page.dart';

class TransportSavedRoutesPage extends StatefulWidget {
  const TransportSavedRoutesPage({super.key});

  @override
  State<TransportSavedRoutesPage> createState() =>
      _TransportSavedRoutesPageState();
}

class _TransportSavedRoutesPageState extends State<TransportSavedRoutesPage> {
  late final TransportSavedRoutesController controller;

  @override
  void initState() {
    super.initState();

    controller = TransportSavedRoutesController();

    controller.addListener(_refresh);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.load();
    });
  }

  void _refresh() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    controller.removeListener(_refresh);

    controller.dispose();

    super.dispose();
  }

  Future<void> _openTransportationRoute(
    TransportSavedTransportationRoute savedRoute,
  ) async {
    try {
      final TransportRecommendationModel route = savedRoute.toRecommendation();

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TransportationDetailsPage(
            route: route,
            originName: savedRoute.originName,
            originLatitude: savedRoute.originLatitude,
            originLongitude: savedRoute.originLongitude,
            destinationName: savedRoute.destinationName,
            destinationLatitude: savedRoute.destinationLatitude,
            destinationLongitude: savedRoute.destinationLongitude,
            onSave: (TransportRecommendationModel recommendation) async {},
          ),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Unable to open this saved route.');
    }
  }

  Future<void> _openOptimizedRoute(TransportSavedOptimizedRoute route) async {
    if (route.destinations.length < 2) {
      _showMessage(
        'This optimized route does not contain enough destinations.',
      );

      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TransportMultiDestinationPage(
          origin: route.origin,
          destinations: route.destinations,
        ),
      ),
    );
  }

  Future<void> _deleteTransportationRoute(
    TransportSavedTransportationRoute route,
  ) async {
    final bool confirmed = await _confirmDelete(route.title);

    if (!confirmed) {
      return;
    }

    try {
      await controller.deleteTransportationRoute(route);

      if (!mounted) {
        return;
      }

      _showMessage('Saved route removed.');
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Unable to remove this route.');
    }
  }

  Future<void> _deleteOptimizedRoute(TransportSavedOptimizedRoute route) async {
    final bool confirmed = await _confirmDelete(route.title);

    if (!confirmed) {
      return;
    }

    try {
      await controller.deleteOptimizedRoute(route);

      if (!mounted) {
        return;
      }

      _showMessage('Optimized route removed.');
    } catch (_) {
      if (!mounted) {
        return;
      }

      _showMessage('Unable to remove this route.');
    }
  }

  Future<bool> _confirmDelete(String title) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: const Text(
            'Remove Saved Route?',
            style: TextStyle(
              color: TransportModuleColors.primaryBlue,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Text(
            'Remove "$title" from your saved routes?',
            style: const TextStyle(color: Color(0xFF66778A)),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                elevation: 0,
                backgroundColor: const Color(0xFFE23B4D),
                foregroundColor: Colors.white,
              ),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    return result ?? false;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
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
        title: const Text(
          'Saved Routes',
          style: TextStyle(
            color: TransportModuleColors.primaryBlue,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: TransportSavedRoutesWidget(
        controller: controller,
        onTabChanged: controller.setTab,
        onRefresh: controller.refresh,
        onTransportationTap: _openTransportationRoute,
        onOptimizedTap: _openOptimizedRoute,
        onDeleteTransportation: _deleteTransportationRoute,
        onDeleteOptimized: _deleteOptimizedRoute,
      ),
    );
  }
}
