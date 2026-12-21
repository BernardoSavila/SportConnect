import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/event.dart';
import '../models/ranking_entry.dart';
import '../models/athlete_profile.dart';
import '../models/attendance_stats.dart';
import '../models/career_stats.dart';
import '../models/user.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/avatar_edit.dart';
import '../widgets/shimmer_loader.dart';
import '../widgets/user_avatar.dart';
import 'login_screen.dart';
import 'polls_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<List<RankingEntry>> _future;
  late Future<AthleteProfile?> _selfProfileFuture;
  late Future<AttendanceStats?> _attendanceFuture;
  late Future<CareerStats?> _careerFuture;
  late Future<_NextUp> _nextUpFuture;
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final app = context.read<AppState>();
    final teamId = app.currentUser?.teamId ?? 1;
    final userId = app.currentUser?.id ?? 0;
    _future = app.api.getRanking(teamId);
    _selfProfileFuture = app.api.getAthleteProfile(userId);
    _attendanceFuture = app.api.getAttendanceStats(userId);
    _careerFuture = app.api.getCareerStats(userId);
    _nextUpFuture = _loadNextUp(app, teamId, userId);
  }

  Future<_NextUp> _loadNextUp(AppState app, int teamId, int userId) async {
    final events = await app.api.getEvents(teamId);
    final now = DateTime.now();
    final upcoming = events.where((e) => e.startTime.isAfter(now)).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final next = upcoming.isEmpty ? null : upcoming.first;

    String? status;
    if (next != null) {
      final roster = await app.api.getEventRoster(next.id);
      final mine = roster.where((r) => r.userId == userId).toList();
      status = mine.isEmpty ? 'pending' : mine.first.status;
    }

    final polls = await app.api.getPolls(teamId);
    final openPolls = polls.where((p) => p.myVote == null).length;
    return _NextUp(event: next, status: status, openPolls: openPolls);
  }

  Future<void> _confirmNext(int eventId, String status) async {
    final app = context.read<AppState>();
    final waitlisted = await app.api.confirmAttendance(eventId, status);
    if (!mounted) return;
    setState(_load);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(waitlisted
            ? 'O evento está cheio — ficaste em lista de espera.'
            : status == 'present'
                ? 'Presença confirmada!'
                : 'Ausência registada.'),
      ),
    );
  }

  String _fmtWhen(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  String _statusLabel(String? status) {
    switch (status) {
      case 'present':
        return 'Vais estar presente';
      case 'absent':
        return 'Não vais estar presente';
      case 'waitlist':
        return 'Estás em lista de espera';
      default:
        return 'Ainda não confirmaste a presença';
    }
  }

  /// Mensagem sobre a posição no ranking: quantos pontos faltam para o lugar acima.
  String? _rankingHint(List<RankingEntry> ranking, int myIndex) {
    if (myIndex < 0) return null;
    if (myIndex == 0) return ranking.length > 1 ? 'Estás em 1.º lugar. Mantém a liderança!' : null;
    final diff = ranking[myIndex - 1].totalPoints - ranking[myIndex].totalPoints;
    if (diff <= 0) return 'Estás empatado(a) com o ${myIndex}.º lugar.';
    return 'Estás em ${myIndex + 1}.º lugar — faltam $diff pts para o ${myIndex}.º.';
  }

  Widget _nextUpCard() {
    return FutureBuilder<_NextUp>(
      future: _nextUpFuture,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const SizedBox(height: 90, child: Center(child: CircularProgressIndicator()));
        }
        final data = snap.data!;
        final e = data.event;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18), boxShadow: AppShadows.soft),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.openPolls > 0) ...[
                InkWell(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PollsScreen())),
                  child: Row(
                    children: [
                      const Icon(Icons.poll_outlined, color: AppColors.amber, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tens ${data.openPolls} ${data.openPolls == 1 ? 'sondagem' : 'sondagens'} por responder',
                          style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark, fontSize: 13.5),
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.textMuted),
                    ],
                  ),
                ),
                const Divider(height: 22),
              ],
              if (e == null)
                const Text('Sem treinos ou jogos agendados.', style: TextStyle(color: AppColors.textMuted))
              else ...[
                const Text('PRÓXIMO', style: TextStyle(color: AppColors.textMuted, fontSize: 10, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.textDark)),
                Text(_fmtWhen(e.startTime), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _rsvpButton('Vou', 'present', AppColors.mint, e.id, data.status)),
                    const SizedBox(width: 10),
                    Expanded(child: _rsvpButton('Não vou', 'absent', AppColors.coral, e.id, data.status)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(_statusLabel(data.status), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _rsvpButton(String label, String status, Color color, int eventId, String? current) {
    final selected = current == status;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: selected ? color.withOpacity(0.15) : null,
        side: BorderSide(color: color),
      ),
      onPressed: () => _confirmNext(eventId, status),
      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    );
  }

  /// Metas que se ganham com presenças, golos, assistências, jogos e pontos.
  Widget _goalsSection() {
    return FutureBuilder<CareerStats?>(
      future: _careerFuture,
      builder: (context, careerSnap) => FutureBuilder<AttendanceStats?>(
        future: _attendanceFuture,
        builder: (context, attSnap) => FutureBuilder<List<RankingEntry>>(
          future: _future,
          builder: (context, rankSnap) {
            if (!careerSnap.hasData || !attSnap.hasData || !rankSnap.hasData) {
              return const SizedBox(height: 60, child: Center(child: CircularProgressIndicator()));
            }
            final career = careerSnap.data;
            final att = attSnap.data;
            final userId = context.read<AppState>().currentUser?.id;
            final points = rankSnap.data!
                .firstWhere((r) => r.userId == userId, orElse: () => RankingEntry(userId: 0, name: '', totalPoints: 0))
                .totalPoints;
            final goals = <(String, int, int, IconData)>[
              ('Presenças', att?.present ?? 0, 10, Icons.event_available_outlined),
              ('Golos', career?.goals ?? 0, 5, Icons.sports_soccer),
              ('Assistências', career?.assists ?? 0, 5, Icons.handshake_outlined),
              ('Jogos', career?.games ?? 0, 10, Icons.sports),
              ('Pontos', points, 100, Icons.bolt),
            ];
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Próximas metas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.textDark)),
                  const SizedBox(height: 4),
                  const Text('Cada meta desbloqueia uma conquista.', style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                  const SizedBox(height: 12),
                  for (final g in goals) _goalRow(g.$1, g.$2, g.$3, g.$4),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _goalRow(String label, int value, int target, IconData icon) {
    final done = value >= target;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: done ? AppColors.mint : AppColors.textMuted),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textDark))),
              Text(done ? 'Conquistada' : '$value/$target',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: done ? AppColors.mint : AppColors.textMuted)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (value / target).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.background,
              valueColor: AlwaysStoppedAnimation(done ? AppColors.mint : AppColors.primaryBlue),
            ),
          ),
        ],
      ),
    );
  }

  /// Mostra à pessoa o que a equipa vê dela (nome, posição e número).
  Widget _teamViewCard(AppUser? user) {
    final details = [
      'Atleta',
      if (user?.position?.isNotEmpty == true) user!.position!,
      if (user?.jerseyNumber != null) '#${user!.jerseyNumber}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.visibility_outlined, color: AppColors.primaryBlue, size: 18),
              SizedBox(width: 8),
              Text('Como a equipa te vê', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              UserAvatar(name: user?.name ?? '?', avatarUrl: user?.avatarUrl, size: 48, gradient: AppColors.cardAccentGradient),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.textDark)),
                    Text(details, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Treinadores e colegas veem estes dados. Para os mudar, usa "Editar dados pessoais" abaixo.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh() async {
    setState(_load);
    await _future;
  }

  Future<void> _editEmergencyContact(AthleteProfile? current) async {
    final guardianNameCtrl = TextEditingController(text: current?.guardianName ?? '');
    final guardianPhoneCtrl = TextEditingController(text: current?.guardianPhone ?? '');
    final emergencyNameCtrl = TextEditingController(text: current?.emergencyContactName ?? '');
    final emergencyPhoneCtrl = TextEditingController(text: current?.emergencyContactPhone ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contactos de emergência'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: guardianNameCtrl,
                decoration: const InputDecoration(labelText: 'Nome do encarregado de educação'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: guardianPhoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefone do encarregado'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emergencyNameCtrl,
                decoration: const InputDecoration(labelText: 'Contacto de emergência'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emergencyPhoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefone de emergência'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );

    if (saved != true || !mounted) return;
    final ok = await context.read<AppState>().api.updateEmergencyContact(
          guardianName: guardianNameCtrl.text.trim(),
          guardianPhone: guardianPhoneCtrl.text.trim(),
          emergencyContactName: emergencyNameCtrl.text.trim(),
          emergencyContactPhone: emergencyPhoneCtrl.text.trim(),
        );
    if (!mounted) return;
    setState(() {
      final app = context.read<AppState>();
      _selfProfileFuture = app.api.getAthleteProfile(app.currentUser?.id ?? 0);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.mint : AppColors.coral,
        content: Text(ok ? 'Contactos atualizados!' : 'Não foi possível guardar.'),
      ),
    );
  }

  Future<void> _editProfile(AppUser? user) async {
    final nameCtrl = TextEditingController(text: user?.name ?? '');
    final positionCtrl = TextEditingController(text: user?.position ?? '');
    final jerseyCtrl = TextEditingController(text: user?.jerseyNumber?.toString() ?? '');

    Uint8List? pickedBytes;
    String? pickedName;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Editar perfil'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AvatarEditField(
                  name: user?.name ?? '',
                  avatarUrl: user?.avatarUrl,
                  pickedBytes: pickedBytes,
                  onPick: () async {
                    final photo = await pickProfilePhoto();
                    if (photo == null) return;
                    setDialogState(() {
                      pickedBytes = photo.bytes;
                      pickedName = photo.name;
                    });
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nome')),
                const SizedBox(height: 10),
                TextField(
                  controller: positionCtrl,
                  decoration: const InputDecoration(labelText: 'Posição em campo', hintText: 'ex: Avançado, Guarda-redes...'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: jerseyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Número de camisola', hintText: 'ex: 10'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    final name = nameCtrl.text.trim();
    final position = positionCtrl.text.trim();
    final jerseyText = jerseyCtrl.text.trim();
    final jerseyNumber = jerseyText.isEmpty ? null : int.tryParse(jerseyText);

    final app = context.read<AppState>();
    final photoBytes = pickedBytes;
    String? error;
    if (photoBytes != null) {
      final ok = await app.updateAvatar(photoBytes, pickedName ?? 'foto.jpg');
      if (!ok) error = 'Não foi possível atualizar a foto.';
    }
    error ??= await app.updateProfile(
          name: name.isEmpty ? null : name,
          position: position.isEmpty ? null : position,
          jerseyNumber: jerseyNumber,
          clearPosition: position.isEmpty,
          clearJerseyNumber: jerseyText.isEmpty,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error == null ? AppColors.mint : AppColors.coral,
        content: Text(error ?? 'Perfil atualizado!'),
      ),
    );
  }

  Future<void> _changePassword() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? localError;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Mudar password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password atual'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Nova password', hintText: 'mín. 8 caracteres'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirmar nova password'),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 10),
                  Text(localError!, style: const TextStyle(color: AppColors.coral, fontSize: 12.5)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16)),
              onPressed: () {
                if (newCtrl.text.length < 8) {
                  setDialogState(() => localError = 'A nova password deve ter pelo menos 8 caracteres.');
                  return;
                }
                if (newCtrl.text != confirmCtrl.text) {
                  setDialogState(() => localError = 'As passwords não coincidem.');
                  return;
                }
                Navigator.of(context).pop(true);
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (result != true || !mounted) return;
    final error = await context.read<AppState>().api.changePassword(
          currentPassword: currentCtrl.text,
          newPassword: newCtrl.text,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error == null ? AppColors.mint : AppColors.coral,
        content: Text(error ?? 'Password atualizada com sucesso!'),
      ),
    );
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery, maxWidth: 800, imageQuality: 85);
    if (img == null) return;

    setState(() => _uploadingAvatar = true);
    final bytes = await img.readAsBytes();
    final ok = await context.read<AppState>().updateAvatar(bytes, img.name);
    if (!mounted) return;
    setState(() => _uploadingAvatar = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ok ? AppColors.mint : AppColors.coral,
        content: Text(ok ? 'Foto de perfil atualizada!' : 'Não foi possível atualizar a foto.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.currentUser;

    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            title: user?.name ?? 'Perfil',
            subtitle: [
              user?.role == 'coach' ? 'Treinador' : 'Atleta',
              if (user?.position?.isNotEmpty == true) user!.position!,
              if (user?.jerseyNumber != null) '#${user!.jerseyNumber}',
            ].join(' · '),
            height: 175,
            watermarkIcon: Icons.emoji_events_rounded,
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.white),
                tooltip: 'Editar perfil',
                onPressed: () => _editProfile(user),
              ),
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.white),
                onPressed: () async {
                  await app.logout();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                },
              ),
            ],
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                children: [
                _nextUpCard(),
                const SizedBox(height: 18),
                Row(
                  children: [
                    GestureDetector(
                      onTap: _uploadingAvatar ? null : _pickAvatar,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 8),
                            child: UserAvatar(
                              name: user?.name ?? '?',
                              avatarUrl: user?.avatarUrl,
                              size: 64,
                              gradient: AppColors.cardAccentGradient,
                            ),
                          ),
                          if (_uploadingAvatar)
                            Positioned.fill(
                              top: 8,
                              child: Container(
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black38),
                                alignment: Alignment.center,
                                child: const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                ),
                              ),
                            )
                          else
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryBlue,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: AppColors.background, width: 2),
                                ),
                                child: const Icon(Icons.camera_alt_rounded, size: 12, color: AppColors.background),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FutureBuilder<List<RankingEntry>>(
                        future: _future,
                        builder: (context, snapshot) {
                          final entry = snapshot.data?.firstWhere(
                            (r) => r.userId == user?.id,
                            orElse: () => RankingEntry(userId: 0, name: '', totalPoints: 0),
                          );
                          final position = (snapshot.data?.indexWhere((r) => r.userId == user?.id) ?? -1) + 1;
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<int>(
                                tween: IntTween(begin: 0, end: entry?.totalPoints ?? 0),
                                duration: const Duration(milliseconds: 900),
                                curve: Curves.easeOutCubic,
                                builder: (context, value, child) => Text('$value', style: AppTextStyles.bigStat(size: 42)),
                              ),
                              const SizedBox(width: 6),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text('pts',
                                    style: TextStyle(color: AppColors.textMuted, fontWeight: FontWeight.w700, fontSize: 13)),
                              ),
                              const SizedBox(width: 12),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _statBadge(position > 0 ? '${position}º' : '—', 'posição', AppColors.cyan),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Row(
                  children: const [
                    Icon(Icons.emoji_events_rounded, color: AppColors.amber, size: 20),
                    SizedBox(width: 8),
                    Text('Ranking da equipa', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<RankingEntry>>(
                  future: _future,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return const ShimmerList(count: 3, showAvatar: false);
                    }
                    final ranking = snapshot.data!;
                    final myIndex = ranking.indexWhere((r) => r.userId == user?.id);
                    final hint = _rankingHint(ranking, myIndex);
                    return Column(
                      children: [
                        if (hint != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(hint, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                          ),
                        ...ranking.asMap().entries.map((entry) {
                        final i = entry.key;
                        final r = entry.value;
                        final isMe = r.userId == user?.id;
                        final medalColor = i == 0
                            ? AppColors.amber
                            : i == 1
                                ? const Color(0xFFB0B8C1)
                                : i == 2
                                    ? const Color(0xFFCD7F32)
                                    : AppColors.textMuted;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isMe ? AppColors.primaryBlue.withOpacity(0.1) : AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: isMe ? Border.all(color: AppColors.primaryBlue.withOpacity(0.25)) : null,
                            boxShadow: isMe ? [] : AppShadows.soft,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: medalColor.withOpacity(0.15)),
                                alignment: Alignment.center,
                                child: Text('${i + 1}º',
                                    style: TextStyle(color: medalColor, fontWeight: FontWeight.w800, fontSize: 12)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(r.name,
                                    style: TextStyle(
                                        fontWeight: isMe ? FontWeight.w800 : FontWeight.w600,
                                        color: AppColors.textDark)),
                              ),
                              Text('${r.totalPoints} pts',
                                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textDark)),
                            ],
                          ),
                        );
                        }),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  children: const [
                    Icon(Icons.contact_emergency_outlined, color: AppColors.coral, size: 20),
                    SizedBox(width: 8),
                    Text('Contactos de emergência', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('Só tu, o treinador e o admin podem ver estes contactos.',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11.5)),
                const SizedBox(height: 12),
                FutureBuilder<AthleteProfile?>(
                  future: _selfProfileFuture,
                  builder: (context, snap) {
                    final profile = snap.data;
                    final hasContact = profile?.guardianName?.isNotEmpty == true || profile?.emergencyContactName?.isNotEmpty == true;
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasContact) ...[
                            if (profile!.guardianName?.isNotEmpty == true)
                              _contactRow(Icons.family_restroom, 'Encarregado de educação', profile.guardianName!, profile.guardianPhone),
                            if (profile.emergencyContactName?.isNotEmpty == true) ...[
                              const SizedBox(height: 10),
                              _contactRow(Icons.emergency_outlined, 'Emergência', profile.emergencyContactName!, profile.emergencyContactPhone),
                            ],
                            const SizedBox(height: 12),
                          ] else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                'Ainda não definiste contactos de emergência.',
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 12.5),
                              ),
                            ),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _editEmergencyContact(profile),
                              icon: const Icon(Icons.edit_outlined, size: 16),
                              label: Text(hasContact ? 'Editar contactos' : 'Adicionar contactos'),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  children: const [
                    Icon(Icons.pie_chart_outline_rounded, color: AppColors.primaryBlue, size: 20),
                    SizedBox(width: 8),
                    Text('As minhas estatísticas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<AttendanceStats?>(
                  future: _attendanceFuture,
                  builder: (context, snap) {
                    final stats = snap.data;
                    if (stats == null) return const SizedBox.shrink();
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Taxa de presença',
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.textDark)),
                              Text('${stats.percentage}%',
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.mint, fontSize: 15)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: stats.percentage / 100,
                              minHeight: 8,
                              backgroundColor: AppColors.background,
                              valueColor: const AlwaysStoppedAnimation(AppColors.mint),
                            ),
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Row(
                              children: [
                                if (stats.present > 0) Expanded(flex: stats.present, child: Container(height: 10, color: AppColors.mint)),
                                if (stats.absent > 0) Expanded(flex: stats.absent, child: Container(height: 10, color: AppColors.coral)),
                                if (stats.pending > 0) Expanded(flex: stats.pending, child: Container(height: 10, color: AppColors.textMuted.withOpacity(0.4))),
                                if (stats.total == 0) Expanded(child: Container(height: 10, color: AppColors.background)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${stats.present} presenças · ${stats.absent} faltas · ${stats.pending} por confirmar',
                            style: const TextStyle(color: AppColors.textMuted, fontSize: 11.5),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                FutureBuilder<CareerStats?>(
                  future: _careerFuture,
                  builder: (context, snap) {
                    final stats = snap.data;
                    if (stats == null || stats.games == 0) {
                      return Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                        alignment: Alignment.center,
                        child: const Text('As estatísticas aparecem quando o treinador registar os golos, assistências e minutos de um jogo.', style: TextStyle(color: AppColors.textMuted)),
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: _miniStat(Icons.sports_soccer, 'Golos', '${stats.goals}', AppColors.coral)),
                        const SizedBox(width: 10),
                        Expanded(child: _miniStat(Icons.handshake_outlined, 'Assist.', '${stats.assists}', AppColors.primaryBlue)),
                        const SizedBox(width: 10),
                        Expanded(child: _miniStat(Icons.sports, 'Jogos', '${stats.games}', AppColors.mint)),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                Row(
                  children: const [
                    Icon(Icons.military_tech_outlined, color: AppColors.amber, size: 20),
                    SizedBox(width: 8),
                    Text('Histórico de conquistas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 12),
                _goalsSection(),
                const SizedBox(height: 16),
                FutureBuilder<AthleteProfile?>(
                  future: _selfProfileFuture,
                  builder: (context, snap) {
                    final achievements = snap.data?.achievements ?? [];
                    if (achievements.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                        alignment: Alignment.center,
                        child: const Text('Ainda sem conquistas. Cumpre uma das metas acima para desbloquear a primeira.', style: TextStyle(color: AppColors.textMuted)),
                      );
                    }
                    final sorted = [...achievements]..sort((a, b) => b.awardedAt.compareTo(a.awardedAt));
                    return Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                      child: Column(
                        children: sorted.map((a) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: AppColors.goldGradient),
                                  alignment: Alignment.center,
                                  child: const Icon(Icons.military_tech, color: Colors.white, size: 16),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(a.type,
                                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.textDark)),
                                      Text(
                                        '${a.awardedAt.day}/${a.awardedAt.month}/${a.awardedAt.year}',
                                        style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                                      ),
                                    ],
                                  ),
                                ),
                                Text('+${a.points}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.amber, fontSize: 13.5)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                _teamViewCard(user),
                const SizedBox(height: 24),
                Row(
                  children: const [
                    Icon(Icons.settings_outlined, color: AppColors.textMuted, size: 20),
                    SizedBox(width: 8),
                    Text('Conta e segurança', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.badge_outlined, color: AppColors.textMuted),
                        title: const Text('Editar dados pessoais', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark, fontSize: 14)),
                        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                        onTap: () => _editProfile(user),
                      ),
                      const Divider(height: 1, color: AppColors.background),
                      ListTile(
                        leading: const Icon(Icons.lock_outline, color: AppColors.textMuted),
                        title: const Text('Mudar password', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark, fontSize: 14)),
                        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                        onTap: _changePassword,
                      ),
                    ],
                  ),
                ),
              ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactRow(IconData icon, String label, String name, String? phone) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textDark, fontSize: 13.5)),
              if (phone != null && phone.isNotEmpty)
                Text(phone, style: const TextStyle(color: AppColors.primaryBlue, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _miniStat(IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.textDark)),
          Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _statBadge(String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 15)),
          Text(label, style: TextStyle(color: color, fontSize: 10)),
        ],
      ),
    );
  }
}

class _NextUp {
  final TeamEvent? event;
  final String? status;
  final int openPolls;

  _NextUp({this.event, this.status, required this.openPolls});
}
