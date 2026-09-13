import 'package:flutter/material.dart';

import '../controllers/transport_multi_destination_controller.dart';
import '../models/transport_location_model.dart';
import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';
import '../widgets/transport_multi_destination_widget.dart';

class TransportMultiDestinationPage extends StatefulWidget {
  final TransportLocationModel? initialOrigin;

  const TransportMultiDestinationPage({super.key, this.initialOrigin});

  @override
  State<TransportMultiDestinationPage> createState() =>
      _TransportMultiDestinationPageState();
}

class _TransportMultiDestinationPageState
    extends State<TransportMultiDestinationPage> {
  late final TransportMultiDestinationController controller;

  @override
  void initState() {
    super.initState();

    controller = TransportMultiDestinationController(
      initialOrigin: widget.initialOrigin,
    );

    controller.addListener(_refresh);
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
            size: 20,
          ),
        ),
        title: const Text(
          'Multi-Destination',
          style: TextStyle(
            color: TransportModuleColors.darkText,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        centerTitle: true,
      ),
      body: TransportMultiDestinationWidget(
        controller: controller,
        onOptimise: () {
          FocusScope.of(context).unfocus();

          controller.optimiseRoute();
        },
        onEditPlan: controller.editPlan,
        onSelectRecommendation:
            (int legIndex, TransportRecommendationModel recommendation) async {
              await controller.selectRecommendation(
                legIndex: legIndex,
                recommendation: recommendation,
              );
            },
      ),
    );
  }
}
