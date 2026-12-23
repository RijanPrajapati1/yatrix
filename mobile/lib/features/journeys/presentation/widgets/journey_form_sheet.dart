import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_colors_ext.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../domain/journey.dart';

typedef JourneyFormResult = ({String title, String description, JourneyVisibility visibility});

/// Create or edit a journey's title, description and who can see it.
Future<JourneyFormResult?> showJourneyForm(BuildContext context, {Journey? existing}) {
  return showModalBottomSheet<JourneyFormResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: _JourneyForm(existing: existing),
    ),
  );
}

class _JourneyForm extends StatefulWidget {
  final Journey? existing;
  const _JourneyForm({this.existing});

  @override
  State<_JourneyForm> createState() => _JourneyFormState();
}

class _JourneyFormState extends State<_JourneyForm> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(text: widget.existing?.description);
  late JourneyVisibility _visibility = widget.existing?.visibility ?? JourneyVisibility.private;
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (title: _title.text.trim(), description: _description.text.trim(), visibility: _visibility));
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    final tokens = context.appColors;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text(
                  editing ? 'Edit journey' : 'New journey',
                  style: AppTextStyles.headlineMd.copyWith(color: tokens.textPrimary, fontSize: 20),
                ),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ]),
            const SizedBox(height: 12),
            const _Label('Title'),
            TextFormField(
              controller: _title,
              autofocus: !editing,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Annapurna circuit'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Give your journey a name' : null,
            ),
            const SizedBox(height: 4),
            const _Label('Description (optional)'),
            TextFormField(
              controller: _description,
              maxLength: 2000,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 4),
            const _Label('Who can see it'),
            _VisibilityControl(value: _visibility, onChanged: (v) => setState(() => _visibility = v)),
            const SizedBox(height: 22),
            AppButton(label: editing ? 'Save' : 'Start journey', onPressed: _submit),
          ]),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(
          text,
          style: AppTextStyles.labelLg.copyWith(color: context.appColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
      );
}

/// Three-way segmented control: a sunken track with the chosen option raised.
class _VisibilityControl extends StatelessWidget {
  final JourneyVisibility value;
  final ValueChanged<JourneyVisibility> onChanged;

  const _VisibilityControl({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final tokens = context.appColors;
    return Container(
      height: 50,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: tokens.surfaceAlt, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        for (final v in JourneyVisibility.values)
          Expanded(
            child: Semantics(
              selected: v == value,
              button: true,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  color: v == value ? tokens.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: v == value ? const [BoxShadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 2))] : null,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChanged(v),
                    child: Center(
                      child: Text(
                        v.label,
                        style: AppTextStyles.labelLg.copyWith(
                          color: v == value ? tokens.textPrimary : tokens.textSecondary,
                          fontWeight: v == value ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
