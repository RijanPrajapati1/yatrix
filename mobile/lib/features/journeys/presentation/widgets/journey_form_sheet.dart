import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_dimensions.dart';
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppDimensions.spaceMd, 0, AppDimensions.spaceMd, AppDimensions.spaceLg),
      child: Form(
        key: _formKey,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(editing ? 'Edit journey' : 'New journey', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: AppDimensions.spaceMd),
          TextFormField(
            controller: _title,
            autofocus: !editing,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Title', hintText: 'Annapurna circuit'),
            validator: (v) => (v == null || v.trim().isEmpty) ? 'Give your journey a name' : null,
          ),
          TextFormField(
            controller: _description,
            maxLength: 2000,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Description (optional)'),
          ),
          const SizedBox(height: AppDimensions.spaceXs),
          Text('Who can see it', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: AppDimensions.spaceXs),
          SegmentedButton<JourneyVisibility>(
            segments: [for (final v in JourneyVisibility.values) ButtonSegment(value: v, label: Text(v.label))],
            selected: {_visibility},
            onSelectionChanged: (s) => setState(() => _visibility = s.first),
          ),
          const SizedBox(height: AppDimensions.spaceLg),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _submit, child: Text(editing ? 'Save' : 'Start journey')),
          ),
        ]),
      ),
    );
  }
}
