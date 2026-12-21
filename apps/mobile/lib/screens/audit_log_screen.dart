import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  late Future<List<AuditLogEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AppState>().api.getAuditLog();
  }

  String _fmtDateTime(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  IconData _iconFor(String action) {
    switch (action) {
      case 'update_team_profile':
        return Icons.shield_outlined;
      case 'update_coach_profile':
        return Icons.sports_outlined;
      case 'transfer_coach':
        return Icons.swap_horiz_rounded;
      case 'remove_athlete':
        return Icons.person_remove_outlined;
      default:
        return Icons.fact_check_outlined;
    }
  }

  static const _actionFilters = {
    'update_team_profile': 'Equipa',
    'update_coach_profile': 'Treinador',
    'transfer_coach': 'Transferências',
    'remove_athlete': 'Remoções',
  };

  String _query = '';
  String? _actionFilter;

  bool _matches(AuditLogEntry log) {
    if (_actionFilter != null && log.action != _actionFilter) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${log.actionLabel} ${log.details ?? ''} ${log.adminName}'.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          GradientHeader(
            title: 'Registo de Auditoria',
            subtitle: 'Ações administrativas realizadas',
            watermarkIcon: Icons.fact_check_rounded,
            height: 130,
            actions: [
              IconButton(
                icon: const Icon(Icons.download_rounded, color: Colors.white),
                tooltip: 'Exportar CSV',
                onPressed: _exportCsv,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Pesquisar por ação, detalhe ou admin',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              children: [
                _filterChip('Todas', null),
                for (final e in _actionFilters.entries) _filterChip(e.value, e.key),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AuditLogEntry>>(
              future: _future,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.primaryBlue));
                }
                final logs = snap.data!;
                if (logs.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Ainda sem ações registadas.', style: TextStyle(color: AppColors.textMuted)),
                    ),
                  );
                }
                final filtered = logs.where(_matches).toList();
                if (filtered.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Nenhuma ação corresponde à pesquisa ou ao filtro.', style: TextStyle(color: AppColors.textMuted)),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(18),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _logTile(filtered[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Exporta para CSV as ações visíveis (com a pesquisa e o filtro atuais).
  Future<void> _exportCsv() async {
    final logs = (await _future).where(_matches).toList();
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    final buf = StringBuffer('\uFEFFData;Ação;Detalhe;Admin\n');
    for (final l in logs) {
      buf.writeln([
        esc(_fmtDateTime(l.createdAt)),
        esc(l.actionLabel),
        esc(l.details ?? ''),
        esc(l.adminName),
      ].join(';'));
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/auditoria_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buf.toString());
    final opened = await launchUrl(Uri.file(file.path));
    if (!mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text('CSV guardado em ${file.path}')),
      );
    }
  }

  Widget _filterChip(String label, String? action) {
    final selected = _actionFilter == action;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _actionFilter = action),
      ),
    );
  }

  Widget _logTile(AuditLogEntry log) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(16), boxShadow: AppShadows.soft),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: Icon(_iconFor(log.action), size: 18, color: AppColors.primaryBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(log.actionLabel, style: const TextStyle(color: AppColors.textDark, fontSize: 14, fontWeight: FontWeight.w700)),
                if (log.details != null && log.details!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(log.details!, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                ],
                const SizedBox(height: 5),
                Text(
                  '${log.adminName} · ${_fmtDateTime(log.createdAt)}',
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
