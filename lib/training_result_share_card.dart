import 'package:flutter/material.dart';

class TrainingResultShareCard extends StatelessWidget {
  const TrainingResultShareCard({
    required this.jumps,
    required this.isCountBased,
    required this.showDurationWithJumps,
    required this.trainingTypeLabel,
    required this.durationLabel,
    super.key,
  });

  final int jumps;
  final bool isCountBased;
  final bool showDurationWithJumps;
  final String trainingTypeLabel;
  final String durationLabel;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.673,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xffff7908), Color(0xffffa64d), Color(0xfffff2e4)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, 0.48, 1],
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 2, 4, 14),
              child: Text(
                '运动成绩',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: const Color(0xfffff7ef),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isCountBased ? durationLabel : _formatJumps(jumps),
                        maxLines: 1,
                        style: const TextStyle(
                          color: Color(0xff252326),
                          fontSize: 112,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        isCountBased
                            ? '用时'
                            : showDurationWithJumps
                            ? '次 · $durationLabel'
                            : '次',
                        style: const TextStyle(
                          color: Color(0xff4f4540),
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '「$trainingTypeLabel」成绩',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xff292424),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 78,
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(11),
                    child: Image.asset(
                      'assets/logo/logo.png',
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      '跳跳跳绳APP',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xff342b27),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/records/download_qr.png',
                        width: 62,
                        height: 62,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.none,
                      ),
                      const Text(
                        '扫码下载',
                        style: TextStyle(
                          color: Color(0xff594941),
                          fontSize: 9,
                          height: 1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatJumps(int value) {
    final digits = value.toString();
    final result = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) result.write(',');
      result.write(digits[index]);
    }
    return result.toString();
  }
}
