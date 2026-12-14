// VIEW: AddReferenceScreen
// Dua cara menambah referensi:
//   1. Dari Link / DOI (default): tempel link, data artikel terisi otomatis,
//      pengguna cukup memilih BAB.
//   2. Unggah PDF: pilih berkas PDF dari perangkat, lalu isi data manual.
//      Pada mode cloud, PDF diunggah ke Cloud Storage saat disimpan.

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../models/models.dart';
import '../../services/reference_metadata_service.dart';
import '../../viewmodels/reference_viewmodel.dart';

enum _Source { link, pdf }

class AddReferenceScreen extends StatefulWidget {
  const AddReferenceScreen({super.key});

  @override
  State<AddReferenceScreen> createState() => _AddReferenceScreenState();
}

class _AddReferenceScreenState extends State<AddReferenceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  final _titleController = TextEditingController();
  final _authorsController = TextEditingController();
  final _yearController = TextEditingController();
  final _journalController = TextEditingController();
  final _doiController = TextEditingController();
  final _summaryController = TextEditingController();

  _Source _source = _Source.link;
  String? _selectedTag;
  bool _tagError = false;
  bool _editing = false; // tampilkan field data artikel di mode link
  bool _manual = false; // isi manual setelah impor gagal
  bool _hasFile = false;
  String _fileName = '';
  String? _filePath;
  bool _saving = false;

  static const _maxPdfBytes = 25 * 1024 * 1024;
  ReferenceMetadata? _meta;

  static const _tagOptions = [
    'BAB 1',
    'BAB 2',
    'BAB 3',
    'BAB 4',
    'BAB 5',
    'Metodologi',
    'Lainnya'
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ReferenceViewModel>().clearMetadata();
    });
  }

  @override
  void dispose() {
    for (final c in [
      _urlController,
      _titleController,
      _authorsController,
      _yearController,
      _journalController,
      _doiController,
      _summaryController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ====== AKSI ======

  Future<void> _fetch() async {
    FocusScope.of(context).unfocus();
    final meta = await context
        .read<ReferenceViewModel>()
        .fetchMetadata(_urlController.text);
    if (!mounted || meta == null) return;
    setState(() {
      _meta = meta;
      _manual = false;
      _titleController.text = meta.title;
      _authorsController.text = meta.authors;
      _yearController.text = meta.year?.toString() ?? '';
      _journalController.text = meta.journal ?? '';
      _doiController.text = meta.doi ?? '';
      _summaryController.text = meta.abstract ?? '';
      // Jika ada data wajib yang kosong, langsung buka form agar dilengkapi.
      _editing = meta.authors.isEmpty || meta.year == null;
    });
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) return;
    _urlController.text = text;
    _fetch();
  }

  void _resetLink() {
    context.read<ReferenceViewModel>().clearMetadata();
    setState(() {
      _meta = null;
      _manual = false;
      _editing = false;
      for (final c in [
        _titleController,
        _authorsController,
        _yearController,
        _journalController,
        _doiController,
        _summaryController
      ]) {
        c.clear();
      }
    });
  }

  Future<void> _pickPdf() async {
    final List<PlatformFile> files;
    try {
      files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka pemilih file.')),
      );
      return;
    }
    if (!mounted || files.isEmpty) return;
    final file = files.first;
    final size = await file.length();
    if (!mounted) return;
    if (size != null && size > _maxPdfBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ukuran file melebihi 25 MB'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    setState(() {
      _hasFile = true;
      _fileName = file.name;
      _filePath = file.path;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final isLink = _source == _Source.link;
    if (isLink && _meta == null && !_manual) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Tempel link lalu ketuk "Ambil Data Otomatis" dulu, ya')),
      );
      return;
    }
    if (!isLink && !_hasFile) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan unggah file PDF terlebih dahulu'),
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    final formOk = _formKey.currentState!.validate();
    setState(() => _tagError = _selectedTag == null);
    if (!formOk) {
      setState(() => _editing = true);
      return;
    }
    if (_selectedTag == null) return;

    String? opt(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final ref = ReferenceItem(
      id: const Uuid().v4(),
      title: _titleController.text.trim(),
      authors: _authorsController.text.trim(),
      year: int.tryParse(_yearController.text) ?? DateTime.now().year,
      tag: _selectedTag!,
      fileName: isLink ? '' : _fileName,
      summary: _summaryController.text.trim(),
      journal: opt(_journalController),
      doi: opt(_doiController),
      volume: isLink ? _meta?.volume : null,
      issue: isLink ? _meta?.issue : null,
      pages: isLink ? _meta?.pages : null,
      url: isLink ? (_meta?.url ?? opt(_urlController)) : null,
    );
    final vm = context.read<ReferenceViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    vm.addReference(ref);
    var pdfOk = true;
    if (!isLink && _filePath != null) {
      setState(() => _saving = true);
      pdfOk = await vm.attachPdf(ref.id, fileName: _fileName, path: _filePath!);
      if (!mounted) return;
      setState(() => _saving = false);
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(pdfOk
            ? 'Referensi tersimpan di ${ref.tag}! 📚'
            : 'Referensi tersimpan, tetapi PDF gagal diunggah. Coba lagi nanti.'),
        backgroundColor: pdfOk ? AppColors.success : AppColors.warning,
      ),
    );
    context.pop();
  }

  // ====== UI ======

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ReferenceViewModel>();
    final isLink = _source == _Source.link;
    final showDetails = !isLink || _meta != null || _manual;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tambah Referensi'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              SegmentedButton<_Source>(
                segments: const [
                  ButtonSegment(
                    value: _Source.link,
                    icon: Icon(Icons.link_rounded, size: 18),
                    label: Text('Dari Link / DOI'),
                  ),
                  ButtonSegment(
                    value: _Source.pdf,
                    icon: Icon(Icons.upload_file_rounded, size: 18),
                    label: Text('Unggah PDF'),
                  ),
                ],
                selected: {_source},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.primary,
                  selectedForegroundColor: Colors.white,
                  foregroundColor: AppColors.textSecondary,
                  side: BorderSide(color: AppColors.divider),
                  textStyle: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 13),
                ),
                onSelectionChanged: (s) => setState(() {
                  _source = s.first;
                  if (_source == _Source.pdf && _yearController.text.isEmpty) {
                    _yearController.text = DateTime.now().year.toString();
                  }
                }),
              ),
              const SizedBox(height: 20),
              if (isLink) ...[
                if (_meta == null && !_manual)
                  _buildLinkInput(vm)
                else
                  _buildMetaPreview(),
              ] else ...[
                if (_hasFile)
                  _buildFileUploadedCard()
                else
                  _buildUploadPrompt(),
              ],
              if (showDetails) ...[
                const SizedBox(height: 16),
                Visibility(
                  visible: !isLink || _editing || _manual,
                  maintainState: true,
                  child: _buildFields(isLink),
                ),
                const SizedBox(height: 8),
                _buildTagPicker(),
                const SizedBox(height: 20),
                _Label(isLink
                    ? 'Catatan / Ringkasan (opsional)'
                    : 'Ringkasan / Anotasi (opsional)'),
                TextFormField(
                  controller: _summaryController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText:
                        'Tulis poin-poin penting yang ingin kamu ingat...',
                    helperText: isLink && (_meta?.abstract?.isNotEmpty ?? false)
                        ? 'Terisi dari abstrak. Boleh diganti catatanmu sendiri.'
                        : null,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.save_rounded, color: Colors.white),
                  label: Text(_saving
                      ? 'Mengunggah PDF...'
                      : _selectedTag == null
                          ? 'Simpan Referensi'
                          : 'Simpan ke $_selectedTag'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLinkInput(ReferenceViewModel vm) {
    final loading = vm.isFetchingMetadata;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.25), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.link_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tempel link artikel',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text(
                          'Judul, penulis, tahun, jurnal & DOI terisi otomatis.',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.go,
                autocorrect: false,
                onSubmitted: (_) => _fetch(),
                decoration: InputDecoration(
                  hintText: 'https://doi.org/10.xxxx/... atau link jurnal',
                  prefixIcon: const Icon(Icons.public_rounded, size: 20),
                  suffixIcon: IconButton(
                    tooltip: 'Tempel',
                    icon: const Icon(Icons.content_paste_rounded, size: 20),
                    onPressed: loading ? null : _paste,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: loading ? null : _fetch,
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white),
                      )
                    : const Icon(Icons.auto_awesome_rounded,
                        color: Colors.white, size: 20),
                label:
                    Text(loading ? 'Mengambil data…' : 'Ambil Data Otomatis'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  disabledBackgroundColor:
                      AppColors.primary.withValues(alpha: 0.6),
                  disabledForegroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Bisa dari doi.org, jurnal OJS/Garuda, SpringerLink, Taylor & Francis, MDPI, arXiv, dan lainnya.',
                style: TextStyle(
                    fontSize: 11, color: AppColors.textHint, height: 1.4),
              ),
            ],
          ),
        ),
        if (vm.metadataError != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: AppColors.danger, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(vm.metadataError!,
                      style: const TextStyle(fontSize: 12, height: 1.35)),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _manual = true;
                    _editing = true;
                    _yearController.text = DateTime.now().year.toString();
                  }),
                  child: const Text('Isi manual'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMetaPreview() {
    final m = _meta;
    final title = _titleController.text.isEmpty
        ? 'Isi data referensi'
        : _titleController.text;
    final chips = <String>[
      if (_journalController.text.isNotEmpty) _journalController.text,
      if (_yearController.text.isNotEmpty) _yearController.text,
      if (m?.volume != null)
        'Vol. ${m!.volume}${m.issue != null ? '(${m.issue})' : ''}',
      if (m?.pages != null) 'hlm. ${m!.pages}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
                m != null
                    ? Icons.check_circle_rounded
                    : Icons.edit_note_rounded,
                color: m != null ? AppColors.success : AppColors.warning,
                size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                m != null
                    ? 'Data ditemukan (${m.source}). Tinggal pilih BAB.'
                    : 'Isi data referensi secara manual.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color:
                      m != null ? AppColors.success : AppColors.textSecondary,
                ),
              ),
            ),
            TextButton(onPressed: _resetLink, child: const Text('Ganti link')),
          ],
        ),
        const SizedBox(height: 6),
        if (m != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        height: 1.3)),
                if (_authorsController.text.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    _authorsController.text,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textSecondary),
                  ),
                ],
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: chips
                        .map((c) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceAlt,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(c,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary)),
                            ))
                        .toList(),
                  ),
                ],
                if (_doiController.text.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.verified_outlined,
                          size: 14, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'DOI ${_doiController.text}',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const Divider(height: 22),
                InkWell(
                  onTap: () => setState(() => _editing = !_editing),
                  child: Row(
                    children: [
                      Icon(
                          _editing
                              ? Icons.expand_less_rounded
                              : Icons.edit_outlined,
                          size: 16,
                          color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                          _editing
                              ? 'Tutup editor'
                              : 'Ada yang kurang tepat? Ubah data',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildFields(bool isLink) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _Label('Judul Lengkap'),
        TextFormField(
          controller: _titleController,
          maxLines: 2,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Judul jurnal/buku/artikel',
            prefixIcon: Icon(Icons.title_rounded, size: 20),
          ),
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Judul wajib diisi';
            if (v.trim().length < 10) return 'Judul terlalu pendek';
            return null;
          },
        ),
        const SizedBox(height: 16),
        const _Label('Penulis'),
        TextFormField(
          controller: _authorsController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'mis. Smith, J., & Doe, M.',
            prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Penulis wajib diisi' : null,
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('Tahun'),
                  TextFormField(
                    controller: _yearController,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: '2024'),
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Wajib';
                      final n = int.tryParse(v);
                      if (n == null) return 'Angka';
                      if (n < 1900 || n > DateTime.now().year + 1)
                        return 'Tidak valid';
                      return null;
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Label('Jurnal / Penerbit'),
                  TextFormField(
                    controller: _journalController,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(hintText: 'opsional'),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const _Label('DOI'),
        TextFormField(
          controller: _doiController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: '10.xxxx/xxxxx (opsional)',
            prefixIcon: Icon(Icons.tag_rounded, size: 20),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _buildTagPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Masuk ke BAB berapa?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: _tagError ? AppColors.danger : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _tagError
              ? 'Pilih salah satu dulu, ya.'
              : 'Referensi akan dikelompokkan sesuai pilihan ini.',
          style: TextStyle(
              fontSize: 12,
              color: _tagError ? AppColors.danger : AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _tagOptions.map((t) {
            final active = _selectedTag == t;
            return ChoiceChip(
              label: Text(t),
              selected: active,
              showCheckmark: false,
              onSelected: (_) => setState(() {
                _selectedTag = t;
                _tagError = false;
              }),
              backgroundColor: AppColors.surface,
              selectedColor: AppColors.primary,
              side: BorderSide(
                  color: active ? AppColors.primary : AppColors.divider),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              labelStyle: TextStyle(
                color: active ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildUploadPrompt() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.25), width: 1.5),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.cloud_upload_rounded,
                color: Colors.white, size: 32),
          ),
          const SizedBox(height: 14),
          const Text('Belum ada file PDF',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          Text('Maks. 25 MB · Format PDF',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _pickPdf,
              icon: const Icon(Icons.upload_file_rounded,
                  color: Colors.white, size: 20),
              label: const Text('Pilih File PDF'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFileUploadedCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: AppColors.success.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: AppColors.successGradient,
              borderRadius: BorderRadius.circular(14),
            ),
            child:
                const Icon(Icons.check_rounded, color: Colors.white, size: 26),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('File PDF dipilih',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                const SizedBox(height: 2),
                Text(_fileName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          TextButton(onPressed: _pickPdf, child: const Text('Ganti')),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    );
  }
}
