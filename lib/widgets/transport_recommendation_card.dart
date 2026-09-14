import 'package:flutter/material.dart';

import '../models/transport_recommendation_model.dart';
import '../utils/transport_module_colors.dart';

class TransportRecommendationCard
    extends StatelessWidget {
  final TransportRecommendationModel
  recommendation;

  final bool isBest;

  final VoidCallback onTap;

  const TransportRecommendationCard({
    super.key,
    required this.recommendation,
    required this.isBest,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap:
      onTap,
      borderRadius:
      BorderRadius.circular(
        18,
      ),
      child: Container(
        padding:
        const EdgeInsets.fromLTRB(
          14,
          14,
          8,
          4,
        ),
        decoration:
        BoxDecoration(
          color:
          Colors.white,
          borderRadius:
          BorderRadius.circular(
            18,
          ),
          border:
          Border.all(
            color: isBest
                ? const Color(
              0xFF9BC4FF,
            )
                : TransportModuleColors
                .borderGrey,
            width:
            isBest
                ? 1.4
                : 1,
          ),
          boxShadow:
          const [
            BoxShadow(
              color:
              Color(
                0x0A000000,
              ),
              blurRadius:
              12,
              offset:
              Offset(
                0,
                4,
              ),
            ),
          ],
        ),
        child:
        Stack(
          clipBehavior:
          Clip.none,
          children: [
            Column(
              crossAxisAlignment:
              CrossAxisAlignment
                  .start,
              children: [
                Row(
                  children: [
                    Container(
                      width:
                      45,
                      height:
                      45,
                      decoration:
                      BoxDecoration(
                        color:
                        _modeColor,
                        borderRadius:
                        BorderRadius
                            .circular(
                          13,
                        ),
                      ),
                      child:
                      Icon(
                        _modeIcon,
                        color:
                        Colors.white,
                        size:
                        24,
                      ),
                    ),
                    const SizedBox(
                      width:
                      10,
                    ),
                    Expanded(
                      child:
                      Column(
                        crossAxisAlignment:
                        CrossAxisAlignment
                            .start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child:
                                Text(
                                  recommendation
                                      .modeLabel,
                                  style:
                                  const TextStyle(
                                    color:
                                    TransportModuleColors
                                        .darkText,
                                    fontSize:
                                    13,
                                    fontWeight:
                                    FontWeight
                                        .w900,
                                  ),
                                ),
                              ),
                              if (isBest) ...[
                                const SizedBox(
                                  width:
                                  6,
                                ),
                                const Text(
                                  '★ Best',
                                  style:
                                  TextStyle(
                                    color:
                                    Color(
                                      0xFF27A85F,
                                    ),
                                    fontSize:
                                    9,
                                    fontWeight:
                                    FontWeight
                                        .w800,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(
                            height:
                            4,
                          ),
                          Text(
                            recommendation
                                .routeSummary,
                            maxLines:
                            2,
                            overflow:
                            TextOverflow
                                .ellipsis,
                            style:
                            const TextStyle(
                              color:
                              TransportModuleColors
                                  .greyText,
                              fontSize:
                              9,
                              height:
                              1.35,
                              fontWeight:
                              FontWeight
                                  .w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    if (recommendation.mode ==
                        TransportRecommendationMode.publicTransport)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: recommendation.transferCount == 0
                              ? const Color(0xFFEAF8F0)
                              : const Color(0xFFFFF4E4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          recommendation.transferCount == 0
                              ? 'Direct'
                              : '${recommendation.transferCount} '
                              '${recommendation.transferCount == 1 ? 'Transfer' : 'Transfers'}',
                          style: TextStyle(
                            color: recommendation.transferCount == 0
                                ? const Color(0xFF2D9B5A)
                                : const Color(0xFFE78A00),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(
                  height:
                  12,
                ),
                Row(
                  children: [
                    Expanded(
                      child:
                      _Metric(
                        label:
                        'Time',
                        value:
                        recommendation
                            .formattedDuration,
                      ),
                    ),
                    Expanded(
                      child:
                      _Metric(
                        label:
                        'Cost',
                        value:
                        recommendation
                            .formattedCost,
                      ),
                    ),
                    Expanded(
                      child:
                      _Metric(
                        label:
                        'Distance',
                        value:
                        recommendation
                            .formattedDistance,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height:
                  9,
                ),
                Row(
                  children: [
                    const Icon(
                      Icons
                          .schedule_outlined,
                      size:
                      14,
                      color:
                      TransportModuleColors
                          .brightBlue,
                    ),
                    const SizedBox(
                      width:
                      5,
                    ),
                    Text(
                      'Arrive around '
                          '${recommendation.formattedArrival}',
                      style:
                      const TextStyle(
                        color:
                        TransportModuleColors
                            .greyText,
                        fontSize:
                        9,
                        fontWeight:
                        FontWeight
                            .w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              right:
              0,
              bottom:
              -6,
              child:
              Image.asset(
                'assets/images/transport/transporttiger.png',
                width:
                58,
                height:
                62,
                fit:
                BoxFit.contain,
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData get _modeIcon {
    switch (recommendation.mode) {
      case TransportRecommendationMode
          .publicTransport:
        return Icons
            .directions_bus_rounded;

      case TransportRecommendationMode
          .walking:
        return Icons
            .directions_walk_rounded;

      case TransportRecommendationMode
          .cycling:
        return Icons
            .directions_bike_rounded;
    }
  }

  Color get _modeColor {
    switch (recommendation.mode) {
      case TransportRecommendationMode
          .publicTransport:
        return TransportModuleColors
            .brightBlue;

      case TransportRecommendationMode
          .walking:
        return TransportModuleColors
            .walkingColor;

      case TransportRecommendationMode
          .cycling:
        return TransportModuleColors
            .cyclingColor;
    }
  }
}

class _Metric
    extends StatelessWidget {
  final String label;
  final String value;

  const _Metric({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment
          .start,
      children: [
        Text(
          label,
          style:
          const TextStyle(
            color:
            TransportModuleColors
                .lightGreyText,
            fontSize:
            8,
          ),
        ),
        const SizedBox(
          height:
          2,
        ),
        Text(
          value,
          maxLines:
          1,
          overflow:
          TextOverflow
              .ellipsis,
          style:
          const TextStyle(
            color:
            TransportModuleColors
                .darkText,
            fontSize:
            10,
            fontWeight:
            FontWeight
                .w800,
          ),
        ),
      ],
    );
  }
}
