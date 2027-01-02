import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uqi_flutter/uqi_client.dart';

import '../models.dart';
import '../services/progress_service.dart';
import '../services/uqi_game_service.dart';
import '../services/uqi_interaction_input.dart';
import '../theme.dart';

/// Generic player for UQI-published stages. Answers are always validated by
/// the private UQI schema; this screen never receives an answer key.
class UqiPuzzleScreen extends StatefulWidget {
  const UqiPuzzleScreen({super.key, required this.level});

  final PuzzleLevel level;

  @override
  State<UqiPuzzleScreen> createState() => _UqiPuzzleScreenState();
}

class _UqiPuzzleScreenState extends State<UqiPuzzleScreen> {
  final TextEditingController _answer = TextEditingController();
  final Stopwatch _stopwatch = Stopwatch();
  bool _loading = true;
  bool _busy = false;
  bool _completed = false;
  String? _error;
  String _feedback = '';
  UqiStageBundle? _bundle;
  int _questionIndex = 0;
  int _selectedOption = 0;
  int _hintOrder = 0;
  String _hintText = '';
  List<Map<String, dynamic>> _matchingLeftItems = const [];
  List<Map<String, dynamic>> _matchingRightItems = const [];
  Map<String, String> _matchingSelections = {};
  List<Map<String, dynamic>> _sequenceItems = [];

  String _interactionMode(UqiQuestion question) =>
      (question.interactionMode ??
              question.payload['interactionMode']?.toString() ??
              '')
          .trim()
          .toLowerCase();

  void _prepareInteractiveInput(UqiQuestion question) {
    final mode = _interactionMode(question);
    if (mode == 'matching') {
      _matchingLeftItems =
          UqiInteractionInput.parseItems(question.payload['leftItems']);
      _matchingRightItems =
          UqiInteractionInput.parseItems(question.payload['rightItems']);
      _matchingSelections = {};
      _sequenceItems = [];
    } else if (mode == 'sequence' || mode == 'word_order') {
      _sequenceItems =
          UqiInteractionInput.parseItems(question.payload['items']);
      _matchingLeftItems = [];
      _matchingRightItems = [];
      _matchingSelections = {};
    } else {
      _matchingLeftItems = [];
      _matchingRightItems = [];
      _matchingSelections = {};
      _sequenceItems = [];
    }
  }

