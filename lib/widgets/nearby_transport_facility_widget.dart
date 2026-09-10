import 'package:flutter/material.dart';

import '../models/nearby_transport_facility_model.dart';

class NearbyTransportFacilityCard
    extends StatelessWidget {
  final NearbyTransportFacilityModel
  facility;

  final bool selected;

  final VoidCallback onTap;
  final VoidCallback onNavigate;

  const NearbyTransportFacilityCard({
    super.key,
    required this.facility,
    required this.selected,
    required this.onTap,
    required this.onNavigate,
  });

  static const Color _blue =
  Color(0xFF1649B5);

  @override
  Widget build(
      BuildContext context,
      ) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding:
          const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 13,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(
              0xFFF5F8FF,
            )
                : Colors.white,
            border: Border(
              bottom: BorderSide(
                color:
                Colors.grey.shade200,
              ),
            ),
          ),
          child: Row(
            children: [
              _FacilityIcon(
                type: facility.type,
              ),
              const SizedBox(
                width: 12,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      facility.name,
                      maxLines: 1,
                      overflow:
                      TextOverflow.ellipsis,
                      style:
                      const TextStyle(
                        fontSize: 14,
                        fontWeight:
                        FontWeight.w700,
                        color:
                        Color(
                          0xFF1D2A4A,
                        ),
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      '${facility.estimatedWalkingMinutes} min '
                          '(${facility.formattedDistance})',
                      style:
                      TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                        FontWeight.w500,
                        color:
                        Colors.grey.shade600,
                      ),
                    ),
                    if (facility.type ==
                        NearbyTransportFacilityType
                            .busStop &&
                        facility
                            .routeNumbers
                            .isNotEmpty) ...[
                      const SizedBox(
                        height: 3,
                      ),
                      Text(
                        'Routes: ${facility.routeText}',
                        maxLines: 1,
                        overflow:
                        TextOverflow.ellipsis,
                        style:
                        const TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                          FontWeight.w600,
                          color:
                          Color(
                            0xFF637399,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              SizedBox(
                height: 34,
                child: TextButton(
                  onPressed: onNavigate,
                  style:
                  TextButton.styleFrom(
                    foregroundColor:
                    _blue,
                    backgroundColor:
                    const Color(
                      0xFFF2F6FF,
                    ),
                    padding:
                    const EdgeInsets
                        .symmetric(
                      horizontal: 15,
                    ),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(
                        18,
                      ),
                    ),
                  ),
                  child:
                  const Text(
                    'Navigate',
                    style:
                    TextStyle(
                      fontSize: 11,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FacilityIcon
    extends StatelessWidget {
  final NearbyTransportFacilityType
  type;

  const _FacilityIcon({
    required this.type,
  });

  @override
  Widget build(
      BuildContext context,
      ) {
    final IconData icon;
    final Color color;

    switch (type) {
      case NearbyTransportFacilityType
          .busStop:
        icon =
            Icons.directions_bus_rounded;
        color =
        const Color(0xFF19AA77);
        break;

      case NearbyTransportFacilityType
          .ferry:
        icon =
            Icons.directions_boat_rounded;
        color =
        const Color(0xFF1585DD);
        break;

      case NearbyTransportFacilityType
          .parking:
        icon =
            Icons.local_parking_rounded;
        color =
        const Color(0xFF1477E3);
        break;
    }

    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: color,
        borderRadius:
        BorderRadius.circular(
          10,
        ),
      ),
      alignment:
      Alignment.center,
      child: Icon(
        icon,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}