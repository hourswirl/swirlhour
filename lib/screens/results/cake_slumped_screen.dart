import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/pantry_catalog.dart';
import '../../data/store_scope.dart';
import '../../engine/model.dart';
import '../../routes.dart';
import '../../theme/palette.dart';
import '../../theme/type.dart';
import '../../widgets/buttons.dart';
import '../../widgets/frosting_painter.dart';
import '../../widgets/swirls.dart';
import '../flow/flow_util.dart';
import 'result_parts.dart';

/// The hint line for a lost cake (GDD §6.8), from the main cause of the
/// slips. A cause counts as "main" when it makes up more than half of all
/// slips (blobs + smudges); the most specific cause wins a tie
/// (bell, then dots, then smudges).
String slumpHint(RunResult r) {
  final slips = r.blobs + r.smudges;
  if (slips > 0) {
    bool main(int n) => n * 2 > slips;
    if (main(r.bellSlips)) return 'Watch the bell: the bags swap sides';
    if (main(r.dotBlobs)) return 'Dots are quick taps';
    if (main(r.smudges)) return 'Lift your thumb in the gaps';
  }
  return 'Follow the dotted marks from edge to edge';
}

/// Cake Slumped / Order Refused (GDD §6.8). No tips.
class CakeSlumpedScreen extends StatelessWidget {
  const CakeSlumpedScreen({super.key, required this.args});
  final SlumpedArgs args;

  void _tryAgain(BuildContext context) {
    final pipe = args.mode == PlayMode.special
        ? PipeArgs.special(dateOnly(DateTime.now()))
        : PipeArgs.order(args.order!);
    Navigator.of(context).pushReplacementNamed(Routes.pipe, arguments: pipe);
  }

  void _orderCard(BuildContext context) => popToOrPush(
    context,
    Routes.orderCard,
    arguments: args.mode == PlayMode.special ? const OrderCardArgs.special() : OrderCardArgs.order(args.order!),
  );

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final r = args.result;
    final title = args.slumped ? 'Cake Slumped' : 'Order Refused';
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _orderCard(context);
      },
      child: Scaffold(
        backgroundColor: Palette.paper,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, k) {
                    final cakeH = math.min(220.0, k.maxHeight * 0.42);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: k.maxHeight - 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                title,
                                textAlign: TextAlign.center,
                                style: TypeScale.display.copyWith(fontSize: 40),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              args.title,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TypeScale.heading.copyWith(color: Palette.inkSoft),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: cakeH,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  PipedCake(
                                    runs: r.piped,
                                    endTime: r.endTime,
                                    tip: store.equipped(PantryCategory.tips),
                                    stand: store.equipped(PantryCategory.stands),
                                    height: cakeH,
                                    slumped: args.slumped,
                                  ),
                                  Positioned(
                                    right: k.maxWidth / 2 - cakeH * 0.5,
                                    top: 0,
                                    child: Image.asset(
                                      'assets/art/slump_flag.png',
                                      height: math.max(32, cakeH * 0.3),
                                      excludeFromSemantics: true,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Center(child: SwirlRow(stars: r.stars, size: 32, spacing: 10)),
                            const SizedBox(height: 20),
                            // The hint: caramel is allowed as text on paper only.
                            Text(
                              slumpHint(r),
                              textAlign: TextAlign.center,
                              maxLines: 3,
                              style: TypeScale.heading.copyWith(color: Palette.caramel),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Accuracy ${(r.accuracy * 100).round()}%',
                              textAlign: TextAlign.center,
                              style: TypeScale.hud.copyWith(color: Palette.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              ResultButtons(
                primary: CherryButton(label: 'Try Again', expand: true, onPressed: () => _tryAgain(context)),
                secondary: [
                  InkButton(label: 'Order Card', expand: true, onPressed: () => _orderCard(context)),
                  InkButton(label: 'Shop Front', expand: true, onPressed: () => goShop(context)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
