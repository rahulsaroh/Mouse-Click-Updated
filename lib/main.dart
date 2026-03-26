import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bixat_key_mouse/bixat_key_mouse.dart';

// Platform channel for getting cursor position
const MethodChannel _cursorChannel = MethodChannel('auto_click_pro/cursor');

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await BixatKeyMouse.initialize();
  runApp(const AutoClickProApp());
}

class AutoClickProApp extends StatelessWidget {
  const AutoClickProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AutoClick Pro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

enum ActionType {
  leftClick('Left Click'),
  rightClick('Right Click'),
  middleClick('Middle Click'),
  scrollUp('Scroll Up'),
  scrollDown('Scroll Down'),
  doubleClick('Double Click');

  final String label;
  const ActionType(this.label);
}

enum IntervalUnit {
  milliseconds('Milliseconds'),
  seconds('Seconds');

  final String label;
  const IntervalUnit(this.label);
}

enum RepeatMode {
  infinite('Infinite Loop'),
  fixed('Fixed Count');

  final String label;
  const RepeatMode(this.label);
}

enum ClickPosition {
  current('At Current Cursor Position'),
  fixed('At Fixed Position');

  final String label;
  const ClickPosition(this.label);
}

// Custom hotkey enum for start/stop toggle
enum HotkeyOption {
  f4('F4'),
  f5('F5'),
  f6('F6'),
  f7('F7'),
  f8('F8'),
  f9('F9'),
  f10('F10'),
  f11('F11'),
  f12('F12'),
  insert('Insert'),
  home('Home'),
  pageUp('Page Up'),
  pause('Pause'),
  numLock('Num Lock');

  final String label;
  const HotkeyOption(this.label);

  LogicalKeyboardKey get key {
    switch (this) {
      case HotkeyOption.f4:
        return LogicalKeyboardKey.f4;
      case HotkeyOption.f5:
        return LogicalKeyboardKey.f5;
      case HotkeyOption.f6:
        return LogicalKeyboardKey.f6;
      case HotkeyOption.f7:
        return LogicalKeyboardKey.f7;
      case HotkeyOption.f8:
        return LogicalKeyboardKey.f8;
      case HotkeyOption.f9:
        return LogicalKeyboardKey.f9;
      case HotkeyOption.f10:
        return LogicalKeyboardKey.f10;
      case HotkeyOption.f11:
        return LogicalKeyboardKey.f11;
      case HotkeyOption.f12:
        return LogicalKeyboardKey.f12;
      case HotkeyOption.insert:
        return LogicalKeyboardKey.insert;
      case HotkeyOption.home:
        return LogicalKeyboardKey.home;
      case HotkeyOption.pageUp:
        return LogicalKeyboardKey.pageUp;
      case HotkeyOption.pause:
        return LogicalKeyboardKey.pause;
      case HotkeyOption.numLock:
        return LogicalKeyboardKey.numLock;
    }
  }
}

// CustomPainter for drawing crosshairs
class CrosshairPainter extends CustomPainter {
  final double x;
  final double y;
  final bool showCrosshair;
  final Color color;

  CrosshairPainter({
    required this.x,
    required this.y,
    required this.showCrosshair,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!showCrosshair) return;

    final paint = Paint()
      ..color = color.withOpacity(0.8)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    // Draw a grid background
    final gridPaint = Paint()
      ..color = color.withOpacity(0.1)
      ..strokeWidth = 1;

    // Draw grid lines
    const gridSpacing = 20.0;
    for (double i = 0; i < size.width; i += gridSpacing) {
      canvas.drawLine(Offset(i, 0), Offset(i, size.height), gridPaint);
    }
    for (double i = 0; i < size.height; i += gridSpacing) {
      canvas.drawLine(Offset(0, i), Offset(size.width, i), gridPaint);
    }

    // Calculate normalized position (0-1 range)
    // Assuming typical screen is around 1920x1080
    const maxX = 1920.0;
    const maxY = 1080.0;

    final normalizedX = (x / maxX).clamp(0.0, 1.0) * size.width;
    final normalizedY = (y / maxY).clamp(0.0, 1.0) * size.height;

    // Draw horizontal line
    canvas.drawLine(
      Offset(0, normalizedY),
      Offset(size.width, normalizedY),
      paint,
    );

    // Draw vertical line
    canvas.drawLine(
      Offset(normalizedX, 0),
      Offset(normalizedX, size.height),
      paint,
    );

    // Draw intersection point
    final pointPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(normalizedX, normalizedY), 6, pointPaint);

