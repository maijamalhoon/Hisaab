part of 'forms.dart';

Future<void> editRecordForm(
  BuildContext context,
  FinanceController controller,
  Object record,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _EditRecordForm(controller, record),
);

class _EditRecordForm extends StatefulWidget {
  const _EditRecordForm(this.controller, this.record);
  final FinanceController controller;
  final Object record;
  @override
  State<_EditRecordForm> createState() => _EditRecordFormState();
}

class _EditRecordFormState extends State<_EditRecordForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _relationship;
  late bool _archived;
  late String _color;
  String? _photo;
  bool _busy = false;
  String? _error;
  Person? get _person =>
      widget.record is Person ? widget.record as Person : null;
  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _name = TextEditingController(
      text: switch (r) {
        Person p => p.name,
        Account a => a.name,
        SpendingCategory c => c.name,
        _ => '',
      },
    );
    _relationship = TextEditingController(text: _person?.relationship ?? '');
    _archived = switch (r) {
      Person p => p.archived,
      Account a => a.archived,
      SpendingCategory c => c.archived,
      _ => false,
    };
    _color = _person?.avatarColorHex ?? '#A798FF';
    _photo = _person?.photoPath;
  }

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final photo = await _pickPrivatePhoto();
      if (mounted && photo != null) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Photo could not open. Choose an image under 3 MB, or keep your avatar.',
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = widget.record;
      if (r is Account) {
        await widget.controller.editAccount(r.id, _name.text, _archived);
      }
      if (r is Person) {
        await widget.controller.editPerson(
          r.copyWith(
            name: _name.text,
            relationship: _relationship.text,
            avatarColorHex: _color,
            photoPath: _photo,
            clearPhoto: _photo == null,
            archived: _archived,
          ),
        );
      }
      if (r is SpendingCategory) {
        await widget.controller.editCategory(
          r.copyWith(name: _name.text, archived: _archived),
        );
      }
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: _person != null
        ? 'Edit person'
        : widget.record is Account
        ? 'Edit account'
        : 'Edit category',
    dirty: () => true,
    busy: _busy,
    children: [
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_person != null) ...[
              Center(
                child: PersonAvatar(
                  _person!.copyWith(
                    avatarColorHex: _color,
                    photoPath: _photo,
                    clearPhoto: _photo == null,
                  ),
                  size: 80,
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: _busy ? null : _pickPhoto,
                    child: const Text('Choose photo'),
                  ),
                  if (_photo != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _photo = null),
                      child: const Text('Remove photo'),
                    ),
                ],
              ),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final color in [
                    '#A798FF',
                    '#69D8BD',
                    '#FFB66F',
                    '#EFA5CE',
                    '#8AC7F8',
                  ])
                    ChoiceChip(
                      label: Semantics(
                        label: 'Avatar color $color',
                        child: Icon(
                          Icons.circle,
                          color: Color(
                            int.parse(color.replaceFirst('#', 'FF'), radix: 16),
                          ),
                        ),
                      ),
                      selected: _color == color,
                      onSelected: _busy
                          ? null
                          : (_) => setState(() => _color = color),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              maxLength: widget.record is SpendingCategory ? 40 : 80,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a name.' : null,
            ),
            if (_person != null)
              TextFormField(
                controller: _relationship,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Relationship (optional)',
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Archived'),
              subtitle: const Text(
                'Hide from new entries. Balances, open debts and history stay.',
              ),
              value: _archived,
              onChanged: _busy ? null : (v) => setState(() => _archived = v),
            ),
          ],
        ),
      ),
      if (_error != null) _ErrorText(_error!),
      SaveButton(busy: _busy, label: 'Save changes', onPressed: _save),
    ],
  );
}

Future<void> recategorizeForm(
  BuildContext context,
  FinanceController controller,
  LedgerEntry entry,
) async {
  final category = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(24),
      children: [
        Text('Correct category', style: Theme.of(context).textTheme.titleLarge),
        const Text(
          'Updates the original month. The original category stays in history.',
        ),
        for (final c in controller.state.categories.values.where(
          (c) => !c.archived,
        ))
          ListTile(
            title: Text(c.name),
            onTap: () => Navigator.pop(context, c.id),
          ),
      ],
    ),
  );
  if (category == null) return;
  try {
    await controller.recategorize(entry.id, category);
  } catch (e) {
    if (context.mounted) showFailure(context, e);
  }
}

Future<void> profileForm(BuildContext context, FinanceController controller) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _ProfileForm(controller),
    );

class _ProfileForm extends StatefulWidget {
  const _ProfileForm(this.controller);
  final FinanceController controller;
  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  late final _name = TextEditingController(text: widget.controller.profileName);
  late String _color = widget.controller.profileColor;
  late String? _photo = widget.controller.profilePhoto;
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: 'Your profile',
    dirty: () => true,
    busy: _busy,
    children: [
      Center(
        child: PersonAvatar(
          Person(
            id: 'profile',
            name: _name.text.trim().isEmpty ? 'You' : _name.text,
            avatarColorHex: _color,
            avatarSeed: 0,
            photoPath: _photo,
          ),
          size: 80,
        ),
      ),
      Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    try {
                      final photo = await _pickPrivatePhoto();
                      if (mounted && photo != null) {
                        setState(() => _photo = photo);
                      }
                    } catch (_) {
                      if (mounted) {
                        setState(
                          () => _error = 'Choose an image under 3 MB, or keep your avatar.',
                        );
                      }
                    }
                  },
            child: const Text('Choose photo'),
          ),
          if (_photo != null)
            TextButton(
              onPressed: _busy ? null : () => setState(() => _photo = null),
              child: const Text('Remove photo'),
            ),
        ],
      ),
      Wrap(
        spacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final color in [
            '#A798FF',
            '#69D8BD',
            '#FFB66F',
            '#EFA5CE',
            '#8AC7F8',
          ])
            ChoiceChip(
              label: Semantics(
                label: 'Avatar color $color',
                child: Icon(
                  Icons.circle,
                  color: Color(
                    int.parse(color.replaceFirst('#', 'FF'), radix: 16),
                  ),
                ),
              ),
              selected: color == _color,
              onSelected: _busy ? null : (_) => setState(() => _color = color),
            ),
        ],
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _name,
        maxLength: 80,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Display name (optional)'),
      ),
      const Text(
        'Profile and photos stay private to your account when sync is connected. Encrypted backups include selected photos.',
      ),
      if (_error != null) _ErrorText(_error!),
      const SizedBox(height: 16),
      SaveButton(
        busy: _busy,
        label: 'Save profile',
        onPressed: () async {
          setState(() {
            _busy = true;
            _error = null;
          });
          try {
            await widget.controller.setProfile(
              name: _name.text,
              color: _color,
              photo: _photo,
            );
            if (context.mounted) Navigator.pop(context);
          } catch (e) {
            if (mounted) setState(() => _error = _message(e));
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        },
      ),
    ],
  );
}

Future<String?> _pickPrivatePhoto() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;
  const limit = 3 * 1024 * 1024;
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in file.readAsByteStream()) {
    if (bytes.length + chunk.length > limit) {
      throw StateError('Choose an image under 3 MB.');
    }
    bytes.add(chunk);
  }
  if (bytes.isEmpty) throw StateError('Choose an image.');
  final codec = await ui.instantiateImageCodec(
    bytes.takeBytes(),
    targetWidth: 120,
    targetHeight: 120,
    allowUpscaling: false,
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw StateError('Photo could not open.');
      return 'data:image;base64,${base64Encode(png.buffer.asUint8List())}';
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
