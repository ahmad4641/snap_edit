import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SnapEditApp());
}

const _ink = Color(0xFF101011);
const _panel = Color(0xFF1C1B1F);
const _panelSoft = Color(0xFF26242A);
const _stroke = Color(0xFF38343D);
const _lavender = Color(0xFFA176FF);
const _lavenderSoft = Color(0xFFD4BFFF);
const _sky = Color(0xFF84CCFF);
const _mint = Color(0xFF67E0A4);
const _sun = Color(0xFFFFB86B);

class SnapEditApp extends StatelessWidget {
  const SnapEditApp({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: _lavender,
      surface: _ink,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SnapEdit',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: colorScheme,
        scaffoldBackgroundColor: _ink,
        fontFamily: 'Roboto',
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _lavender,
            foregroundColor: const Color(0xFF211235),
            minimumSize: const Size(64, 54),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
            shape: const StadiumBorder(),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(foregroundColor: _lavenderSoft),
        ),
        sliderTheme: const SliderThemeData(
          activeTrackColor: _lavender,
          inactiveTrackColor: Color(0xFF3A3740),
          thumbColor: _lavenderSoft,
          overlayColor: Color(0x33A176FF),
          trackHeight: 5,
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: _panelSoft,
          contentTextStyle: const TextStyle(
            color: Color(0xFFF7F1FF),
            fontWeight: FontWeight.w700,
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      home: const _SplashGate(),
    );
  }
}

class _SplashGate extends StatefulWidget {
  const _SplashGate();