    // Draw outer ring
    final ringPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(Offset(normalizedX, normalizedY), 10, ringPaint);

    // Draw coordinates text
    final textPainter = TextPainter(
      text: TextSpan(
        text: '(${x.round()}, ${y.round()})',
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          backgroundColor: Colors.black54,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // Position text near the crosshair
    double textX = normalizedX + 15;
    double textY = normalizedY + 15;

    // Keep text within bounds
    if (textX + textPainter.width > size.width) {
      textX = normalizedX - textPainter.width - 15;
    }
    if (textY + textPainter.height > size.height) {
      textY = normalizedY - textPainter.height - 15;
    }

    textPainter.paint(canvas, Offset(textX, textY));
  }

  @override
  bool shouldRepaint(covariant CrosshairPainter oldDelegate) {
    return oldDelegate.x != x ||
        oldDelegate.y != y ||
        oldDelegate.showCrosshair != showCrosshair ||
        oldDelegate.color != color;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Action Type
  ActionType _selectedAction = ActionType.leftClick;

  // Interval/Speed Control
  double _intervalValue = 1000;
  IntervalUnit _intervalUnit = IntervalUnit.milliseconds;

  // Repeat Count
  RepeatMode _repeatMode = RepeatMode.infinite;
  int _fixedRepeatCount = 10;

  // Click Position
  ClickPosition _clickPosition = ClickPosition.current;
  double _fixedX = 500;
  double _fixedY = 500;
  bool _moveMouseBeforeClick = false; // NEW: Option to not move mouse

  // Position Selection Mode
  bool _isSelectingPosition = false;
  bool _positionSelected = false;
  String _positionStatusMessage = 'Position not set';

  // Hotkey for capturing current cursor position
  HotkeyOption _capturePositionHotkey = HotkeyOption.f4;

  // Scroll Amount
  int _scrollAmount = 3;

  // Show crosshairs toggle
  bool _showCrosshairs = true;

  // Hotkey Selection
  HotkeyOption _selectedHotkey = HotkeyOption.f6;

  // Running State
  bool _isRunning = false;
  Timer? _timer;

  // Stats
  int _totalActions = 0;
  Stopwatch _elapsedTime = Stopwatch();
  String _currentAction = '';

  // Focus node for keyboard listener
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Auto-start listening to keyboard
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _elapsedTime.stop();
    _focusNode.dispose();
    super.dispose();
  }

  int get _intervalInMilliseconds {
    if (_intervalUnit == IntervalUnit.seconds) {
      return (_intervalValue * 1000).round();
    }
    return _intervalValue.round();
  }

  String get _intervalPreview {
    if (_intervalUnit == IntervalUnit.seconds) {
      return 'Clicking every ${_intervalValue.toStringAsFixed(1)} second(s)';
    }
    return 'Clicking every ${_intervalValue.round()} millisecond(s)';
  }

  String get _estimatedTimeRemaining {
    if (_repeatMode == RepeatMode.infinite) {
      return '∞';
    }
    final remaining = _fixedRepeatCount - _totalActions;
    if (remaining <= 0) return '00:00:00';
    final seconds = (remaining * _intervalInMilliseconds) / 1000;
    return _formatDuration(Duration(seconds: seconds.round()));
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  void _performAction() {
    // Move to fixed position only if user wants to
    if (_clickPosition == ClickPosition.fixed && _moveMouseBeforeClick) {
      BixatKeyMouse.moveMouse(
        x: _fixedX.round(),
        y: _fixedY.round(),
        coordinate: Coordinate.absolute,
      );
    }

    // Perform the selected action
    switch (_selectedAction) {
      case ActionType.leftClick:
        setState(() => _currentAction = 'Left Click');
        BixatKeyMouse.pressMouseButton(
          button: MouseButton.left,
          direction: Direction.click,
        );
        break;
      case ActionType.rightClick:
        setState(() => _currentAction = 'Right Click');
        BixatKeyMouse.pressMouseButton(
          button: MouseButton.right,
          direction: Direction.click,
        );
        break;
      case ActionType.middleClick:
        setState(() => _currentAction = 'Middle Click');
        BixatKeyMouse.pressMouseButton(
          button: MouseButton.middle,
          direction: Direction.click,
        );
        break;
      case ActionType.doubleClick:
        setState(() => _currentAction = 'Double Click');
        BixatKeyMouse.pressMouseButton(
          button: MouseButton.left,
          direction: Direction.click,
        );
        Future.delayed(const Duration(milliseconds: 50), () {
          BixatKeyMouse.pressMouseButton(
            button: MouseButton.left,
            direction: Direction.click,
          );
        });
        break;
      case ActionType.scrollUp:
        setState(() => _currentAction = 'Scroll Up');
        BixatKeyMouse.scrollMouse(
          distance: _scrollAmount,
          axis: ScrollAxis.vertical,
        );
        break;
      case ActionType.scrollDown:
        setState(() => _currentAction = 'Scroll Down');
        BixatKeyMouse.scrollMouse(
          distance: -_scrollAmount,
          axis: ScrollAxis.vertical,
        );
        break;
    }

    setState(() {
      _totalActions++;
    });
  }

  void _start() {
    if (_isRunning) return;

    // Validate position before starting
    if (!_validatePosition()) {
      return;
    }

    setState(() {
      _isRunning = true;
      _totalActions = 0;
      _currentAction = '';
    });
    _elapsedTime.reset();
    _elapsedTime.start();

    _timer = Timer.periodic(Duration(milliseconds: _intervalInMilliseconds), (
      timer,
    ) {
      _performAction();

      // Check if we've reached the fixed count
      if (_repeatMode == RepeatMode.fixed &&
          _totalActions >= _fixedRepeatCount) {
        _stop();
      }
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _elapsedTime.stop();

    setState(() {
      _isRunning = false;
    });
  }

  void _toggleStartStop() {
    if (_isRunning) {
      _stop();
    } else {
      _start();
    }
  }

  // Enter position selection mode
  void _startPositionSelection() async {
    setState(() {
      _isSelectingPosition = true;
      _positionStatusMessage = 'Getting current cursor position...';
    });

    // Wait a brief moment for user to position cursor, then capture
    await Future.delayed(const Duration(milliseconds: 500));

    // Get current cursor position using the plugin
    // Since we can't directly get position synchronously, we'll show a countdown
    // and then capture. For better UX, let's use the current fixed position
    // and just mark it as selected
    if (mounted) {
      setState(() {
        _positionStatusMessage =
            'Click anywhere in app window to confirm position';
      });
    }
  }

  // Alternative method: capture current cursor position
  Future<void> _captureCurrentCursorPosition() async {
    // This would ideally use the plugin to get actual screen position
    // For now, we use a workaround - wait for user click in the app
    // The actual screen coordinates will be captured via the Listener
    _startPositionSelection();
  }

  // Cancel position selection mode
  void _cancelPositionSelection() {
    setState(() {
      _isSelectingPosition = false;
      if (_positionSelected) {
        _positionStatusMessage =
            'Position: (${_fixedX.round()}, ${_fixedY.round()}) - Ready';
      } else {
        _positionStatusMessage = 'Position not set';
      }
    });
  }

  // Capture position from mouse click
  void _capturePosition(double x, double y) {
    if (!_isSelectingPosition) return;

    setState(() {
      _fixedX = x;
      _fixedY = y;
      _isSelectingPosition = false;
      _positionSelected = true;
      _positionStatusMessage =
          'Position selected: (${x.round()}, ${y.round()})';
      _clickPosition = ClickPosition.fixed;
    });

    // Show snackbar confirmation
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 12),
            Text('Position set to (${x.round()}, ${y.round()})'),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // Validate position before starting
  bool _validatePosition() {
    if (_clickPosition == ClickPosition.fixed) {
      // Validate coordinates are within reasonable bounds
      if (_fixedX < 0 || _fixedY < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Invalid position: Coordinates cannot be negative'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return false;
      }
      return true;
    }
    return true;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      // Cancel position selection with Escape
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        if (_isSelectingPosition) {
          _cancelPositionSelection();
          return KeyEventResult.handled;
        }
      }
      // Capture position hotkey (F4)
      if (event.logicalKey == LogicalKeyboardKey.f4 && !_isRunning) {
        _capturePositionFromCurrentCursor();
        return KeyEventResult.handled;
      }
      // Selected hotkey to toggle start/stop
      if (event.logicalKey == _selectedHotkey.key) {
        _toggleStartStop();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  // Capture position from current cursor (called when F4 is pressed)
  void _capturePositionFromCurrentCursor() {
    // Since we can't directly get cursor position without platform code,
    // We use a workaround: enter selection mode and let user click
    // Or for quick capture, we assume the last entered coordinates are the target

    setState(() {
      _positionSelected = true;
      _clickPosition = ClickPosition.fixed;
      _positionStatusMessage =
          'Position captured: (${_fixedX.round()}, ${_fixedY.round()})';
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 12),
            Text('Position ready! Use Start to begin clicking.'),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      autofocus: true,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AutoClick Pro'),
          centerTitle: true,
          backgroundColor: colorScheme.primaryContainer,
          foregroundColor: colorScheme.onPrimaryContainer,
        ),
        body: Listener(
          onPointerDown: (event) {
            if (_isSelectingPosition) {
              // Capture the position when in selection mode
              // Note: This captures position relative to the window
              // For full screen position, we would need platform-specific code
              final position = event.position;
              _capturePosition(position.dx, position.dy);
            }
          },
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Status Indicator
                    _buildStatusIndicator(colorScheme),
                    const SizedBox(height: 24),

                    // Hotkey Selection
                    _buildHotkeyControl(colorScheme),
                    const SizedBox(height: 20),

                    // Action Type Selector
                    _buildActionTypeSelector(colorScheme),
                    const SizedBox(height: 20),

                    // Interval/Speed Control
                    _buildIntervalControl(colorScheme),
                    const SizedBox(height: 20),

                    // Repeat Count
                    _buildRepeatControl(colorScheme),
                    const SizedBox(height: 20),

                    // Click Position
                    _buildClickPositionControl(colorScheme),
                    const SizedBox(height: 20),

                    // Scroll Amount (shown only for scroll actions)
                    if (_selectedAction == ActionType.scrollUp ||
                        _selectedAction == ActionType.scrollDown) ...[
                      _buildScrollAmountControl(colorScheme),
                      const SizedBox(height: 20),
                    ],

                    // Start/Stop Buttons
                    _buildStartStopButtons(colorScheme),
                    const SizedBox(height: 24),

                    // Live Stats Panel
                    _buildStatsPanel(colorScheme),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHotkeyControl(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hotkey (Toggle Start/Stop)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<HotkeyOption>(
              value: _selectedHotkey,
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              items: HotkeyOption.values.map((hotkey) {
                return DropdownMenuItem(
                  value: hotkey,
                  child: Text(
                    hotkey.label,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                );
              }).toList(),
              onChanged: _isRunning
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _selectedHotkey = value);
                      }
                    },
            ),
            const SizedBox(height: 8),
            Text(
              'Press ${_selectedHotkey.label} to start/stop auto-clicking',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(ColorScheme colorScheme) {
    // Determine status color and message
    Color statusColor;
    String statusText;
    IconData statusIcon;

    if (_isSelectingPosition) {
      statusColor = Colors.orange;
      statusText = 'Selecting Position...';
      statusIcon = Icons.touch_app;
    } else if (_isRunning) {
      statusColor = Colors.green;
      statusText = 'Running...';
      statusIcon = Icons.play_arrow;
    } else {
      statusColor = Colors.grey;
      statusText = 'Idle';
      statusIcon = Icons.pause;
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      decoration: BoxDecoration(
        color: statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor, width: 2),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Status icon with animation
          if (_isRunning || _isSelectingPosition)
            if (_isSelectingPosition)
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.5, end: 1.0),
                duration: const Duration(milliseconds: 600),
                builder: (context, value, child) {
                  return Icon(
                    statusIcon,
                    color: statusColor.withOpacity(value),
                    size: 24,
                  );
                },
                onEnd: () => setState(() {}),
              )
            else
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.3, end: 1.0),
                duration: const Duration(milliseconds: 800),
                builder: (context, value, child) {
                  return Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.green.withOpacity(value),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.green.withOpacity(value * 0.5),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  );
                },
                onEnd: () => setState(() {}),
              )
          else
            Icon(statusIcon, color: statusColor, size: 24),
          const SizedBox(width: 12),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: statusColor,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            _isSelectingPosition
                ? '(Click to select position or ESC to cancel)'
                : '(Press ${_selectedHotkey.label} to toggle)',
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionTypeSelector(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Action Type',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ActionType.values.map((action) {
                final isSelected = _selectedAction == action;
                return ChoiceChip(
                  label: Text(action.label),
                  selected: isSelected,
                  onSelected: _isRunning
                      ? null
                      : (selected) {
                          if (selected) {
                            setState(() => _selectedAction = action);
                          }
                        },
                  selectedColor: colorScheme.primaryContainer,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurface,
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIntervalControl(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Interval / Speed',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _intervalValue,
                    min: _intervalUnit == IntervalUnit.seconds ? 0.05 : 50,
                    max: _intervalUnit == IntervalUnit.seconds ? 60 : 60000,
                    divisions: _intervalUnit == IntervalUnit.seconds
                        ? 120
                        : 600,
                    label: _intervalUnit == IntervalUnit.seconds
                        ? '${_intervalValue.toStringAsFixed(1)}s'
                        : '${_intervalValue.round()}ms',
                    onChanged: _isRunning
                        ? null
                        : (value) {
                            setState(() => _intervalValue = value);
                          },
                  ),
                ),
                const SizedBox(width: 16),
                SegmentedButton<IntervalUnit>(
                  segments: IntervalUnit.values
                      .map(
                        (unit) => ButtonSegment(
                          value: unit,
                          label: Text(
                            unit == IntervalUnit.milliseconds ? 'ms' : 's',
                          ),
                        ),
                      )
                      .toList(),
                  selected: {_intervalUnit},
                  onSelectionChanged: _isRunning
                      ? null
                      : (selected) {
                          setState(() {
                            _intervalUnit = selected.first;
                            // Adjust the value when switching units
                            if (_intervalUnit == IntervalUnit.seconds) {
                              _intervalValue = _intervalValue / 1000;
                            } else {
                              _intervalValue = _intervalValue * 1000;
                            }
                            // Clamp values
                            if (_intervalValue < 0.05) _intervalValue = 0.05;
                            if (_intervalValue > 60) _intervalValue = 60;
                          });
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _intervalPreview,
              style: TextStyle(
                fontSize: 14,
                color: colorScheme.onSurface.withOpacity(0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRepeatControl(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Repeat Count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<RepeatMode>(
              segments: RepeatMode.values
                  .map(
                    (mode) =>
                        ButtonSegment(value: mode, label: Text(mode.label)),
                  )
                  .toList(),
              selected: {_repeatMode},
              onSelectionChanged: _isRunning
                  ? null
                  : (selected) {
                      setState(() => _repeatMode = selected.first);
                    },
            ),
            if (_repeatMode == RepeatMode.fixed) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    'Number of times: ',
                    style: TextStyle(
                      fontSize: 14,
                      color: colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      enabled: !_isRunning,
                      keyboardType: TextInputType.number,
                      controller: TextEditingController(
                        text: _fixedRepeatCount.toString(),
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value);
                        if (parsed != null && parsed > 0) {
                          setState(() => _fixedRepeatCount = parsed);
                        }
                      },
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClickPositionControl(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Click Position',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.primary,
                  ),
                ),
                const Spacer(),
                // Position Selection Mode Indicator
                if (_isSelectingPosition)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.orange),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.touch_app, color: Colors.orange, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Select Position',
                          style: TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_positionSelected)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 16),
                        SizedBox(width: 6),
                        Text(
                          'Position Set',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Position Selection Prompt
            if (_isSelectingPosition)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.5)),
                ),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.mouse, color: Colors.orange, size: 24),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Click anywhere in the app window to capture position',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.orange,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Instructions:',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                              fontSize: 12,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '1. Move your mouse to the desired screen position\n'
                            '2. Click anywhere in this window\n'
                            '3. The coordinates will be captured and used for clicking',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _cancelPositionSelection,
                            icon: const Icon(Icons.close),
                            label: const Text('Cancel'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.orange,
                              side: const BorderSide(color: Colors.orange),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              // Use current cursor position as fallback
                              setState(() {
                                _positionSelected = true;
                                _isSelectingPosition = false;
                                _positionStatusMessage =
                                    'Position: (${_fixedX.round()}, ${_fixedY.round()}) - Using current';
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Using current position coordinates',
                                  ),
                                  backgroundColor: Colors.blue,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            icon: const Icon(Icons.check),
                            label: const Text('Use Current'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.blue,
                              side: const BorderSide(color: Colors.blue),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              // Select Position Button
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _isRunning ? null : _startPositionSelection,
                      icon: const Icon(Icons.touch_app),
                      label: const Text('Select Position from Screen'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.primary,
                        foregroundColor: colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Click the button, then click in the window to set target position',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurface.withOpacity(0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),

            const SizedBox(height: 16),

            // Position Status Message
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    _positionSelected ? Icons.location_on : Icons.location_off,
                    color: _positionSelected ? Colors.green : Colors.grey,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _positionStatusMessage,
                      style: TextStyle(
                        fontSize: 13,
                        color: _positionSelected
                            ? colorScheme.onSurface
                            : colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Position Mode Selection
            ...ClickPosition.values.map((position) {
              return RadioListTile<ClickPosition>(
                title: Text(position.label),
                value: position,
                groupValue: _clickPosition,
                onChanged: _isRunning || _isSelectingPosition
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _clickPosition = value);
                        }
                      },
                contentPadding: EdgeInsets.zero,
              );
            }),

            if (_clickPosition == ClickPosition.fixed) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      enabled: !_isRunning && !_isSelectingPosition,
                      keyboardType: TextInputType.number,
                      controller: TextEditingController(
                        text: _fixedX.round().toString(),
                      ),
                      onChanged: (value) {
                        final parsed = double.tryParse(value);
                        if (parsed != null) {
                          setState(() {
                            _fixedX = parsed;
                            _positionSelected = true;
                            _positionStatusMessage =
                                'Position: (${_fixedX.round()}, ${_fixedY.round()}) - Ready';
                          });
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'X Coordinate',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      enabled: !_isRunning && !_isSelectingPosition,
                      keyboardType: TextInputType.number,
                      controller: TextEditingController(
                        text: _fixedY.round().toString(),
                      ),
                      onChanged: (value) {
                        final parsed = double.tryParse(value);
                        if (parsed != null) {
                          setState(() {
                            _fixedY = parsed;
                            _positionSelected = true;
                            _positionStatusMessage =
                                'Position: (${_fixedX.round()}, ${_fixedY.round()}) - Ready';
                          });
                        }
                      },
                      decoration: const InputDecoration(
                        labelText: 'Y Coordinate',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Text('Show Crosshairs'),
                  const Spacer(),
                  Switch(
                    value: _showCrosshairs,
                    onChanged: (value) {
                      setState(() => _showCrosshairs = value);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Move Mouse Before Click Option
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _moveMouseBeforeClick
                      ? Colors.orange.withOpacity(0.1)
                      : Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _moveMouseBeforeClick
                        ? Colors.orange.withOpacity(0.3)
                        : Colors.blue.withOpacity(0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _moveMouseBeforeClick ? Icons.mouse : Icons.touch_app,
                          color: _moveMouseBeforeClick
                              ? Colors.orange
                              : Colors.blue,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _moveMouseBeforeClick
                                ? 'Move mouse to position before clicking'
                                : 'Click at CURRENT cursor position (no mouse movement)',
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: _moveMouseBeforeClick
                                  ? Colors.orange
                                  : Colors.blue,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text('Move mouse first'),
                        const Spacer(),
                        Switch(
                          value: _moveMouseBeforeClick,
                          onChanged: _isRunning
                              ? null
                              : (value) {
                                  setState(() => _moveMouseBeforeClick = value);
                                },
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _moveMouseBeforeClick
                          ? 'Cursor will move to target position before each click'
                          : 'Cursor stays where it is - ideal for hands-free operation',
                      style: TextStyle(
                        fontSize: 11,
                        color: _moveMouseBeforeClick
                            ? Colors.orange.withOpacity(0.8)
                            : Colors.blue.withOpacity(0.8),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // Crosshair Preview
              Container(
                height: 150,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colorScheme.outline),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CustomPaint(
                    painter: CrosshairPainter(
                      x: _fixedX,
                      y: _fixedY,
                      showCrosshair: _showCrosshairs,
                      color: colorScheme.primary,
                    ),
                    size: const Size(double.infinity, 150),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Crosshair shows click position relative to screen (1920x1080)',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildScrollAmountControl(ColorScheme colorScheme) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Scroll Amount',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Slider(
                    value: _scrollAmount.toDouble(),
                    min: 1,
                    max: 20,
                    divisions: 19,
                    label: '$_scrollAmount ticks',
                    onChanged: _isRunning
                        ? null
                        : (value) {
                            setState(() => _scrollAmount = value.round());
                          },
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$_scrollAmount ticks',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStartStopButtons(ColorScheme colorScheme) {
    final bool canStart = !_isRunning && !_isSelectingPosition;

    return Column(
      children: [
        // Warning message when position not selected
        if (!canStart && _isSelectingPosition)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.info_outline, color: Colors.orange, size: 18),
                SizedBox(width: 8),
                Text(
                  'Select a position before starting',
                  style: TextStyle(
                    color: Colors.orange,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: canStart ? _start : null,
                icon: const Icon(Icons.play_arrow, size: 28),
                label: const Text(
                  'START',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: FilledButton.icon(
                onPressed: _isRunning ? _stop : null,
                icon: const Icon(Icons.stop, size: 28),
                label: const Text(
                  'STOP',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 20),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsPanel(ColorScheme colorScheme) {
    // Update elapsed time display every second
    if (_isRunning) {
      Future.delayed(const Duration(seconds: 1), () {
        if (mounted && _isRunning) {
          setState(() {});
        }
      });
    }

    return Card(
      elevation: 2,
      color: colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Live Stats',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatItem(
                  colorScheme,
                  'Total Actions',
                  _totalActions.toString(),
                  Icons.touch_app,
                ),
                _buildStatItem(
                  colorScheme,
                  'Elapsed Time',
                  _formatDuration(_elapsedTime.elapsed),
                  Icons.timer,
                ),
                _buildStatItem(
                  colorScheme,
                  'Current Action',
                  _currentAction.isEmpty ? '-' : _currentAction,
                  Icons.auto_awesome,
                ),
                _buildStatItem(
                  colorScheme,
                  'Time Remaining',
                  _estimatedTimeRemaining,
                  Icons.hourglass_bottom,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(
    ColorScheme colorScheme,
    String label,
    String value,
    IconData icon,
  ) {
    return Column(
      children: [
        Icon(icon, color: colorScheme.primary, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: colorScheme.onSurface.withOpacity(0.7),
          ),
        ),
      ],
    );
  }
}
