part of 'forms.dart';

Future<void> billCategoryForm(
  BuildContext context,
  FinanceController c,
  Obligation bill,
) async {
  final selection = await showModalBottomSheet<({String? categoryId})>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Future payment category',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const Text(
          'Applies to new payments on this bill. Past payment categories stay unchanged.',
        ),
        ListTile(
          title: const Text('Uncategorized'),
          onTap: () => Navigator.pop(context, (categoryId: null)),
        ),
        for (final category in c.state.categories.values.where(
          (c) => !c.archived,
        ))
          ListTile(
            title: Text(category.name),
            onTap: () => Navigator.pop(context, (categoryId: category.id)),
          ),
      ],
    ),
  );
  if (selection == null) return;
  try {
    await c.changeBillCategory(bill, selection.categoryId);
    if (context.mounted) showSaved(context, 'Category saved');
  } catch (e) {
    if (context.mounted) showFailure(context, e);
  }
}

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
  late Object _record;
  bool _stale = false;
  late final TextEditingController _name;
  late final TextEditingController _relationship;
  late bool _archived;
  late String _color;
  late int _avatarSeed;
  String? _photo;
  bool _busy = false;
  String? _error;
  Person? get _person => _record is Person ? _record as Person : null;
  @override
  void initState() {
    super.initState();
    _record = widget.record;
    final r = _record;
    _name = TextEditingController(
      text: switch (r) {
        Person p => p.name,
        Account a => a.name,
        SpendingCategory c => c.name,
        _ => throw ArgumentError('Unsupported editable record'),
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
    _avatarSeed = _person?.avatarSeed ?? 0;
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

  bool get _dirty => switch (_record) {
    Person p =>
      _name.text.trim() != p.name ||
          _relationship.text.trim() != p.relationship ||
          _archived != p.archived ||
          _color != p.avatarColorHex ||
          _avatarSeed != p.avatarSeed ||
          _photo != p.photoPath,
    Account a => _name.text.trim() != a.name || _archived != a.archived,
    SpendingCategory c =>
      _name.text.trim() != c.name || _archived != c.archived,
    _ => false,
  };

  Future<void> _reloadLatest() async {
    if (!await confirmReloadDraft(context) || !mounted) return;
    final latest = switch (_record) {
      Person p => widget.controller.state.people[p.id],
      Account a => widget.controller.state.accounts[a.id],
      SpendingCategory c => widget.controller.state.categories[c.id],
      _ => null,
    };
    if (latest == null) {
      setState(
        () => _error = 'This record is no longer available. Close this form and check Sync & review.',
      );
      return;
    }
    setState(() {
      _record = latest;
      _name.text = switch (latest) {
        Person p => p.name,
        Account a => a.name,
        SpendingCategory c => c.name,
        _ => '',
      };
      _relationship.text = latest is Person ? latest.relationship : '';
      _archived = switch (latest) {
        Person p => p.archived,
        Account a => a.archived,
        SpendingCategory c => c.archived,
        _ => false,
      };
      if (latest is Person) {
        _color = latest.avatarColorHex;
        _avatarSeed = latest.avatarSeed;
        _photo = latest.photoPath;
      }
      _stale = false;
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = _record;
      if (r is Account) {
        await widget.controller.editAccount(
          r.id,
          _name.text,
          _archived,
          expectedRevision: r.revision,
        );
      }
      if (r is Person) {
        await widget.controller.editPerson(
          r.copyWith(
            name: _name.text,
            relationship: _relationship.text,
            avatarColorHex: _color,
            avatarSeed: _avatarSeed,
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
        showSaved(context, 'Changes saved');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _message(e);
          _stale = e is DomainValidationException && e.code == 'stale_edit';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: _person != null
        ? 'Edit person'
        : _record is Account
        ? 'Edit account'
        : 'Edit category',
    dirty: () => _dirty,
    busy: _busy,
    children: [
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_person != null) ...[
              AvatarEditor(
                seed: _avatarSeed,
                color: _color,
                photo: _photo,
                busy: _busy,
                onAvatar: (value) => setState(() {
                  _avatarSeed = value;
                  _photo = null;
                }),
                onColor: (value) => setState(() => _color = value),
                onRemove: () => setState(() => _photo = null),
                onPhoto: _pickPhoto,
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              maxLength: _record is SpendingCategory ? 40 : 80,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a name.' : null,
            ),
            if (_person != null)
              TextFormField(
                controller: _relationship,
                onChanged: (_) => setState(() {}),
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Relationship (optional)',
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Archived'),
              subtitle: Text(switch (_record) {
                SpendingCategory _ => 'Hide from new entries. Past spending and budget history stay.',
                Account _ =>
                  'Hide from new entries. Its balance and history stay.',
                _ => 'Hide from new entries. Open debts and history stay.',
              }),
              value: _archived,
              onChanged: _busy ? null : (v) => setState(() => _archived = v),
            ),
          ],
        ),
      ),
      if (_error != null) _ErrorText(_error!),
      if (_stale)
        OutlinedButton(
          onPressed: _busy ? null : _reloadLatest,
          child: const Text('Review latest details'),
        ),
      SaveButton(
        busy: _busy,
        enabled: _dirty,
        label: 'Save changes',
        onPressed: _save,
      ),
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
  late final TextEditingController _name;
  late String _color;
  late int _avatarSeed;
  String? _photo;
  late int _revision;
  late String _originalName;
  late String _originalColor;
  late int _originalAvatarSeed;
  String? _originalPhoto;
  bool _busy = false;
  bool _stale = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    _loadCurrent();
  }

  void _loadCurrent() {
    final c = widget.controller;
    _revision = c.state.profile['revision'] as int? ?? 0;
    _name.text = _originalName = c.profileName;
    _color = _originalColor = c.profileColor;
    _avatarSeed = _originalAvatarSeed = c.profileAvatarSeed;
    _photo = _originalPhoto = c.profilePhoto;
    _stale = false;
    _error = null;
  }

  bool get _dirty =>
      _name.text.trim() != _originalName ||
      _color != _originalColor ||
      _avatarSeed != _originalAvatarSeed ||
      _photo != _originalPhoto;

  Future<void> _reloadLatest() async {
    if (!await confirmReloadDraft(context) || !mounted) return;
    setState(_loadCurrent);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: 'Your profile',
    dirty: () => _dirty,
    busy: _busy,
    children: [
      AvatarEditor(
        seed: _avatarSeed,
        color: _color,
        photo: _photo,
        busy: _busy,
        onAvatar: (value) => setState(() {
          _avatarSeed = value;
          _photo = null;
        }),
        onColor: (value) => setState(() => _color = value),
        onRemove: () => setState(() => _photo = null),
        onPhoto: () async {
          try {
            final value = await _pickPrivatePhoto();
            if (mounted && value != null) setState(() => _photo = value);
          } catch (_) {
            if (mounted) {
              setState(
                () =>
                    _error = 'Choose an image under 3 MB, or keep your avatar.',
              );
            }
          }
        },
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
      if (_stale)
        OutlinedButton(
          onPressed: _busy ? null : _reloadLatest,
          child: const Text('Review latest details'),
        ),
      const SizedBox(height: 16),
      SaveButton(
        busy: _busy,
        enabled: _dirty,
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
              avatarSeed: _avatarSeed,
              expectedRevision: _revision,
            );
            if (context.mounted) {
              showSaved(context, 'Profile saved');
              Navigator.pop(context);
            }
          } catch (e) {
            if (mounted) {
              setState(() {
                _error = _message(e);
                _stale =
                    e is DomainValidationException && e.code == 'stale_edit';
              });
            }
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
