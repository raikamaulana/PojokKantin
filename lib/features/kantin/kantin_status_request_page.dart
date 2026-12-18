import 'package:flutter/material.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/kantin_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/kantin_management_service.dart';
import '../../core/models/kantin_model.dart';
import '../../core/models/kantin_registration_status.dart';
import '../../core/theme.dart';
import '../../shared/app_header.dart';
import '../../shared/app_background.dart';
import '../../shared/customer_service_banner.dart';

class KantinStatusRequestPage extends StatefulWidget {
  const KantinStatusRequestPage({super.key, this.admin = false});
  final bool admin;
  @override
  State<KantinStatusRequestPage> createState() =>
      _KantinStatusRequestPageState();
}

class _KantinStatusRequestPageState extends State<KantinStatusRequestPage> {
  final _owner = AuthService.currentUser?.id;
  final _reason = TextEditingController();
  final _note = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  List<KantinModel> _kantins = [];
  Map<String, dynamic>? _profile;
  String? _selected;
  String? _type;
  bool _busy = false, _loading = true, _initialized = false;
  String? _error;
  bool get _same =>
      mounted && _owner != null && AuthService.currentUser?.id == _owner;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final arg = ModalRoute.of(context)?.settings.arguments;
      if (arg is String) {
        _selected = arg;
      }
      _load();
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    _note.dispose();
    super.dispose();
  }

  String _label(String type) => switch (type) {
    'suspend' => 'Nonaktif sementara',
    'reactivate' => 'Aktifkan kembali',
    'archive' => 'Berhenti beroperasi permanen',
    _ => type,
  };
  String _status(String status) => switch (status) {
    'pending' => 'Menunggu persetujuan',
    'approved' => 'Disetujui',
    'rejected' => 'Ditolak',
    'cancelled' => 'Ditutup',
    _ => status,
  };
  Future<void> _load() async {
    if (!_same) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final profile = await AuthService.getCurrentProfile();
      if (!_same ||
          profile['id'] != _owner ||
          (widget.admin
              ? profile['role'] != 'admin'
              : profile['role'] == 'admin')) {
        throw StateError('Akses tidak sesuai.');
      }
      final kantins = widget.admin
          ? await KantinService.getAdminKantins()
          : await KantinService.getMyKantins();
      if (!_same) {
        return;
      }
      final client = SupabaseService.client;
      final query = client.from('kantin_status_requests').select();
      final result = widget.admin
          ? await query.order('created_at', ascending: false).limit(100)
          : await query
                .eq('requested_by', _owner!)
                .order('created_at', ascending: false)
                .limit(100);
      // Fetch a referenced older request independently of the list limit.
      final rows = result.map((r) => Map<String, dynamic>.from(r)).toList();
      if (_selected != null && !rows.any((r) => r['id'] == _selected)) {
        final old = await client
            .from('kantin_status_requests')
            .select()
            .eq('id', _selected!)
            .maybeSingle();
        if (old != null) {
          rows.insert(0, Map<String, dynamic>.from(old));
        }
      }
      if (!_same) {
        return;
      }
      setState(() {
        _profile = profile;
        _kantins = kantins;
        _rows = rows;
      });
    } catch (_) {
      if (_same) {
        setState(() {
          _error = 'Gagal memuat permintaan. Coba lagi.';
          _rows = [];
          _kantins = [];
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  KantinModel? _kantin(String id) {
    for (final k in _kantins) {
      if (k.id == id) {
        return k;
      }
    }
    return null;
  }

  Future<void> _act(
    String rpc,
    Map<String, dynamic> params, {
    bool submit = false,
  }) async {
    if (_busy || !_same) {
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await SupabaseService.client.rpc(rpc, params: params);
      if (!_same) {
        return;
      }
      if (submit) {
        _selected = result as String;
        _reason.clear();
        _type = null;
      }
      KantinManagementService.revision.value++;
      await _load();
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              submit
                  ? 'Permintaan berhasil dikirim. Wajib hubungi CS.'
                  : 'Perubahan berhasil disimpan.',
            ),
          ),
        );
      }
    } catch (_) {
      if (_same) {
        await _load();
      }
      if (mounted && _same) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tindakan belum dapat dipastikan. Periksa status terbaru, verifikasi CS, pesanan aktif dan refund.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<bool> _confirm(String text) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Konfirmasi'),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      ) ==
      true;
  Future<void> _decision(Map<String, dynamic> row, bool approve) async {
    final note = approve ? '' : _note.text.trim();
    if (!approve && note.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alasan penolakan wajib diisi.')),
      );
      return;
    }
    if (await _confirm(
          approve
              ? 'Setujui perubahan status kantin?'
              : 'Tolak permintaan ini?',
        ) &&
        _same) {
      await _act('review_kantin_status_request', {
        'p_request_id': row['id'],
        'p_approved': approve,
        'p_note': note,
      });
    }
  }

  Widget _detail(Map<String, dynamic> r) {
    final k = _kantin(r['kantin_id'] as String);
    final pending = r['status'] == 'pending';
    final verified = r['cs_verified_at'] != null;
    final message =
        'Halo, Customer Service Pojok Kantin!\n\nSaya telah mengirim permintaan ${_label(r['request_type'] as String)}.\nID Permintaan: ${r['id']}\nNama pemilik: ${_profile?['nama'] ?? ''}\nNama kantin: ${k?.nama ?? '-'}\nLokasi: ${k?.lokasi ?? '-'}\nAlasan: ${r['reason']}\n\nMohon verifikasi dan tindak lanjut. Terima kasih.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          onPressed: _busy
              ? null
              : () => setState(() {
                  _selected = null;
                  _note.clear();
                }),
          icon: const Icon(Icons.arrow_back),
          label: const Text('Daftar permintaan'),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  k?.nama ?? 'Kantin',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(_label(r['request_type'] as String)),
                Text(_status(r['status'] as String)),
                const Divider(),
                SelectableText('ID: ${r['id']}'),
                Text('Alasan: ${r['reason']}'),
                Text(
                  'Verifikasi CS: ${verified ? 'Terkonfirmasi' : 'Belum dikonfirmasi'}',
                ),
                if (r['review_note'] != null)
                  Text('Catatan: ${r['review_note']}'),
              ],
            ),
          ),
        ),
        if (pending && !widget.admin) ...[
          const SizedBox(height: 16),
          const Text(
            'Kamu wajib menghubungi CS melalui WhatsApp sebelum permintaan dapat disetujui.',
          ),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => openCustomerService(context, message),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Hubungi Customer Service'),
          ),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    if (await _confirm('Batalkan permintaan ini?') && _same) {
                      await _act('cancel_kantin_status_request', {
                        'p_request_id': r['id'],
                      });
                    }
                  },
            child: const Text('Batalkan permintaan'),
          ),
        ],
        if (pending && widget.admin) ...[
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: _busy || verified
                ? null
                : () async {
                    if (await _confirm(
                          'Saya telah menerima pesan WhatsApp dan memverifikasi pemohon.',
                        ) &&
                        _same) {
                      await _act('verify_kantin_request_cs', {
                        'p_request_id': r['id'],
                      });
                    }
                  },
            child: Text(
              verified ? 'CS sudah diverifikasi' : 'Konfirmasi komunikasi CS',
            ),
          ),
          const SizedBox(height: 12),

          FilledButton(
            onPressed: _busy || !verified ? null : () => _decision(r, true),
            child: const Text('Setujui'),
          ),

          const SizedBox(height: 12),
          const Divider(color: AppTheme.divider),

          const SizedBox(height: 16),
          TextField(
            controller: _note,
            maxLength: 1000,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan penolakan',
              alignLabelWithHint: true,
            ),
          ),

          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : () => _decision(r, false),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.error,
              side: const BorderSide(color: AppTheme.error),
            ),
            child: const Text('Tolak'),
          ),
        ],
      ],
    );
  }

  Widget _list() {
    final active = _kantins
        .where(
          (k) => k.isApproved || k.status == KantinRegistrationStatus.suspended,
        )
        .toList();
    final k = active.length == 1 ? active.single : null;
    final canSubmit =
        !widget.admin &&
        _profile?['role'] == 'penjual' &&
        k != null &&
        !_rows.any((r) => r['kantin_id'] == k.id && r['status'] == 'pending');
    final types = k?.isApproved == true
        ? ['suspend', 'archive']
        : ['reactivate', 'archive'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canSubmit) ...[
          Text(
            'Ajukan perubahan status',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 20),
          DropdownButtonFormField<String>(
            value: types.contains(_type) ? _type : null,
            decoration: const InputDecoration(labelText: 'Jenis permintaan'),
            items: types
                .map((t) => DropdownMenuItem(value: t, child: Text(_label(t))))
                .toList(),
            onChanged: _busy ? null : (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: 1000,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Alasan permintaan'),
          ),
          const Text(
            'Status kantin tidak berubah sebelum persetujuan admin. Setelah submit, wajib hubungi CS.',
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    final reason = _reason.text.trim();
                    final type = _type;
                    if (type == null || reason.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Pilih jenis dan isi alasan.'),
                        ),
                      );
                      return;
                    }
                    if (await _confirm('Kirim permintaan resmi ke admin?') &&
                        _same) {
                      await _act('submit_kantin_status_request', {
                        'p_kantin_id': k.id,
                        'p_request_type': type,
                        'p_reason': reason,
                      }, submit: true);
                    }
                  },
            child: const Text('Kirim Permintaan'),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          widget.admin ? 'Permintaan perubahan status' : 'Riwayat permintaan',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (_rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Belum ada permintaan.'),
          ),
        for (final r in _rows)
          Card(
            child: ListTile(
              title: Text(_label(r['request_type'] as String)),
              subtitle: Text(
                '${_kantin(r['kantin_id'] as String)?.nama ?? 'Kantin'} • ${_status(r['status'] as String)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _busy
                  ? null
                  : () => setState(() {
                      _selected = r['id'] as String;
                      _note.clear();
                    }),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final matches = _rows.where((r) => r['id'] == _selected);

    return Scaffold(
      backgroundColor: AppTheme.background,

      appBar: AppHeader(
        title: Text(
          widget.admin ? 'Permintaan Status' : 'Layanan Administrasi',
        ),
        actions: [
          IconButton(
            onPressed: _busy || _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.hardEdge,

        children: [
          // Background tetap saat keyboard muncul.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.sizeOf(context).height,

            child: const IgnorePointer(
              child: AppBackground(
                variant: AppBackgroundVariant.abstractOverlay,
                overlayColor: AppTheme.primary,
                overlayOpacity: 0.10,
                child: SizedBox.shrink(),
              ),
            ),
          ),

          // Hanya area konten yang menyesuaikan keyboard.
          SafeArea(
            child: !_same
                ? const Center(child: Text('Sesi berubah.'))
                : _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(child: Text(_error!))
                : RefreshIndicator(
                    onRefresh: _load,

                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),

                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,

                      padding: const EdgeInsets.all(20),

                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 700),

                          child: matches.isEmpty
                              ? _list()
                              : _detail(matches.first),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
