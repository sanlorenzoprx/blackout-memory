import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/script.dart';
import '../services/api_service.dart';

class SessionScreen extends StatefulWidget {
  final Script script;
  const SessionScreen({super.key, required this.script});

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  late Script _script;
  int _currentIndex = 0;
  double _blackoutLevel = 0.0;
  String? _blackedText;
  String? _lastNote;
  String? _framePurpose;
  String? _frameOneJob;
  final _transcriptController = TextEditingController();
  bool _busy = false;
  String _phase = 'frame'; // frame | blackout | practice | recap

  ScriptSection get _section => _script.sections[_currentIndex];

  @override
  void initState() {
    super.initState();
    _script = widget.script;
    _loadFrame();
  }

  Future<void> _loadFrame() async {
    setState(() => _busy = true);
    try {
      final api = context.read<ApiService>();
      final frame = await api.frameSection(_section.content);
      setState(() {
        _framePurpose = frame['purpose'] as String?;
        _frameOneJob = frame['oneJob'] as String?;
        _phase = 'frame';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyBlackout(double level) async {
    setState(() => _busy = true);
    try {
      final api = context.read<ApiService>();
      final result = await api.blackout(_section.content, level: level);
      setState(() {
        _blackoutLevel = level;
        _blackedText = result;
        _phase = 'blackout';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _getNote() async {
    final transcript = _transcriptController.text.trim();
    if (transcript.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type (or later record) what you said.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final api = context.read<ApiService>();
      final note = await api.getFeedback(
        original: _section.content,
        transcript: transcript,
        previousNote: _lastNote,
      );
      setState(() {
        _lastNote = note;
        _phase = 'practice';
        _section.ownership = (_section.ownership + 0.15).clamp(0.0, 1.0);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _nextSection() {
    if (_currentIndex >= _script.sections.length - 1) {
      setState(() => _phase = 'recap');
      return;
    }
    setState(() {
      _currentIndex++;
      _blackoutLevel = 0.0;
      _blackedText = null;
      _lastNote = null;
      _transcriptController.clear();
      _framePurpose = null;
      _frameOneJob = null;
    });
    _loadFrame();
  }

  @override
  void dispose() {
    _transcriptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Section ${_currentIndex + 1} / ${_script.sections.length}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${(_section.ownership * 100).round()}% owned',
                style: const TextStyle(fontSize: 13, color: Color(0xFF9A958A)),
              ),
            ),
          ),
        ],
      ),
      body: _busy && _framePurpose == null
          ? const Center(child: CircularProgressIndicator())
          : _phase == 'recap'
              ? _buildRecap()
              : _buildSessionBody(),
    );
  }

  Widget _buildSessionBody() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        if (_framePurpose != null) ...[
          _label('PURPOSE'),
          Text(_framePurpose!, style: const TextStyle(fontSize: 15, height: 1.4)),
          const SizedBox(height: 6),
          if (_frameOneJob != null)
            Text(
              'One job: $_frameOneJob',
              style: const TextStyle(fontSize: 14, color: Color(0xFF8B7355), fontWeight: FontWeight.w500),
            ),
          const SizedBox(height: 24),
        ],
        _label('SCRIPT'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C21),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            _blackedText ?? _section.content,
            style: TextStyle(
              fontSize: 15.5,
              height: 1.55,
              color: _blackedText != null ? const Color(0xFFE8E4D9) : const Color(0xFFD0CBBF),
              letterSpacing: 0.1,
            ),
          ),
        ),
        const SizedBox(height: 20),
        _label('BLACKOUT LEVEL'),
        Row(
          children: [
            Expanded(
              child: Slider(
                value: _blackoutLevel,
                min: 0,
                max: 0.85,
                divisions: 17,
                label: '${(_blackoutLevel * 100).round()}%',
                activeColor: const Color(0xFFE8E4D9),
                onChanged: (v) => setState(() => _blackoutLevel = v),
                onChangeEnd: (v) => _applyBlackout(v),
              ),
            ),
            Text('${(_blackoutLevel * 100).round()}%', style: const TextStyle(fontSize: 13)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Raise the level until you can still deliver the intention with almost nothing left.',
          style: TextStyle(fontSize: 12.5, color: Colors.grey[600], height: 1.35),
        ),
        const SizedBox(height: 28),
        _label('YOUR DELIVERY (type for now)'),
        TextField(
          controller: _transcriptController,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Speak it, then type what you actually said…\n(Real mic + Whisper comes next)',
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _busy ? null : _getNote,
            child: const Text('Get one coaching note'),
          ),
        ),
        if (_lastNote != null) ...[
          const SizedBox(height: 24),
          _label('ONE NOTE'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2419),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF8B7355).withOpacity(0.4)),
            ),
            child: Text(
              _lastNote!,
              style: const TextStyle(fontSize: 15.5, height: 1.45, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: _nextSection,
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFFE8E4D9),
              side: const BorderSide(color: Color(0xFF3A3A40)),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: Text(
              _currentIndex >= _script.sections.length - 1 ? 'Finish session' : 'Next section →',
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRecap() {
    final avg = _script.sections.map((s) => s.ownership).reduce((a, b) => a + b) / _script.sections.length;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Session complete', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Text(
            'Average ownership: ${(avg * 100).round()}%\n\nThe goal is not perfect quiet recall.\nThe goal is automatic delivery while your attention stays on the other person.',
            style: const TextStyle(height: 1.5, color: Color(0xFFB0A99A)),
          ),
          const SizedBox(height: 32),
          ..._script.sections.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(child: Text(s.title, style: const TextStyle(fontSize: 14))),
                    Text('${(s.ownership * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              )),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Back to start'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.1,
            color: Color(0xFF6B6558),
          ),
        ),
      );
}
