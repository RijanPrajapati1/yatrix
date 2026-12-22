import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
import '../../../../core/utils/validators.dart';

/// Asks for one line (or a short paragraph) of text. Pops the trimmed text, or
/// null when cancelled.
///
/// When [required] is set, an empty answer shows "[requiredField] is required"
/// under the field instead of closing, the same inline validation the forms use.
Future<String?> showTextPrompt(
  BuildContext context, {
  required String title,
  required String hint,
  bool multiline = false,
  bool required = true,
  String requiredField = 'This field',
  String confirmLabel = 'Add',
  String? initial,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _TextPromptDialog(
      title: title,
      hint: hint,
      multiline: multiline,
      required: required,
      requiredField: requiredField,
      confirmLabel: confirmLabel,
      initial: initial,
    ),
  );
}

/// Owns its controller, so it is disposed together with the dialog, after the
/// closing animation has finished. Disposing it when the dialog's future
/// completes would leave the still-visible field listening to a dead controller.
class _TextPromptDialog extends StatefulWidget {
  final String title;
  final String hint;
  final bool multiline;
  final bool required;
  final String requiredField;
  final String confirmLabel;
  final String? initial;

  const _TextPromptDialog({
    required this.title,
    required this.hint,
    required this.multiline,
    required this.required,
    required this.requiredField,
    required this.confirmLabel,
    this.initial,
  });

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    // Two equal 48 px buttons side by side, as on every dialog in the redesign.
    const buttonSize = Size(0, 48);
    return AlertDialog(
      title: Text(widget.title),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLines: widget.multiline ? 5 : 1,
          minLines: widget.multiline ? 3 : 1,
          maxLength: widget.multiline ? 4000 : 200,
          textCapitalization: TextCapitalization.sentences,
          // Enter adds a new line in a note; on a single line it confirms.
          textInputAction: widget.multiline ? TextInputAction.newline : TextInputAction.done,
          onFieldSubmitted: widget.multiline ? null : (_) => _submit(),
          decoration: InputDecoration(hintText: widget.hint),
          validator: widget.required ? (v) => Validators.required(v, field: widget.requiredField) : null,
        ),
      ),
      actions: [
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(minimumSize: buttonSize),
              child: const Text('Cancel'),
            ),
          ),
          const SizedBox(width: AppDimensions.spaceSm - 2),
          Expanded(
            child: FilledButton(
              onPressed: _submit,
              style: FilledButton.styleFrom(minimumSize: buttonSize),
              child: Text(widget.confirmLabel),
            ),
          ),
        ]),
      ],
    );
  }
}
