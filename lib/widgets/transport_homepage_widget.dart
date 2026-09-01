import 'package:flutter/material.dart';

class TransportHomeColors {
  static const Color primaryBlue = Color(0xFF0A2F83);
  static const Color brightBlue = Color(0xFF1677FF);
  static const Color darkText = Color(0xFF111B35);
  static const Color greyText = Color(0xFF68758D);
  static const Color pageBackground = Color(0xFFF6F8FC);
}

class TransportHeader extends StatelessWidget {
  final VoidCallback onNotificationTap;

  const TransportHeader({
    super.key,
    required this.onNotificationTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 275,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/transport_header.png',
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
            ),
          ),
          const Positioned(
            left: 30,
            top: 25,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Good morning,',
                  style: TextStyle(
                    color: TransportHomeColors.primaryBlue,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                  ),
                ),
                SizedBox(height: 5),
                Row(
                  children: [
                    Text(
                      'Traveler!',
                      style: TextStyle(
                        color: TransportHomeColors.primaryBlue,
                        fontSize: 32,
                        fontWeight: FontWeight.w900,
                        height: 1,
                      ),
                    ),
                    SizedBox(width: 7),
                    Text(
                      '👋',
                      style: TextStyle(
                        fontSize: 26,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Text(
                  'Plan smart, travel better',
                  style: TextStyle(
                    color: Color(0xFF40577F),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 14,
            right: 17,
            child: InkWell(
              onTap: onNotificationTap,
              borderRadius: BorderRadius.circular(50),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.notifications_none_rounded,
                      color: TransportHomeColors.primaryBlue,
                      size: 26,
                    ),
                    Positioned(
                      top: 7,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF3F4F),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TransportSearchLocationCard extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String location;
  final VoidCallback onSearch;
  final VoidCallback onLocationTap;

  const TransportSearchLocationCard({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.location,
    required this.onSearch,
    required this.onLocationTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.09),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 65,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 17,
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    color: TransportHomeColors.primaryBlue,
                    size: 27,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      keyboardType: TextInputType.text,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) {
                        onSearch();
                      },
                      style: const TextStyle(
                        color: TransportHomeColors.primaryBlue,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'Where would you like to go?',
                        hintStyle: TextStyle(
                          color: TransportHomeColors.primaryBlue,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  InkWell(
                    onTap: () {
                      if (controller.text.isNotEmpty) {
                        controller.clear();
                      }

                      focusNode.requestFocus();
                    },
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      width: 33,
                      height: 33,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF2F5FA),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        controller.text.isNotEmpty
                            ? Icons.close_rounded
                            : Icons.search_rounded,
                        color: TransportHomeColors.primaryBlue,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 17,
            ),
            child: Divider(
              height: 1,
              thickness: 1,
              color: Colors.grey.shade200,
            ),
          ),
          InkWell(
            onTap: onLocationTap,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(22),
            ),
            child: SizedBox(
              height: 73,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_rounded,
                      size: 25,
                      color: TransportHomeColors.primaryBlue,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current Location',
                            style: TextStyle(
                              color: TransportHomeColors.greyText,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            location,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: TransportHomeColors.primaryBlue,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 33,
                      height: 33,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF3F6FB),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.my_location_rounded,
                        color: TransportHomeColors.primaryBlue,
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TransportFeatureGrid extends StatelessWidget {
  final VoidCallback onRecommendationTap;
  final VoidCallback onNearbyTap;
  final VoidCallback onOptimizerTap;
  final VoidCallback onSavedTap;

  const TransportFeatureGrid({
    super.key,
    required this.onRecommendationTap,
    required this.onNearbyTap,
    required this.onOptimizerTap,
    required this.onSavedTap,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 9,
      crossAxisSpacing: 10,
      mainAxisExtent: 80,
      children: [
        _TransportFeatureCard(
          icon: Icons.directions_bus_rounded,
          color: const Color(0xFF1677FF),
          title: 'Transportation',
          subtitle: 'Recommendation',
          onTap: onRecommendationTap,
        ),
        _TransportFeatureCard(
          icon: Icons.location_on_rounded,
          color: const Color(0xFF18B66C),
          title: 'Nearby',
          subtitle: 'Transportation',
          onTap: onNearbyTap,
        ),
        _TransportFeatureCard(
          icon: Icons.route_rounded,
          color: const Color(0xFF8A4FF5),
          title: 'Route Optimizer',
          subtitle: 'Multi-destination',
          onTap: onOptimizerTap,
        ),
        _TransportFeatureCard(
          icon: Icons.star_rounded,
          color: const Color(0xFFFFA313),
          title: 'Saved Routes',
          subtitle: '& History',
          onTap: onSavedTap,
        ),
      ],
    );
  }
}

class _TransportFeatureCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _TransportFeatureCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.045),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 47,
                height: 47,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 27,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportHomeColors.darkText,
                        fontSize: 13.5,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: TransportHomeColors.darkText,
                        fontSize: 11,
                        height: 1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TransportExploreBanner extends StatelessWidget {
  final VoidCallback onTap;

  const TransportExploreBanner({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 122,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  'assets/images/transport_explore_bg.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                ),
              ),
              Positioned(
                left: 5,
                bottom: -3,
                child: Image.asset(
                  'assets/images/transport_explore_tiger.png',
                  width: 76,
                  height: 98,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                ),
              ),
              const Positioned(
                left: 92,
                top: 14,
                child: Text(
                  'Explore Malaysia\nwith Smart Travel!',
                  style: TextStyle(
                    color: TransportHomeColors.primaryBlue,
                    fontSize: 13.5,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Positioned(
                left: 92,
                top: 57,
                child: Text(
                  'Discover amazing places\nand travel like a local.',
                  style: TextStyle(
                    color: Color(0xFF263653),
                    fontSize: 9,
                    height: 1.3,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Positioned(
                right: 10,
                bottom: 10,
                child: SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    onPressed: onTap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF176BE8),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(19),
                      ),
                    ),
                    child: const Text(
                      'Explore Now',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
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