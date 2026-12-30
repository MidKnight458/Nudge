import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nudge/core/theme/app_theme.dart';
import 'package:nudge/core/theme/expressive_widgets.dart';
import 'package:nudge/core/theme/pixel_shapes.dart';

void main() {
  group('ExpressiveGlassSurface', () {
    testWidgets(
      'renders BackdropFilter across light, dark, and AMOLED themes and all presets',
      (WidgetTester tester) async {
        final themes = <ThemeData>[
          AppTheme.buildTheme(brightness: Brightness.light),
          AppTheme.buildTheme(brightness: Brightness.dark),
          AppTheme.buildTheme(brightness: Brightness.dark, amoledBlack: true),
        ];

        for (final theme in themes) {
          final expectAmoled =
              theme.brightness == Brightness.dark &&
              theme.colorScheme.surface.toARGB32() == 0xFF000000;
          expect(
            ExpressiveGlassSurface.isAmoledScheme(theme.colorScheme),
            expectAmoled,
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Scaffold(
                body: Stack(
                  children: [
                    const Center(child: Text('Underlying content')),
                    Column(
                      children: [
                        for (final preset in ExpressiveGlassPreset.values)
                          ExpressiveGlassSurface(
                            preset: preset,
                            borderRadius: PixelShapes.cardBorderRadius,
                            padding: const EdgeInsets.all(12),
                            child: Text(preset.name),
                          ),
                        const ExpressiveGlassSurface(
                          preset: ExpressiveGlassPreset.badge,
                          shape: BoxShape.circle,
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(BackdropFilter), findsNWidgets(5));
        }
      },
    );

    testWidgets(
      'falls back to solid surface without BackdropFilter under high contrast',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.dark),
            home: const MediaQuery(
              data: MediaQueryData(highContrast: true),
              child: Scaffold(
                body: Center(
                  child: ExpressiveGlassSurface(
                    preset: ExpressiveGlassPreset.overlay,
                    borderRadius: PixelShapes.dialogBorderRadius,
                    child: Text('High contrast safe'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.text('High contrast safe'), findsOneWidget);
      },
    );

    testWidgets(
      'showExpressiveGlassBottomSheet supports standard and DraggableScrollableSheet modes',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(brightness: Brightness.light),
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return Column(
                    children: [
                      TextButton(
                        onPressed: () => showExpressiveGlassBottomSheet<void>(
                          context: context,
                          builder: (_) => const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('Standard frosted sheet'),
                          ),
                        ),
                        child: const Text('Open standard'),
                      ),
                      TextButton(
                        onPressed: () => showExpressiveGlassBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          wrapInContainer: false,
                          builder: (_) => DraggableScrollableSheet(
                            expand: false,
                            initialChildSize: 0.6,
                            builder: (_, __) =>
                                const ExpressiveGlassSheetContainer(
                                  expand: true,
                                  child: Center(
                                    child: Text('Draggable frosted sheet'),
                                  ),
                                ),
                          ),
                        ),
                        child: const Text('Open draggable'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open standard'));
        await tester.pumpAndSettle();
        expect(find.text('Standard frosted sheet'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);

        Navigator.of(tester.element(find.text('Standard frosted sheet'))).pop();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open draggable'));
        await tester.pumpAndSettle();
        expect(find.text('Draggable frosted sheet'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'showExpressiveGlassDialog renders frosted dialog frame cleanly',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.buildTheme(
              brightness: Brightness.dark,
              amoledBlack: true,
            ),
            home: Scaffold(
              body: Builder(
                builder: (BuildContext context) {
                  return TextButton(
                    onPressed: () => showExpressiveGlassDialog<void>(
                      context: context,
                      builder: (BuildContext dialogContext) => Center(
                        child: ExpressiveGlassDialogFrame(
                          child: AlertDialog(
                            insetPadding: EdgeInsets.zero,
                            backgroundColor: Colors.transparent,
                            surfaceTintColor: Colors.transparent,
                            elevation: 0,
                            title: const Text('Glass dialog'),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(dialogContext).pop(),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Open dialog'),
                  );
                },
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open dialog'));
        await tester.pumpAndSettle();
        expect(find.text('Glass dialog'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsOneWidget);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(find.text('Glass dialog'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
