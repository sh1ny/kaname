part of 'sessions_section.dart';

/// The unanswered question belongs to this view, never to the next viewer.
final class _BulkQuestion extends StatefulWidget {
  const _BulkQuestion({
    required this.phone,
    required this.ask,
    required this.withRows,
  });
  final bool phone;
  final bool withRows;
  final Future<BulkOutcome?> Function() ask;
  @override
  State<_BulkQuestion> createState() => _BulkQuestionState();
}

class _BulkQuestionState extends State<_BulkQuestion> {
  final _heading = FocusNode(skipTraversal: true);
  final _retry = FocusNode();
  bool _sending = false;
  bool _refused = false;
  @override
  void dispose() {
    _heading.dispose();
    _retry.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_sending) return;
    setState(() => _sending = true);
    _heading.requestFocus();
    final result = await widget.ask();
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    if (result == BulkOutcome.refused) {
      setState(() {
        _sending = false;
        _refused = true;
      });
      _retry.requestFocus();
    } else {
      Navigator.pop(context, result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final phone = widget.phone;
    final actions = [
      TextButton(
        autofocus: !_refused,
        onPressed: () => Navigator.pop(context),
        child: Text(l.esiCancel),
      ),
      FilledButton(
        focusNode: _retry,
        onPressed: _confirm,
        child: Text(_refused ? l.sessionsTry : l.sessionsEverywhere),
      ),
    ];
    final content = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!_sending) Navigator.pop(context);
        },
      },
      child: FocusTraversalGroup(
        child: SingleChildScrollView(
          key: const ValueKey('end-others-dialog'),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Focus(
                focusNode: _heading,
                child: Semantics(
                  header: true,
                  child: Text(l.sessionsQuestion, style: EmberType.title),
                ),
              ),
              if (_sending)
                Semantics(
                  liveRegion: true,
                  label: l.sessionsPending,
                  excludeSemantics: true,
                  child: Text(l.sessionsEnding),
                )
              else ...[
                if (_refused)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.withRows
                          ? l.sessionsOthersRefused
                          : l.sessionsAllRefused,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  )
                else
                  Semantics(
                    role: SemanticsRole.list,
                    explicitChildNodes: true,
                    child: Column(
                      spacing: 8,
                      children: [
                        for (final point in [
                          l.sessionsEveryAccount,
                          l.sessionsStay,
                          l.sessionsLater,
                        ])
                          Semantics(
                            container: true,
                            role: SemanticsRole.listItem,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const ExcludeSemantics(child: Text('•  ')),
                                Expanded(child: Text(point)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                if (phone)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      for (final button in actions)
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: button,
                        ),
                    ],
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: actions,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
    return phone
        ? SafeArea(child: content)
        : Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: content,
            ),
          );
  }
}