  UqiQuestion? get _question {
    final bundle = _bundle;
    if (bundle == null ||
        _questionIndex < 0 ||
        _questionIndex >= bundle.questions.length) {
      return null;
    }
    return bundle.questions[_questionIndex];
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _answer.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  Future<void> _load() async {
    final gameCode = widget.level.uqiGameCode;
    final stageNumber = widget.level.uqiStageNumber;
    if (gameCode == null || stageNumber == null) {
      setState(() {
        _loading = false;
        _error = 'معرّف المرحلة غير صالح.';
      });
      return;
    }
    try {
      final bundle = await UqiGameService.stage(stageNumber)
          .timeout(const Duration(seconds: 12));
      if (bundle.gameCode != gameCode ||
          bundle.stageNumber != stageNumber ||
          bundle.status != 'published' ||
          bundle.questions.isEmpty) {
        throw StateError('stage_not_playable');
      }
      if (!mounted) return;
      setState(() {
        _bundle = bundle;
        _prepareInteractiveInput(bundle.questions.first);
        _loading = false;
        _error = null;
      });
      _stopwatch.start();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل المرحلة أو انتهت صلاحية الاتصال. حاول التحديث.';
      });
    }
  }

  Future<void> _submit() async {
    final question = _question;
    if (question == null || _busy || _completed) return;
    final mode = _interactionMode(question);
    final isChoice = question.type == 'multiple_choice';
    final isMatching = mode == 'matching';
    final isSequence = mode == 'sequence' || mode == 'word_order';
    final typed = _answer.text.trim();

    if (isChoice && _selectedOption == 0) {
      setState(() => _feedback = 'اختر إجابة أولاً.');
      return;
    }

    var response = typed;
    if (isMatching) {
      final matchingResponse = UqiInteractionInput.matchingAnswer(
        leftItems: _matchingLeftItems,
        rightItems: _matchingRightItems,
        selections: _matchingSelections,
      );
      if (matchingResponse == null) {
        setState(() => _feedback =
            'أكمل كل المطابقات، واستخدم كل عنصر في الجهة اليمنى مرة واحدة.');
        return;
      }
      response = matchingResponse;
    } else if (isSequence) {
      final sequenceResponse = UqiInteractionInput.sequenceAnswer(_sequenceItems);
      if (sequenceResponse == null) {
        setState(() => _feedback = 'تعذر قراءة ترتيب العناصر. أعد تحميل المرحلة.');
        return;
      }
      response = sequenceResponse;
    }

    if (!isChoice && response.trim().isEmpty) {
      setState(() => _feedback = 'اكتب إجابتك أولاً.');
      return;
    }

    setState(() {
      _busy = true;
      _feedback = '';
    });
    try {
      final result = await UqiGameService.answer(
        ticketId: question.ticketId,
        optionOrder: isChoice ? _selectedOption : null,
        answer: isChoice ? null : response,
        responseMs: _stopwatch.elapsedMilliseconds.clamp(0, 3600000),
      ).timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (!result.correct) {
        setState(() {
          _busy = false;
          _feedback = result.attemptsRemaining > 0
              ? 'ليست صحيحة بعد. تبقّت ${result.attemptsRemaining} محاولة.'
              : 'انتهت محاولات هذه البطاقة. ارجع إلى قائمة المراحل.';
        });
        return;
      }
      setState(() {
        _busy = false;
        _feedback = result.explanation?.trim().isNotEmpty == true
            ? 'إجابة صحيحة!\n${result.explanation}'
            : 'إجابة صحيحة!';
      });
      _stopwatch.stop();
      await Future<void>.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      if (_questionIndex + 1 < (_bundle?.questions.length ?? 0)) {
        setState(() {
          _questionIndex++;
          _selectedOption = 0;
          _hintOrder = 0;
          _hintText = '';
          _feedback = '';
          _answer.clear();
          _prepareInteractiveInput(_question!);
        });
        _stopwatch
          ..reset()
          ..start();
        return;
      }
      await ProgressService().completeUqiStageLocally(widget.level.id);
      if (!mounted) return;
      setState(() {
        _completed = true;
        _feedback = 'اكتملت المرحلة وتم حفظ تقدمك على هذا الجهاز.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _feedback = 'تعذر التحقق الآن. لم يتم احتساب الإجابة؛ حاول مجدداً.';
      });
    }
  }

    Future<void> _showNextHint() async {
    final question = _question;
    if (question == null || _busy || _completed) return;
    final nextOrder = _hintOrder + 1;
    if (nextOrder > question.hintCount || nextOrder > 3) return;
    setState(() {
      _busy = true;
      _feedback = '';
    });
    try {
      final result = await UqiGameService.hint(
        ticketId: question.ticketId,
        hintOrder: nextOrder,
      ).timeout(const Duration(seconds: 10));
      if (!mounted) return;
      if (result.billingMode != 'free') {
        setState(() {
          _busy = false;
          _feedback = 'هذا التلميح يحتاج إلى ربط آمن باقتصاد اللعبة.';
        });
        return;
      }
      setState(() {
        _hintOrder = result.hintOrder;
        _hintText = result.hintText;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _feedback = 'لم نتمكن من تحميل التلميح. حاول مجدداً.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final question = _question;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.level.title),
        actions: [
          if (_bundle != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: Center(
                child: Text(
                  '${_questionIndex + 1}/${_bundle!.questions.length}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _errorPanel()
                : question == null
                    ? _errorPanel(message: 'لا يوجد سؤال منشور في هذه المرحلة.')
                    : _questionPanel(question),
      ),
    );
  }

  Widget _errorPanel({String? message}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(message ?? _error ?? 'تعذر تحميل المرحلة.'),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                    _feedback = '';
                  });
                  _load();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('إعادة المحاولة'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('العودة إلى المراحل'),
              ),
            ],
          ),
        ),
      );

  Widget _questionPanel(UqiQuestion question) {
    final mode = _interactionMode(question);
    final isChoice = question.type == 'multiple_choice';
    final isTrueFalse = question.type == 'true_false';
    final payloadInstruction = question.payload['instructionAr'] ??
        question.payload['instruction_ar'] ??
        question.payload['description'];
    final imageUrl = (question.payload['imageUrl'] ??
            question.payload['image_url'])
        ?.toString();
    final validImage = imageUrl != null &&
        Uri.tryParse(imageUrl)?.scheme == 'https';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: LughzTheme.panel,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: LughzTheme.blue.withValues(alpha: .35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'المرحلة ${widget.level.uqiStageNumber}',
                style: const TextStyle(
                  color: LughzTheme.mint,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                question.question,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  height: 1.55,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (payloadInstruction != null &&
                  payloadInstruction.toString().trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  payloadInstruction.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
              if (validImage) ...[
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    imageUrl,
                    height: 180,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        if ((isChoice || isTrueFalse) && question.options.isNotEmpty)
          ...question.options.map((option) {
            final selected = _selectedOption == option.order;
            return Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: OutlinedButton(
                onPressed: _busy || _completed
                    ? null
                    : () {
                        if (isTrueFalse) {
                          _answer.text = option.text;
                          _submit();
                        } else {
                          setState(() => _selectedOption = option.order);
                        }
                      },
                style: OutlinedButton.styleFrom(
                  alignment: AlignmentDirectional.centerStart,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  backgroundColor:
                      selected ? LughzTheme.blue.withValues(alpha: .22) : null,
                  side: BorderSide(
                    color: selected ? LughzTheme.mint : Colors.white24,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Text(
                  option.text,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            );
          })
        else if (mode == 'matching' && _matchingLeftItems.isNotEmpty &&
            _matchingRightItems.isNotEmpty)
          ..._matchingLeftItems.map((left) {
            final leftId = left['id'].toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 14, 8),
              decoration: BoxDecoration(
                color: LughzTheme.panel,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white24),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text(
                      left['text'].toString(),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: DropdownButton<String>(
                      value: _matchingSelections[leftId],
                      isExpanded: true,
                      hint: const Text('اختر المطابقة'),
                      underline: const SizedBox.shrink(),
                      items: _matchingRightItems
                          .map((right) => DropdownMenuItem<String>(
                                value: right['id'].toString(),
                                child: Text(
                                  right['text'].toString(),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: _busy || _completed
                          ? null
                          : (value) {
                              setState(() {
                                if (value == null) {
                                  _matchingSelections.remove(leftId);
                                } else {
                                  _matchingSelections[leftId] = value;
                                }
                              });
                            },
                    ),
                  ),
                ],
              ),
            );
          })
        else if ((mode == 'sequence' || mode == 'word_order') &&
            _sequenceItems.length >= 2)
          ReorderableListView.builder(
            key: ValueKey('uqi-sequence-${question.questionId}'),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _sequenceItems.length,
            onReorder: _busy || _completed
                ? (_, __) {}
                : (oldIndex, newIndex) {
                    setState(() {
                      if (newIndex > oldIndex) newIndex--;
                      final moved = _sequenceItems.removeAt(oldIndex);
                      _sequenceItems.insert(newIndex, moved);
                    });
                  },
            itemBuilder: (context, index) {
              final item = _sequenceItems[index];
              final itemId = item['id'].toString();
              return Card(
                key: ValueKey('uqi-sequence-item-$itemId'),
                color: LughzTheme.panel,
                child: ListTile(
                  leading: const Icon(Icons.drag_handle_rounded),
                  title: Text(
                    item['text'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  trailing: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: LughzTheme.mint,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              );
            },
          )
        else
          TextField(
            controller: _answer,
            enabled: !_busy && !_completed,
            minLines: 1,
            maxLines: 4,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: question.type == 'short_answer'
                  ? 'اكتب الإجابة'
                  : 'اكتب حلك أو النتيجة',
              filled: true,
              fillColor: LughzTheme.panel,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        if (!(isTrueFalse && question.options.isNotEmpty)) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy || _completed ? null : _submit,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(_busy ? 'جارٍ التحقق...' : 'تحقق من الإجابة'),
          ),
        ],
        if (question.hintCount > _hintOrder && !_completed) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _showNextHint,
            icon: const Icon(Icons.lightbulb_outline),
            label: Text('التلميح ${_hintOrder + 1} من ${question.hintCount}'),
          ),
        ],
        if (_hintText.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: LughzTheme.gold.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: LughzTheme.gold.withValues(alpha: .35)),
            ),
            child: Text(_hintText, style: const TextStyle(height: 1.5)),
          ),
        ],
        if (_feedback.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(_feedback, textAlign: TextAlign.center),
        ],
        if (_completed) ...[
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('العودة إلى العالم'),
          ),
        ],
      ],
    );
  }
}
