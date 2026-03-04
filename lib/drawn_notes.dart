import 'package:flutter/material.dart';

class DrawingPage extends StatefulWidget {
  const DrawingPage({super.key});

  @override
  State<DrawingPage> createState() => _DrawingPageState();
}

class _DrawingPageState extends State<DrawingPage> {

  final List<List<Offset>> strokes = [];
  List<Offset>? currentStroke;

  void _startStroke(Offset pos) {
    currentStroke = [pos];
    strokes.add(currentStroke!);
  }

  void _extendStroke(Offset pos) {
    setState(() {
      currentStroke?.add(pos);
    });
  }

  void _endStroke() {
    currentStroke = null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Drawing"),
      ),
      body: GestureDetector(
        onPanStart: (details) => _startStroke(details.localPosition),
        onPanUpdate: (details) => _extendStroke(details.localPosition),
        onPanEnd: (_) => _endStroke(),
        child: CustomPaint(
          painter: StrokePainter(strokes),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class StrokePainter extends CustomPainter {

  final List<List<Offset>> strokes;

  StrokePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {

    final paint = Paint()
      ..color = Colors.black
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (final stroke in strokes) {
      for (int i = 0; i < stroke.length - 1; i++) {
        canvas.drawLine(
          stroke[i],
          stroke[i + 1],
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant StrokePainter oldDelegate) => true;
}