import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';

class MessageInputBar extends StatefulWidget {
  const MessageInputBar({super.key, required this.onSend, this.enabled = true});

  final bool Function(String message) onSend;

  final bool enabled;

  @override
  State<MessageInputBar> createState() => _MessageInputBarState();
}

class _MessageInputBarState extends State<MessageInputBar> {
  final _controller = TextEditingController();

  bool _canSend = false;

  void _onTextChanged(String value) {
    final canSend = value.trim().isNotEmpty;

    if (_canSend != canSend) {
      setState(() {
        _canSend = canSend;
      });
    }
  }

  void _sendMessage() {
    if (!widget.enabled || !_canSend) {
      return;
    }

    final message = _controller.text.trim();

    if (message.isEmpty) {
      return;
    }

    final accepted = widget.onSend(message);

    if (!accepted) {
      return;
    }

    _controller.clear();

    setState(() {
      _canSend = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surface,

      child: SafeArea(
        top: false,

        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppConstants.spacingSm,
            vertical: AppConstants.spacingSm,
          ),

          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: theme.dividerColor)),
          ),

          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,

            children: [
              Expanded(
                child: TextField(
                  controller: _controller,

                  enabled: widget.enabled,

                  minLines: 1,
                  maxLines: 5,

                  keyboardType: TextInputType.multiline,

                  textInputAction: TextInputAction.newline,

                  textCapitalization: TextCapitalization.sentences,

                  onChanged: _onTextChanged,

                  decoration: InputDecoration(
                    hintText: 'Type a message...',

                    filled: true,

                    fillColor: colorScheme.surfaceContainerHighest,

                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),

                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),

                      borderSide: BorderSide.none,
                    ),

                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),

                      borderSide: BorderSide.none,
                    ),

                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),

                      borderSide: BorderSide(color: colorScheme.primary),
                    ),
                  ),
                ),
              ),

              const SizedBox(width: AppConstants.spacingSm),

              SizedBox(
                width: 48,
                height: 48,

                child: IconButton.filled(
                  key: const Key('send_message_button'),

                  tooltip: 'Send message',

                  onPressed: widget.enabled && _canSend ? _sendMessage : null,

                  icon: const Icon(Icons.send_rounded, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
