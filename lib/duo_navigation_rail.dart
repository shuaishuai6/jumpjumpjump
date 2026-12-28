import 'package:flutter/material.dart';

// Keep the Duo rail compact while leaving room for the page beside it.
const duoNavigationRailWidth = 72.0;

double duoNavigationTrailingMargin(BuildContext context) {
  final trailingSafeArea = MediaQuery.viewPaddingOf(context).right;
  return ((trailingSafeArea - duoNavigationRailWidth) / 2)
      .clamp(0.0, double.infinity)
      .toDouble();
}

class DuoVerticalNavigationRail extends StatelessWidget {
  const DuoVerticalNavigationRail({
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  static const _items = <(IconData, String, String)>[
    (Icons.home_outlined, '首页', '首頁'),
    (Icons.bar_chart_rounded, '统计', '統計'),
    (Icons.fitness_center_rounded, '训练', '訓練'),
    (Icons.person_outline_rounded, '我的', '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    final isTraditionalChinese =
        Localizations.localeOf(context).countryCode == 'TW';

    return Container(
      width: duoNavigationRailWidth,
      decoration: const BoxDecoration(
        color: Color(0xfff7f9fb),
        border: Border(left: BorderSide(color: Color(0xffe0e3e5))),
        boxShadow: [
          BoxShadow(
            color: Color(0x0d000000),
            blurRadius: 8,
            offset: Offset(-1, 0),
          ),
        ],
      ),
      child: SafeArea(
        top: true,
        bottom: true,
        left: false,
        right: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final topClearance = (constraints.maxHeight * 0.2)
                .clamp(96.0, 148.0)
                .toDouble();
            final itemHeight =
                ((constraints.maxHeight - topClearance) / _items.length)
                    .clamp(44.0, 76.0)
                    .toDouble();

            return Column(
              children: [
                SizedBox(height: topClearance),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (var index = 0; index < _items.length; index++)
                        Material(
                          color: index == currentIndex
                              ? const Color(0x1aff6b00)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => onSelected(index),
                            child: SizedBox(
                              width: 64,
                              height: itemHeight,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _items[index].$1,
                                    size: 24,
                                    color: index == currentIndex
                                        ? const Color(0xffff6b00)
                                        : const Color(0xff5a4136),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    isTraditionalChinese
                                        ? _items[index].$3
                                        : _items[index].$2,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.1,
                                      color: index == currentIndex
                                          ? const Color(0xffff6b00)
                                          : const Color(0xff5a4136),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