  @override
  State<_SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<_SplashGate> {
  var _ready = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() => _ready = true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      child: _ready ? const _SnapEditShell() : const _SplashScreen(),
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF111112), Color(0xFF242329), Color(0xFF0F0F10)],
          ),
        ),
        child: Center(
          child: TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 1400),
            tween: Tween(begin: 0, end: 0.74),
            curve: Curves.easeOutCubic,
            builder: (context, progress, child) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AppLogo(size: 142),
                  const SizedBox(height: 54),
                  _ProgressRail(value: progress),
                  const SizedBox(height: 28),
                  Text(
                    'INITIALIZING WORKSPACE',
                    style: TextStyle(
                      color: _lavenderSoft.withValues(alpha: 0.62),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'SnapEdit',
                    style: TextStyle(
                      color: _lavenderSoft,
                      fontSize: 50,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                  const Text(
                    'CREATIVE STUDIO',
                    style: TextStyle(
                      color: Color(0xFFE8DEF8),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SnapEditShell extends StatefulWidget {
  const _SnapEditShell();

  @override
  State<_SnapEditShell> createState() => _SnapEditShellState();
}

class _SnapEditShellState extends State<_SnapEditShell> {
  final _gallery = const _GalleryBridge();
  final _aiEditor = const _OpenAiImageEditor();

  int _index = 0;
  var _busy = false;
  SnapImageProject? _project;
  ImageAdjustments _adjustments = ImageAdjustments.neutral;

  Future<void> _pickImage() async {
    if (_busy) {
      return;
    }

    setState(() => _busy = true);
    try {
      final picked = await _gallery.pickImage();
      if (picked == null) {
        return;
      }

      final size = await _decodeImageSize(picked.bytes);
      setState(() {
        _project = SnapImageProject(
          bytes: picked.bytes,
          name: picked.name,
          width: size.width,
          height: size.height,
          sizeBytes: picked.sizeBytes,
          openedAt: DateTime.now(),
        );
        _adjustments = ImageAdjustments.neutral;
        _index = 1;
      });
      _showMessage('Image loaded from gallery in full quality.');
    } on GalleryException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Image open nahi ho saki. Please doosri photo try karein.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _runPreset(ImageAdjustments preset, String label) async {
    if (_project == null) {
      await _pickImage();
      if (_project == null) {
        return;
      }
    }

    setState(() {
      _adjustments = preset;
      _index = 1;
    });
    _showMessage('$label applied.');
  }

  Future<void> _runAiTool(AiEditAction action) async {
    if (_busy) {
      return;
    }

    if (_project == null) {
      await _pickImage();
      if (_project == null) {
        return;
      }
    }

    final project = _project!;
    if (!_aiEditor.isConfigured) {
      setState(() {
        _adjustments = action.fallback;
        _index = 1;
      });
      _showMessage(
        '${action.label} offline preset applied. Add OPENAI_API_KEY for real AI.',
      );
      return;
    }

    setState(() => _busy = true);
    _showMessage('${action.label} is processing with AI...');

    try {
      final edited = await _aiEditor.editImage(
        project: project,
        action: action,
      );
      final size = await _decodeImageSize(edited.bytes);
      setState(() {
        _project = SnapImageProject(
          bytes: edited.bytes,
          name: '${action.filePrefix}_${project.cleanName}.${edited.extension}',
          width: size.width,
          height: size.height,
          sizeBytes: edited.bytes.length,
          openedAt: DateTime.now(),
        );
        _adjustments = ImageAdjustments.neutral;
        _index = 1;
      });
      _showMessage(
        '${action.label} ready. Save screen se gallery mein export karein.',
      );
    } on AiEditException catch (error) {
      setState(() {
        _adjustments = action.fallback;
        _index = 1;
      });
      _showMessage('${error.message} Offline preset applied.');
    } catch (_) {
      setState(() {
        _adjustments = action.fallback;
        _index = 1;
      });
      _showMessage('AI edit complete nahi ho saki. Offline preset applied.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openExportSheet() async {
    if (_project == null) {
      await _pickImage();
      if (_project == null) {
        return;
      }
    }

    if (!mounted || _project == null) {
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _ExportSheet(
          project: _project!,
          adjustments: _adjustments,
          onSave: _saveImage,
        );
      },
    );
  }

  Future<bool> _saveImage(ExportFormat format, int quality) async {
    final project = _project;
    if (project == null || _busy) {
      return false;
    }

    setState(() => _busy = true);
    try {
      final saved = await _gallery.saveEditedImage(
        bytes: project.bytes,
        adjustments: _adjustments,
        format: format,
        quality: quality,
      );

      setState(() {
        _project = project.copyWith(lastSavedPath: saved.path);
      });
      _showMessage('Saved HD image to ${saved.path}.');
      return true;
    } on GalleryException catch (error) {
      _showMessage(error.message);
      return false;
    } catch (_) {
      _showMessage('Save complete nahi ho saka. Please dobara try karein.');
      return false;
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomePage(
        project: _project,
        adjustments: _adjustments,
        busy: _busy,
        onPick: _pickImage,
        onEdit: () => setState(() => _index = 1),
        onExport: _openExportSheet,
        onSmartEnhance: () => _runPreset(
          const ImageAdjustments(
            exposure: 14,
            contrast: 18,
            saturation: 12,
            warmth: 4,
            highlights: 8,
          ),
          'Smart Enhance',
        ),
      ),
      _EditorPage(
        project: _project,
        adjustments: _adjustments,
        busy: _busy,
        onPick: _pickImage,
        onExport: _openExportSheet,
        onChanged: (value) => setState(() => _adjustments = value),
        onAutoEnhance: () => setState(() {
          _adjustments = const ImageAdjustments(
            exposure: 14,
            contrast: 18,
            saturation: 12,
            warmth: 4,
            highlights: 8,
          );
        }),
        onReset: () => setState(() => _adjustments = ImageAdjustments.neutral),
      ),
      _AiToolsPage(
        project: _project,
        onPick: _pickImage,
        onAiTool: _runAiTool,
        onExport: _openExportSheet,
      ),
      _LibraryPage(
        project: _project,
        adjustments: _adjustments,
        onPick: _pickImage,
        onEdit: () => setState(() => _index = 1),
        onExport: _openExportSheet,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      floatingActionButton: FloatingActionButton(
        heroTag: 'pick-image',
        onPressed: _busy ? null : _pickImage,
        backgroundColor: _lavender,
        foregroundColor: const Color(0xFF211235),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: _busy
            ? const SizedBox(
                height: 24,
                width: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              )
            : const Icon(Icons.add, size: 34),
      ),
      bottomNavigationBar: _SnapNavigationBar(
        index: _index,
        onChanged: (value) => setState(() => _index = value),
      ),
    );
  }
}

class _HomePage extends StatelessWidget {
  const _HomePage({
    required this.project,
    required this.adjustments,
    required this.busy,
    required this.onPick,
    required this.onEdit,
    required this.onExport,
    required this.onSmartEnhance,
  });

  final SnapImageProject? project;
  final ImageAdjustments adjustments;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onEdit;
  final VoidCallback onExport;
  final VoidCallback onSmartEnhance;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 118),
        children: [
          _TopBrandBar(onPick: onPick),
          const SizedBox(height: 28),
          _HeroPanel(onPick: onPick, busy: busy),
          const SizedBox(height: 28),
          _SectionHeader(title: 'Recent Projects', action: 'View all'),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = constraints.maxWidth >= 680 ? 3 : 2;
              return GridView.count(
                crossAxisCount: count,
                childAspectRatio: 0.76,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _ProjectCard(
                    title: project == null
                        ? 'Fresh Canvas'
                        : project!.cleanName,
                    subtitle: project == null
                        ? 'Choose from gallery'
                        : 'Ready to edit',
                    accent: _lavender,
                    project: project,
                    adjustments: adjustments,
                    artwork: const _ProjectArtwork(kind: _ArtworkKind.portrait),
                    onTap: project == null ? onPick : onEdit,
                  ),
                  _ProjectCard(
                    title: 'Night Peaks',
                    subtitle: 'AI color grade',
                    accent: _sky,
                    artwork: const _ProjectArtwork(kind: _ArtworkKind.mountain),
                    onTap: onPick,
                  ),
                  _ProjectCard(
                    title: 'Urban Sunset',
                    subtitle: 'Warm shadows',
                    accent: _sun,
                    artwork: const _ProjectArtwork(kind: _ArtworkKind.city),
                    onTap: onPick,
                  ),
                  _ProjectCard(
                    title: 'Macro Coffee',
                    subtitle: 'Sharp detail',
                    accent: _mint,
                    artwork: const _ProjectArtwork(kind: _ArtworkKind.macro),
                    onTap: onPick,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 30),
          const Text(
            'AI Quick Actions',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  title: 'Smart\nEnhance',
                  caption: 'Auto-fix lighting',
                  icon: Icons.auto_fix_high,
                  color: _lavender,
                  onTap: onSmartEnhance,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _QuickActionCard(
                  title: 'Export\nHD',
                  caption: 'Gallery ready',
                  icon: Icons.cloud_upload_outlined,
                  color: _sky,
                  onTap: onExport,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditorPage extends StatelessWidget {
  const _EditorPage({
    required this.project,
    required this.adjustments,
    required this.busy,
    required this.onPick,
    required this.onExport,
    required this.onChanged,
    required this.onAutoEnhance,
    required this.onReset,
  });

  final SnapImageProject? project;
  final ImageAdjustments adjustments;
  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onExport;
  final ValueChanged<ImageAdjustments> onChanged;
  final VoidCallback onAutoEnhance;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 118),
        children: [
          _EditorTopBar(
            busy: busy,
            onPick: onPick,
            onExport: onExport,
            onReset: onReset,
          ),
          const SizedBox(height: 22),
          if (project == null)
            _EmptyEditor(onPick: onPick, busy: busy)
          else ...[
            _EditablePreview(project: project!, adjustments: adjustments),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _ToolButton(
                    icon: Icons.auto_fix_high,
                    label: 'AI Enhance',
                    color: _sky,
                    onTap: onAutoEnhance,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ToolButton(
                    icon: Icons.restart_alt,
                    label: 'Reset',
                    color: _lavender,
                    onTap: onReset,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _AdjustmentSlider(
              icon: Icons.wb_sunny_outlined,
              title: 'Exposure',
              value: adjustments.exposure,
              min: -50,
              max: 50,
              color: _lavender,
              onChanged: (value) =>
                  onChanged(adjustments.copyWith(exposure: value)),
            ),
            _AdjustmentSlider(
              icon: Icons.contrast,
              title: 'Contrast',
              value: adjustments.contrast,
              min: -50,
              max: 50,
              color: _sky,
              onChanged: (value) =>
                  onChanged(adjustments.copyWith(contrast: value)),
            ),
            _AdjustmentSlider(
              icon: Icons.color_lens_outlined,
              title: 'Saturation',
              value: adjustments.saturation,
              min: -60,
              max: 70,
              color: _mint,
              onChanged: (value) =>
                  onChanged(adjustments.copyWith(saturation: value)),
            ),
            _AdjustmentSlider(
              icon: Icons.thermostat,
              title: 'Warmth',
              value: adjustments.warmth,
              min: -45,
              max: 45,
              color: _sun,
              onChanged: (value) =>
                  onChanged(adjustments.copyWith(warmth: value)),
            ),
            _AdjustmentSlider(
              icon: Icons.filter_hdr_outlined,
              title: 'Highlights',
              value: adjustments.highlights,
              min: -40,
              max: 40,
              color: _lavenderSoft,
              onChanged: (value) =>
                  onChanged(adjustments.copyWith(highlights: value)),
            ),
          ],
        ],
      ),
    );
  }
}

class _AiToolsPage extends StatelessWidget {
  const _AiToolsPage({
    required this.project,
    required this.onPick,
    required this.onAiTool,
    required this.onExport,
  });

  final SnapImageProject? project;
  final VoidCallback onPick;
  final Future<void> Function(AiEditAction action) onAiTool;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 118),
        children: [
          _TopBrandBar(onPick: onPick),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(22),
            decoration: _panelDecoration(),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Intelligence at your fingertips',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                ),
                SizedBox(height: 8),
                Text(
                  'High-performance looks for portraits, products, and social-ready exports.',
                  style: TextStyle(
                    color: Color(0xFFE5DFF0),
                    fontSize: 16,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (project != null) ...[
            _InfoStrip(
              icon: Icons.check_circle_outline,
              text:
                  '${project!.cleanName} is ready for AI tools and HD export.',
            ),
            const SizedBox(height: 16),
          ],
          _AiToolCard(
            icon: Icons.layers_clear_outlined,
            title: 'AI Background Lift',
            description:
                'Brightens the subject and softens busy background tones.',
            color: _lavender,
            preview: const _ProjectArtwork(kind: _ArtworkKind.portrait),
            buttonLabel: 'Lift Subject',
            onTap: () => onAiTool(AiEditAction.backgroundLift),
          ),
          const SizedBox(height: 16),
          _AiToolCard(
            icon: Icons.auto_fix_high,
            title: 'AI Enhance',
            description:
                'Correct light, contrast, and color balance in one tap.',
            color: _sky,
            preview: const _ProjectArtwork(kind: _ArtworkKind.mountain),
            buttonLabel: 'Auto Enhance',
            onTap: () => onAiTool(AiEditAction.enhance),
          ),
          const SizedBox(height: 16),
          _AiToolCard(
            icon: Icons.cleaning_services_outlined,
            title: 'Object Cleaner',
            description:
                'Adds cleaner contrast and reduces muddy midtones for a tidier look.',
            color: _mint,
            preview: const _ProjectArtwork(kind: _ArtworkKind.macro),
            buttonLabel: 'Clean Image',
            onTap: () => onAiTool(AiEditAction.objectCleaner),
          ),
          const SizedBox(height: 16),
          _AiToolCard(
            icon: Icons.tonality,
            title: 'Cinematic Detail',
            description: 'Deepens shadows and gives stronger editorial color.',
            color: _sun,
            preview: const _ProjectArtwork(kind: _ArtworkKind.city),
            buttonLabel: 'Apply Look',
            onTap: () => onAiTool(AiEditAction.cinematic),
          ),
          const SizedBox(height: 16),
          _AiToolCard(
            icon: Icons.face_retouching_natural,
            title: 'Portrait Polish',
            description:
                'Adds soft warmth and balanced skin-friendly contrast.',
            color: _lavenderSoft,
            preview: const _ProjectArtwork(kind: _ArtworkKind.portrait),
            buttonLabel: 'Polish Portrait',
            onTap: () => onAiTool(AiEditAction.portraitPolish),
          ),
          if (project != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onExport,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Save Current Edit'),
            ),
          ],
          if (project == null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onPick,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose Image'),
            ),
          ],
        ],
      ),
    );
  }
}

class _LibraryPage extends StatelessWidget {
  const _LibraryPage({
    required this.project,
    required this.adjustments,
    required this.onPick,
    required this.onEdit,
    required this.onExport,
  });

  final SnapImageProject? project;
  final ImageAdjustments adjustments;
  final VoidCallback onPick;
  final VoidCallback onEdit;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 118),
        children: [
          _TopBrandBar(onPick: onPick),
          const SizedBox(height: 28),
          const Text(
            'Library',
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 16),
          if (project == null)
            _EmptyEditor(onPick: onPick, busy: false)
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _panelDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: project!.previewAspectRatio,
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix(
                          adjustments.colorMatrix,
                        ),
                        child: Image.memory(project!.bytes, fit: BoxFit.cover),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    project!.cleanName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${project!.width} x ${project!.height} - ${project!.sizeLabel}',
                    style: const TextStyle(
                      color: Color(0xFFD9D1E4),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _InfoStrip(
                    icon: Icons.tune,
                    text: adjustments.isNeutral
                        ? 'Original image is ready.'
                        : 'Current edit: ${adjustments.summary}',
                  ),
                  if (project!.lastSavedPath != null) ...[
                    const SizedBox(height: 10),
                    _InfoStrip(
                      icon: Icons.check_circle_outline,
                      text: 'Saved: ${project!.lastSavedPath}',
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.edit,
                          label: 'Edit',
                          color: _lavender,
                          onTap: onEdit,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _ToolButton(
                          icon: Icons.cloud_upload_outlined,
                          label: 'Export',
                          color: _sky,
                          onTap: onExport,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({
    required this.project,
    required this.adjustments,
    required this.onSave,
  });

  final SnapImageProject project;
  final ImageAdjustments adjustments;
  final Future<bool> Function(ExportFormat format, int quality) onSave;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  var _format = ExportFormat.jpeg;
  var _quality = 95;
  var _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final saved = await widget.onSave(_format, _quality);
    if (!mounted) {
      return;
    }
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        decoration: const BoxDecoration(
          color: _ink,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: ListView(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Save Image',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : const Text('Save'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: _panelDecoration(),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: AspectRatio(
                      aspectRatio: widget.project.previewAspectRatio,
                      child: ColorFiltered(
                        colorFilter: ColorFilter.matrix(
                          widget.adjustments.colorMatrix,
                        ),
                        child: Image.memory(
                          widget.project.bytes,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: _MetaPill(
                      text:
                          '${widget.project.width} x ${widget.project.height} - ${widget.project.sizeLabel}',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'File Format',
              style: TextStyle(
                color: Color(0xFFE8DEF8),
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            _FormatSelector(
              value: _format,
              onChanged: (value) => setState(() => _format = value),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Quality',
                    style: TextStyle(
                      color: Color(0xFFE8DEF8),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  _format == ExportFormat.png ? 'Lossless' : '$_quality%',
                  style: const TextStyle(
                    color: _lavenderSoft,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            Slider(
              value: _quality.toDouble(),
              min: 70,
              max: 100,
              divisions: 30,
              onChanged: _format == ExportFormat.png
                  ? null
                  : (value) => setState(() => _quality = value.round()),
            ),
            const Row(
              children: [
                Text(
                  'LOW',
                  style: TextStyle(
                    color: Color(0xFFAAA1B6),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Spacer(),
                Text(
                  'HIGH',
                  style: TextStyle(
                    color: Color(0xFFAAA1B6),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _InfoStrip(
              icon: Icons.photo_library_outlined,
              text: 'Image will be saved in gallery under Pictures/SnapEdit.',
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBrandBar extends StatelessWidget {
  const _TopBrandBar({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.filledTonal(
          onPressed: () {},
          icon: const Icon(Icons.menu),
          style: IconButton.styleFrom(
            backgroundColor: Colors.transparent,
            foregroundColor: _lavenderSoft,
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'SnapEdit',
          style: TextStyle(
            color: _lavenderSoft,
            fontSize: 36,
            fontWeight: FontWeight.w900,
            letterSpacing: 0,
          ),
        ),
        const Spacer(),
        InkWell(
          onTap: onPick,
          borderRadius: BorderRadius.circular(28),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _panelSoft,
              border: Border.fromBorderSide(BorderSide(color: _stroke)),
            ),
            child: Padding(
              padding: EdgeInsets.all(7),
              child: _AppLogo(size: 34),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorTopBar extends StatelessWidget {
  const _EditorTopBar({
    required this.busy,
    required this.onPick,
    required this.onExport,
    required this.onReset,
  });

  final bool busy;
  final VoidCallback onPick;
  final VoidCallback onExport;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPick,
          icon: const Icon(Icons.photo_library_outlined),
          tooltip: 'Library',
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'SnapEdit',
            style: TextStyle(
              color: _lavenderSoft,
              fontSize: 36,
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ),
        IconButton(
          onPressed: onReset,
          icon: const Icon(Icons.undo),
          tooltip: 'Reset',
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: busy ? null : onExport,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: const Text('Save'),
        ),
      ],
    );
  }
}

class _HeroPanel extends StatelessWidget {
  const _HeroPanel({required this.onPick, required this.busy});

  final VoidCallback onPick;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Welcome back, Creative!',
            style: TextStyle(fontSize: 29, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pick a photo from gallery, tune it in HD, and save it back without losing detail.',
            style: TextStyle(
              color: Color(0xFFE3DCEB),
              fontSize: 16,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : onPick,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(busy ? 'Opening Gallery...' : 'Choose Image'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyEditor extends StatelessWidget {
  const _EmptyEditor({required this.onPick, required this.busy});

  final VoidCallback onPick;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _panelDecoration(),
      child: Column(
        children: [
          const SizedBox(height: 18),
          const _AppLogo(size: 104),
          const SizedBox(height: 22),
          const Text(
            'Start with a gallery photo',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'SnapEdit keeps the source resolution and exports the edited image back to gallery.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFDCD3E8),
              fontSize: 16,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : onPick,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(busy ? 'Opening Gallery...' : 'Open Gallery'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditablePreview extends StatelessWidget {
  const _EditablePreview({required this.project, required this.adjustments});

  final SnapImageProject project;
  final ImageAdjustments adjustments;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final height = math.max(330.0, math.min(560.0, screenHeight * 0.48));

    return Container(
      height: height,
      padding: const EdgeInsets.all(8),
      decoration: _panelDecoration(shadow: true),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: Colors.black,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix(adjustments.colorMatrix),
                  child: Image.memory(project.bytes, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 14,
            child: _MetaPill(text: project.cleanName),
          ),
          Positioned(
            right: 14,
            bottom: 14,
            child: _MetaPill(
              text: adjustments.isNeutral ? 'Original' : adjustments.summary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustmentSlider extends StatelessWidget {
  const _AdjustmentSlider({
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final Color color;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFFE6DDEF),
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                value.round().toString(),
                style: const TextStyle(
                  color: _lavenderSoft,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(
              context,
            ).copyWith(activeTrackColor: color, thumbColor: color),
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: (max - min).round(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormatSelector extends StatelessWidget {
  const _FormatSelector({required this.value, required this.onChanged});

  final ExportFormat value;
  final ValueChanged<ExportFormat> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: _panelSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: ExportFormat.values.map((format) {
          final selected = value == format;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(format),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? _lavender : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  format.label,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF211235)
                        : const Color(0xFFE8DEF8),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _SnapNavigationBar extends StatelessWidget {
  const _SnapNavigationBar({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 92, 8),
          child: Row(
            children: [
              _NavItem(
                icon: Icons.home_outlined,
                activeIcon: Icons.home,
                label: 'Home',
                selected: index == 0,
                onTap: () => onChanged(0),
              ),
              _NavItem(
                icon: Icons.edit_outlined,
                activeIcon: Icons.edit,
                label: 'Edit',
                selected: index == 1,
                onTap: () => onChanged(1),
              ),
              _NavItem(
                icon: Icons.auto_fix_high_outlined,
                activeIcon: Icons.auto_fix_high,
                label: 'AI Tools',
                selected: index == 2,
                onTap: () => onChanged(2),
              ),
              _NavItem(
                icon: Icons.photo_library_outlined,
                activeIcon: Icons.photo_library,
                label: 'Library',
                selected: index == 3,
                onTap: () => onChanged(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? _lavender : Colors.transparent,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? activeIcon : icon,
                color: selected
                    ? const Color(0xFF211235)
                    : const Color(0xFFE9E0F2),
                size: 23,
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF211235)
                        : const Color(0xFFE9E0F2),
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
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

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.artwork,
    required this.onTap,
    this.project,
    this.adjustments = ImageAdjustments.neutral,
  });

  final String title;
  final String subtitle;
  final Color accent;
  final Widget artwork;
  final VoidCallback onTap;
  final SnapImageProject? project;
  final ImageAdjustments adjustments;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: _panelDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(15),
                ),
                child: SizedBox.expand(
                  child: project == null
                      ? artwork
                      : ColorFiltered(
                          colorFilter: ColorFilter.matrix(
                            adjustments.colorMatrix,
                          ),
                          child: Image.memory(
                            project!.bytes,
                            fit: BoxFit.cover,
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFD8D0E2),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.title,
    required this.caption,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String caption;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 118),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.65)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color == _lavender ? _lavenderSoft : color,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE4DBEC),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AiToolCard extends StatelessWidget {
  const _AiToolCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    required this.preview,
    required this.buttonLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
  final Widget preview;
  final String buttonLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _panelDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 30),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: const TextStyle(
              color: Color(0xFFE4DCEB),
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(aspectRatio: 1.9, child: preview),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onTap,
              icon: Icon(icon),
              label: Text(buttonLabel),
              style: FilledButton.styleFrom(backgroundColor: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: color),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFEDE6F6),
        side: BorderSide(color: color.withValues(alpha: 0.65)),
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

class _InfoStrip extends StatelessWidget {
  const _InfoStrip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF151419),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: [
          Icon(icon, color: _lavenderSoft, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFE8DEF8),
                fontSize: 13,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xDD26242A),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0x99D4BFFF)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFFF2EAFB),
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action});

  final String title;
  final String action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          ),
        ),
        Text(
          action,
          style: const TextStyle(
            color: _lavenderSoft,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}

class _ProgressRail extends StatelessWidget {
  const _ProgressRail({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      height: 7,
      decoration: BoxDecoration(
        color: const Color(0xFF242229),
        borderRadius: BorderRadius.circular(99),
      ),
      clipBehavior: Clip.antiAlias,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: value,
        child: const ColoredBox(color: _lavenderSoft),
      ),
    );
  }
}

class _AppLogo extends StatelessWidget {
  const _AppLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/logo.png',
      height: size,
      width: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
    );
  }
}

class _ProjectArtwork extends StatelessWidget {
  const _ProjectArtwork({required this.kind});

  final _ArtworkKind kind;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ProjectArtworkPainter(kind));
  }
}

class _ProjectArtworkPainter extends CustomPainter {
  const _ProjectArtworkPainter(this.kind);

  final _ArtworkKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: switch (kind) {
          _ArtworkKind.mountain => const [Color(0xFF052D3D), Color(0xFF101114)],
          _ArtworkKind.city => const [Color(0xFF171112), Color(0xFF2D241B)],
          _ArtworkKind.macro => const [Color(0xFF10241F), Color(0xFF161519)],
          _ArtworkKind.portrait => const [Color(0xFF231226), Color(0xFF0D1D24)],
        },
      ).createShader(rect);
    canvas.drawRect(rect, background);

    switch (kind) {
      case _ArtworkKind.mountain:
        _paintMountains(canvas, size, paint);
      case _ArtworkKind.city:
        _paintCity(canvas, size, paint);
      case _ArtworkKind.macro:
        _paintMacro(canvas, size, paint);
      case _ArtworkKind.portrait:
        _paintPortrait(canvas, size, paint);
    }
  }

  void _paintMountains(Canvas canvas, Size size, Paint paint) {
    final ridge = Path()
      ..moveTo(0, size.height * 0.72)
      ..lineTo(size.width * 0.28, size.height * 0.38)
      ..lineTo(size.width * 0.44, size.height * 0.57)
      ..lineTo(size.width * 0.66, size.height * 0.28)
      ..lineTo(size.width, size.height * 0.7)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    paint.color = const Color(0xFF79CFFF);
    canvas.drawPath(ridge, paint);

    final warm = Path()
      ..moveTo(size.width * 0.38, size.height)
      ..lineTo(size.width * 0.68, size.height * 0.3)
      ..lineTo(size.width, size.height * 0.72)
      ..lineTo(size.width, size.height)
      ..close();
    paint.color = _sun;
    canvas.drawPath(warm, paint);

    paint.color = const Color(0xBB101114);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.68, size.width, size.height * 0.32),
      paint,
    );
  }

  void _paintCity(Canvas canvas, Size size, Paint paint) {
    paint.color = const Color(0xFF0D0D10);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.68, size.width, size.height * 0.32),
      paint,
    );
    paint.color = const Color(0xFF5B3522);
    final building = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.32,
        size.height * 0.2,
        size.width * 0.32,
        size.height * 0.55,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(building, paint);
    paint.color = _sun;
    for (var row = 0; row < 4; row++) {
      canvas.drawRect(
        Rect.fromLTWH(
          size.width * 0.37,
          size.height * (0.26 + row * 0.11),
          size.width * 0.08,
          size.height * 0.05,
        ),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(
          size.width * 0.51,
          size.height * (0.26 + row * 0.11),
          size.width * 0.08,
          size.height * 0.05,
        ),
        paint,
      );
    }
  }

  void _paintMacro(Canvas canvas, Size size, Paint paint) {
    paint.color = const Color(0xFF0D1112);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width * 0.55, size.height * 0.58),
        width: size.width * 0.32,
        height: size.height * 0.46,
      ),
      paint,
    );
    paint.color = const Color(0xFFB87642);
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(size.width * 0.52, size.height * 0.48),
        width: size.width * 0.35,
        height: size.height * 0.44,
      ),
      -1.3,
      3.9,
      false,
      paint..strokeWidth = 12,
    );
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x99E9B77E);
    canvas.drawLine(
      Offset(size.width * 0.55, size.height * 0.32),
      Offset(size.width * 0.5, size.height * 0.66),
      paint,
    );
    paint.style = PaintingStyle.fill;
  }

  void _paintPortrait(Canvas canvas, Size size, Paint paint) {
    final center = Offset(size.width * 0.5, size.height * 0.48);
    paint.color = const Color(0xFF111215);
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.48,
        height: size.height * 0.62,
      ),
      paint,
    );
    paint.color = _lavender.withValues(alpha: 0.75);
    canvas.drawCircle(
      Offset(size.width * 0.38, size.height * 0.46),
      size.width * 0.08,
      paint,
    );
    paint.color = _sky.withValues(alpha: 0.75);
    canvas.drawCircle(
      Offset(size.width * 0.62, size.height * 0.46),
      size.width * 0.08,
      paint,
    );
    paint.color = _sun.withValues(alpha: 0.65);
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.34,
        size.height * 0.68,
        size.width * 0.32,
        size.height * 0.2,
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ProjectArtworkPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

enum _ArtworkKind { portrait, mountain, city, macro }

class SnapImageProject {
  const SnapImageProject({
    required this.bytes,
    required this.name,
    required this.width,
    required this.height,
    required this.sizeBytes,
    required this.openedAt,
    this.lastSavedPath,
  });

  final Uint8List bytes;
  final String name;
  final int width;
  final int height;
  final int sizeBytes;
  final DateTime openedAt;
  final String? lastSavedPath;

  SnapImageProject copyWith({String? lastSavedPath}) {
    return SnapImageProject(
      bytes: bytes,
      name: name,
      width: width,
      height: height,
      sizeBytes: sizeBytes,
      openedAt: openedAt,
      lastSavedPath: lastSavedPath ?? this.lastSavedPath,
    );
  }

  double get previewAspectRatio {
    if (height == 0) {
      return 1;
    }
    return (width / height).clamp(0.68, 1.85);
  }

  String get cleanName {
    final base = name.trim().isEmpty ? 'SnapEdit Image' : name.trim();
    final dot = base.lastIndexOf('.');
    return dot <= 0 ? base : base.substring(0, dot);
  }

  String get sizeLabel => _formatBytes(sizeBytes);
}

class ImageAdjustments {
  const ImageAdjustments({
    this.exposure = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.warmth = 0,
    this.highlights = 0,
  });

  static const neutral = ImageAdjustments();

  final double exposure;
  final double contrast;
  final double saturation;
  final double warmth;
  final double highlights;

  bool get isNeutral {
    return exposure == 0 &&
        contrast == 0 &&
        saturation == 0 &&
        warmth == 0 &&
        highlights == 0;
  }

  ImageAdjustments copyWith({
    double? exposure,
    double? contrast,
    double? saturation,
    double? warmth,
    double? highlights,
  }) {
    return ImageAdjustments(
      exposure: exposure ?? this.exposure,
      contrast: contrast ?? this.contrast,
      saturation: saturation ?? this.saturation,
      warmth: warmth ?? this.warmth,
      highlights: highlights ?? this.highlights,
    );
  }

  Map<String, double> toJson() {
    return {
      'exposure': exposure,
      'contrast': contrast,
      'saturation': saturation,
      'warmth': warmth,
      'highlights': highlights,
    };
  }

  List<double> get colorMatrix {
    final sat = (1 + saturation / 100).clamp(0.0, 2.2);
    final c = (1 + contrast / 100).clamp(0.25, 2.4);
    final brightness = exposure * 2.55 + highlights * 1.4;
    final translate = 128 * (1 - c) + brightness;
    final warmShift = warmth * 1.15;
    final invSat = 1 - sat;
    final r = 0.213 * invSat;
    final g = 0.715 * invSat;
    final b = 0.072 * invSat;

    return [
      (r + sat) * c,
      g * c,
      b * c,
      0,
      translate + warmShift,
      r * c,
      (g + sat) * c,
      b * c,
      0,
      translate,
      r * c,
      g * c,
      (b + sat) * c,
      0,
      translate - warmShift,
      0,
      0,
      0,
      1,
      0,
    ];
  }

  String get summary {
    final parts = <String>[];
    void add(String label, double value) {
      if (value.round() != 0) {
        parts.add('$label ${value > 0 ? '+' : ''}${value.round()}');
      }
    }

    add('Exposure', exposure);
    add('Contrast', contrast);
    add('Saturation', saturation);
    add('Warmth', warmth);
    add('Highlights', highlights);
    return parts.isEmpty ? 'Original' : parts.take(2).join(' - ');
  }
}

enum ExportFormat {
  jpeg('JPEG', 'jpeg'),
  png('PNG', 'png');

  const ExportFormat(this.label, this.methodValue);

  final String label;
  final String methodValue;
}

enum AiEditAction {
  backgroundLift(
    label: 'AI Background Lift',
    filePrefix: 'background_lift',
    outputFormat: 'png',
    transparentBackground: true,
    prompt:
        'Edit this photo by isolating the main subject with a clean transparent background. Preserve the subject identity, pose, edges, lighting direction, and realistic detail. Remove clutter and avoid changing the main subject.',
    fallback: ImageAdjustments(
      exposure: 10,
      contrast: 16,
      saturation: 4,
      warmth: 2,
      highlights: 12,
    ),
  ),
  enhance(
    label: 'AI Enhance',
    filePrefix: 'ai_enhance',
    outputFormat: 'png',
    prompt:
        'Enhance this photo naturally for a professional editor look. Improve exposure, contrast, color balance, clarity, and noise while preserving the original composition and all important details.',
    fallback: ImageAdjustments(
      exposure: 14,
      contrast: 18,
      saturation: 12,
      warmth: 4,
      highlights: 8,
    ),
  ),
  objectCleaner(
    label: 'Object Cleaner',
    filePrefix: 'object_cleaner',
    outputFormat: 'png',
    prompt:
        'Clean this image by removing small distracting clutter and visual noise. Preserve the main subject and scene structure, keep the result realistic, and do not add text or extra objects.',
    fallback: ImageAdjustments(
      exposure: 5,
      contrast: 22,
      saturation: -6,
      warmth: 0,
      highlights: 10,
    ),
  ),
  cinematic(
    label: 'Cinematic Detail',
    filePrefix: 'cinematic_detail',
    outputFormat: 'png',
    prompt:
        'Give this photo a refined cinematic grade with richer contrast, controlled highlights, detailed shadows, and tasteful warm/cool color separation. Preserve realism and identity.',
    fallback: ImageAdjustments(
      exposure: -4,
      contrast: 24,
      saturation: 16,
      warmth: 10,
      highlights: -6,
    ),
  ),
  portraitPolish(
    label: 'Portrait Polish',
    filePrefix: 'portrait_polish',
    outputFormat: 'png',
    prompt:
        'Polish this portrait with natural skin-friendly lighting, clean contrast, balanced color, and subtle detail enhancement. Preserve facial identity, texture, hair, and expression.',
    fallback: ImageAdjustments(
      exposure: 8,
      contrast: 10,
      saturation: 8,
      warmth: 12,
      highlights: 4,
    ),
  );

  const AiEditAction({
    required this.label,
    required this.filePrefix,
    required this.outputFormat,
    required this.prompt,
    required this.fallback,
    this.transparentBackground = false,
  });

  final String label;
  final String filePrefix;
  final String outputFormat;
  final String prompt;
  final ImageAdjustments fallback;
  final bool transparentBackground;
}

class _OpenAiImageEditor {
  const _OpenAiImageEditor();

  static const _apiKey = String.fromEnvironment('OPENAI_API_KEY');
  static const _model = String.fromEnvironment(
    'OPENAI_IMAGE_MODEL',
    defaultValue: 'gpt-image-1.5',
  );
  static const _endpoint = String.fromEnvironment(
    'OPENAI_IMAGE_EDIT_ENDPOINT',
    defaultValue: 'https://api.openai.com/v1/images/edits',
  );
  static const _organization = String.fromEnvironment('OPENAI_ORG_ID');
  static const _project = String.fromEnvironment('OPENAI_PROJECT_ID');
  static const _maxUploadBytes = 50 * 1024 * 1024;

  bool get isConfigured => _apiKey.trim().isNotEmpty;

  Future<AiEditedImage> editImage({
    required SnapImageProject project,
    required AiEditAction action,
  }) async {
    if (!isConfigured) {
      throw const AiEditException('OPENAI_API_KEY missing hai.');
    }

    final upload = await _AiUploadImage.fromBytes(project.bytes);
    if (upload.bytes.length > _maxUploadBytes) {
      throw const AiEditException(
        'Selected image API upload limit se bari hai.',
      );
    }

    final uri = Uri.parse(_endpoint);
    final boundary = 'snapedit_${DateTime.now().microsecondsSinceEpoch}';
    final body = _MultipartBody(boundary)
      ..field('model', _model)
      ..field('prompt', action.prompt)
      ..field('quality', 'high')
      ..field('size', _targetSize(project))
      ..field('output_format', action.outputFormat)
      ..field('input_fidelity', 'high');

    if (action.transparentBackground) {
      body.field('background', 'transparent');
    }

    body.file('image[]', upload.fileName, upload.mimeType, upload.bytes);

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final request = await client.postUrl(uri);
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_apiKey');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      if (_organization.isNotEmpty) {
        request.headers.set('OpenAI-Organization', _organization);
      }
      if (_project.isNotEmpty) {
        request.headers.set('OpenAI-Project', _project);
      }
      request.add(body.finish());

      final response = await request.close().timeout(
        const Duration(seconds: 180),
      );
      final responseBytes = await _readResponseBytes(response);
      final text = utf8.decode(responseBytes, allowMalformed: true);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiEditException(_apiErrorMessage(text, response.statusCode));
      }

      final decoded = jsonDecode(text) as Map<String, dynamic>;
      final data = decoded['data'];
      if (data is! List || data.isEmpty) {
        throw const AiEditException('AI API ne image return nahi ki.');
      }

      final first = Map<String, dynamic>.from(data.first as Map);
      final b64 = first['b64_json'];
      if (b64 is! String || b64.isEmpty) {
        throw const AiEditException(
          'AI API response mein image data missing hai.',
        );
      }

      final bytes = base64Decode(b64);
      final extension = _extensionForOutput(action.outputFormat, bytes);
      return AiEditedImage(bytes: bytes, extension: extension);
    } on SocketException {
      throw const AiEditException('Internet connection available nahi hai.');
    } on TimeoutException {
      throw const AiEditException('AI API timeout ho gayi.');
    } on FormatException {
      throw const AiEditException('AI API response read nahi ho saki.');
    } finally {
      client.close(force: true);
    }
  }

  static String _targetSize(SnapImageProject project) {
    final ratio = project.width / math.max(project.height, 1);
    if (ratio > 1.2) {
      return '1536x1024';
    }
    if (ratio < 0.8) {
      return '1024x1536';
    }
    return '1024x1024';
  }

  static String _apiErrorMessage(String body, int statusCode) {
    try {
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final error = decoded['error'];
      if (error is Map && error['message'] is String) {
        return 'AI API error: ${error['message']}';
      }
    } catch (_) {
      // Fall through to the compact status message.
    }
    return 'AI API error $statusCode.';
  }

  static String _extensionForOutput(String outputFormat, Uint8List bytes) {
    final sniffed = _AiUploadImage.sniffExtension(bytes);
    if (sniffed != null) {
      return sniffed;
    }
    return outputFormat == 'jpeg' ? 'jpg' : outputFormat;
  }
}

class _MultipartBody {
  _MultipartBody(this.boundary);

  final String boundary;
  final _builder = BytesBuilder(copy: false);

  void field(String name, String value) {
    _write('--$boundary\r\n');
    _write('Content-Disposition: form-data; name="$name"\r\n\r\n');
    _write('$value\r\n');
  }

  void file(String name, String fileName, String mimeType, Uint8List bytes) {
    _write('--$boundary\r\n');
    _write(
      'Content-Disposition: form-data; name="$name"; filename="$fileName"\r\n',
    );
    _write('Content-Type: $mimeType\r\n\r\n');
    _builder.add(bytes);
    _write('\r\n');
  }

  Uint8List finish() {
    _write('--$boundary--\r\n');
    return _builder.takeBytes();
  }

  void _write(String value) {
    _builder.add(utf8.encode(value));
  }
}

class _AiUploadImage {
  const _AiUploadImage({
    required this.bytes,
    required this.mimeType,
    required this.fileName,
  });

  final Uint8List bytes;
  final String mimeType;
  final String fileName;

  static Future<_AiUploadImage> fromBytes(Uint8List source) async {
    final type = _sniff(source);
    if (type != null) {
      return _AiUploadImage(
        bytes: source,
        mimeType: type.mimeType,
        fileName: 'snapedit_upload.${type.extension}',
      );
    }

    final png = await _convertToPng(source);
    return _AiUploadImage(
      bytes: png,
      mimeType: 'image/png',
      fileName: 'snapedit_upload.png',
    );
  }

  static String? sniffExtension(Uint8List bytes) => _sniff(bytes)?.extension;

  static _ImageType? _sniff(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return const _ImageType('image/jpeg', 'jpg');
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return const _ImageType('image/png', 'png');
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return const _ImageType('image/webp', 'webp');
    }
    return null;
  }

  static Future<Uint8List> _convertToPng(Uint8List source) async {
    final codec = await ui.instantiateImageCodec(source);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw const AiEditException(
        'Image API upload ke liye convert nahi ho saki.',
      );
    }
    return byteData.buffer.asUint8List();
  }
}

class _ImageType {
  const _ImageType(this.mimeType, this.extension);

  final String mimeType;
  final String extension;
}

class AiEditedImage {
  const AiEditedImage({required this.bytes, required this.extension});

  final Uint8List bytes;
  final String extension;
}

class AiEditException implements Exception {
  const AiEditException(this.message);

  final String message;

  @override
  String toString() => message;
}

Future<Uint8List> _readResponseBytes(HttpClientResponse response) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in response) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

class _GalleryBridge {
  const _GalleryBridge();

  static const _channel = MethodChannel('snapedit/gallery');

  Future<PickedGalleryImage?> pickImage() async {
    try {
      final result = await _channel.invokeMethod<Object?>('pickImage');
      if (result == null) {
        return null;
      }

      final map = Map<dynamic, dynamic>.from(result as Map<dynamic, dynamic>);
      final rawBytes = map['bytes'];
      final bytes = rawBytes is Uint8List
          ? rawBytes
          : Uint8List.fromList(List<int>.from(rawBytes as List<dynamic>));
      final name = (map['name'] as String?) ?? 'SnapEdit_Image';
      final size = map['size'] is int ? map['size'] as int : bytes.length;
      return PickedGalleryImage(bytes: bytes, name: name, sizeBytes: size);
    } on MissingPluginException {
      throw const GalleryException(
        'Gallery bridge Android device par available hoga.',
      );
    } on PlatformException catch (error) {
      throw GalleryException(
        error.message ?? 'Gallery image open nahi ho saki.',
      );
    }
  }

  Future<SavedGalleryImage> saveEditedImage({
    required Uint8List bytes,
    required ImageAdjustments adjustments,
    required ExportFormat format,
    required int quality,
  }) async {
    try {
      final result = await _channel.invokeMethod<Object?>('saveEditedImage', {
        'bytes': bytes,
        'adjustments': adjustments.toJson(),
        'format': format.methodValue,
        'quality': quality,
      });

      final map = Map<dynamic, dynamic>.from(result as Map<dynamic, dynamic>);
      return SavedGalleryImage(
        path: (map['path'] as String?) ?? 'Pictures/SnapEdit',
        uri: (map['uri'] as String?) ?? '',
        name: (map['name'] as String?) ?? 'SnapEdit image',
      );
    } on MissingPluginException {
      throw const GalleryException(
        'Save feature Android device par available hoga.',
      );
    } on PlatformException catch (error) {
      throw GalleryException(
        error.message ?? 'Image gallery mein save nahi ho saki.',
      );
    }
  }
}

class PickedGalleryImage {
  const PickedGalleryImage({
    required this.bytes,
    required this.name,
    required this.sizeBytes,
  });

  final Uint8List bytes;
  final String name;
  final int sizeBytes;
}

class SavedGalleryImage {
  const SavedGalleryImage({
    required this.path,
    required this.uri,
    required this.name,
  });

  final String path;
  final String uri;
  final String name;
}

class GalleryException implements Exception {
  const GalleryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _DecodedImageSize {
  const _DecodedImageSize(this.width, this.height);

  final int width;
  final int height;
}

Future<_DecodedImageSize> _decodeImageSize(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final size = _DecodedImageSize(image.width, image.height);
  image.dispose();
  return size;
}

String _formatBytes(int bytes) {
  if (bytes <= 0) {
    return '0 KB';
  }
  const units = ['B', 'KB', 'MB', 'GB'];
  var size = bytes.toDouble();
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit += 1;
  }
  return unit == 0
      ? '${size.round()} ${units[unit]}'
      : '${size.toStringAsFixed(1)} ${units[unit]}';
}

BoxDecoration _panelDecoration({bool shadow = false}) {
  return BoxDecoration(
    color: _panel,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: _stroke),
    boxShadow: shadow
        ? const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 26,
              offset: Offset(0, 18),
            ),
          ]
        : null,
  );
}
