import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/services/app_scope_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class InternWorkspaceView extends StatefulWidget {
  const InternWorkspaceView({super.key});

  @override
  State<InternWorkspaceView> createState() => _InternWorkspaceViewState();
}

class _InternWorkspaceViewState extends State<InternWorkspaceView>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  late TabController _tabController;
  bool _isLoading = true;

  List<Map<String, dynamic>> _tasks = [];
  List<Map<String, dynamic>> _pitches = [];
  List<Map<String, dynamic>> _modules = [];
  List<Map<String, dynamic>> _progress = [];
  List<Map<String, dynamic>> _leaderboard = [];

  bool get _isAdmin => AppScopeService.isAdmin;
  String get _userId => AppScopeService.currentUserId ?? '';
  String get _userName =>
      AppScopeService.displayName.isNotEmpty
          ? AppScopeService.displayName
          : (AppScopeService.currentUserEmail ?? 'Intern');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadWorkspace();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadWorkspace() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _supabase
            .from('intern_tasks')
            .select('*')
            .order('created_at', ascending: false)
            .limit(100)
            .catchError((_) => <dynamic>[]),
        _supabase
            .from('intern_pitches')
            .select('*')
            .order('created_at', ascending: false)
            .limit(100)
            .catchError((_) => <dynamic>[]),
        _supabase
            .from('intern_academy_modules')
            .select('*')
            .order('sort_order', ascending: true)
            .catchError((_) => <dynamic>[]),
        _supabase
            .from('intern_academy_progress')
            .select('*')
            .catchError((_) => <dynamic>[]),
      ]);

      final tasks = List<Map<String, dynamic>>.from(results[0]);
      final pitches = List<Map<String, dynamic>>.from(results[1]);
      final modules = List<Map<String, dynamic>>.from(results[2]);
      final progress = List<Map<String, dynamic>>.from(results[3]);

      // Compute authentic live XP leaderboard from real DB records (zero fake rows)
      final Map<String, Map<String, dynamic>> scores = {};
      void addXp(String uid, String label, int xp, {String? statKey}) {
        if (uid.isEmpty) return;
        final entry = scores.putIfAbsent(
          uid,
          () => {
            'user_id': uid,
            'name': label.isNotEmpty ? label : uid,
            'xp': 0,
            'tasks': 0,
            'pitches': 0,
            'modules': 0,
          },
        );
        entry['xp'] = (entry['xp'] as int) + xp;
        if (statKey != null) {
          entry[statKey] = (entry[statKey] as int) + 1;
        }
      }

      for (final t in tasks) {
        if ((t['status'] ?? '').toString().toLowerCase() == 'completed') {
          final uid = (t['assigned_to'] ?? t['created_by'] ?? '').toString();
          final name =
              (t['assignee_name'] ?? t['assigned_to_name'] ?? uid).toString();
          addXp(uid, name, 50, statKey: 'tasks');
        }
      }
      for (final p in pitches) {
        final st = (p['status'] ?? '').toString().toLowerCase();
        final uid = (p['submitted_by'] ?? p['created_by'] ?? '').toString();
        final name = (p['author_name'] ?? p['submitted_by_name'] ?? uid).toString();
        if (st == 'approved') {
          addXp(uid, name, 120, statKey: 'pitches');
        } else if (uid.isNotEmpty) {
          addXp(uid, name, 20);
        }
      }
      for (final pr in progress) {
        if (pr['passed'] == true) {
          final uid = (pr['user_id'] ?? '').toString();
          final xp = (pr['xp_earned'] is num) ? (pr['xp_earned'] as num).toInt() : 100;
          addXp(uid, (pr['user_name'] ?? uid).toString(), xp, statKey: 'modules');
        }
      }

      final board = scores.values.toList()
        ..sort((a, b) => (b['xp'] as int).compareTo(a['xp'] as int));

      if (mounted) {
        setState(() {
          _tasks = tasks;
          _pitches = pitches;
          _modules = modules;
          _progress = progress;
          _leaderboard = board;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        context.showSnackBar('Failed loading Intern Workspace: $e');
      }
    }
  }

  Future<void> _showCreateTaskDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String priority = 'medium';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('New Field / Ops Task'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Task Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const Gap(10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description / Deliverable',
                    border: OutlineInputBorder(),
                  ),
                ),
                const Gap(10),
                DropdownButtonFormField<String>(
                  value: priority,
                  decoration: const InputDecoration(
                      labelText: 'Priority', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                  ],
                  onChanged: (v) {
                    if (v != null) setD(() => priority = v);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create Task'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      try {
        await _supabase.from('intern_tasks').insert({
          'title': titleCtrl.text.trim(),
          'description': descCtrl.text.trim(),
          'priority': priority,
          'status': 'pending',
          if (_userId.isNotEmpty) 'assigned_to': _userId,
          if (_userId.isNotEmpty) 'created_by': _userId,
        });
        if (mounted) {
          context.showSnackBar('Task created!');
          _loadWorkspace();
        }
      } catch (e) {
        if (mounted) context.showSnackBar('Could not create task: $e');
      }
    }
    titleCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _cycleTaskStatus(Map<String, dynamic> task) async {
    final cur = (task['status'] ?? 'pending').toString().toLowerCase();
    final next = cur == 'pending'
        ? 'in_progress'
        : (cur == 'in_progress' ? 'completed' : 'pending');
    try {
      await _supabase
          .from('intern_tasks')
          .update({'status': next, 'updated_at': DateTime.now().toIso8601String()})
          .eq('id', task['id']);
      if (mounted) {
        context.showSnackBar('Task marked ${next.replaceAll('_', ' ').toUpperCase()}');
        _loadWorkspace();
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Update failed: $e');
    }
  }

  Future<void> _showCreatePitchDialog() async {
    final titleCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();
    final impactCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Growth Pitch'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                    labelText: 'Pitch Title', border: OutlineInputBorder()),
              ),
              const Gap(10),
              TextField(
                controller: summaryCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Proposal & Strategy',
                    border: OutlineInputBorder()),
              ),
              const Gap(10),
              TextField(
                controller: impactCtrl,
                decoration: const InputDecoration(
                    labelText: 'Expected Impact / KPIs',
                    border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F766E),
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Submit Pitch'),
          ),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      try {
        await _supabase.from('intern_pitches').insert({
          'title': titleCtrl.text.trim(),
          'summary': summaryCtrl.text.trim(),
          'expected_impact': impactCtrl.text.trim(),
          'status': 'pending',
          if (_userId.isNotEmpty) 'submitted_by': _userId,
        });
        if (mounted) {
          context.showSnackBar('Growth pitch submitted for Admin review!');
          _loadWorkspace();
        }
      } catch (e) {
        if (mounted) context.showSnackBar('Pitch submit failed: $e');
      }
    }
    titleCtrl.dispose();
    summaryCtrl.dispose();
    impactCtrl.dispose();
  }

  Future<void> _reviewPitch(Map<String, dynamic> pitch, String decision) async {
    if (!_isAdmin) {
      context.showSnackBar('Only Platform Super Admins can approve or reject pitches.');
      return;
    }
    try {
      await _supabase.from('intern_pitches').update({
        'status': decision,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', pitch['id']);
      if (mounted) {
        context.showSnackBar('Pitch marked ${decision.toUpperCase()}');
        _loadWorkspace();
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Review failed: $e');
    }
  }

  Future<void> _openAcademyModule(Map<String, dynamic> mod) async {
    final sections = (mod['sections'] is List)
        ? List<Map<String, dynamic>>.from(
            (mod['sections'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)))
        : <Map<String, dynamic>>[];
    final quiz = (mod['quiz_questions'] is List)
        ? List<Map<String, dynamic>>.from(
            (mod['quiz_questions'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)))
        : <Map<String, dynamic>>[];

    final Map<int, int> answers = {};

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                (mod['title'] ?? 'Academy Module').toString(),
                style: GoogleFonts.comfortaa(
                    fontWeight: FontWeight.bold, fontSize: 17),
              ),
              const Gap(6),
              Text(
                (mod['description'] ?? '').toString(),
                style: const TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
              const Gap(16),
              ...sections.map((sec) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (sec['heading'] ?? sec['title'] ?? 'Lesson').toString(),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                          const Gap(6),
                          Text((sec['body'] ?? sec['content'] ?? '').toString(),
                              style: const TextStyle(fontSize: 12.5, height: 1.45)),
                        ],
                      ),
                    ),
                  )),
              if (quiz.isNotEmpty) ...[
                const Gap(14),
                Text(
                  'Knowledge Check Quiz (${quiz.length} Questions)',
                  style: GoogleFonts.comfortaa(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: const Color(0xFF0F766E)),
                ),
                const Gap(10),
                ...List.generate(quiz.length, (qIdx) {
                  final q = quiz[qIdx];
                  final opts = (q['options'] is List)
                      ? (q['options'] as List).map((e) => e.toString()).toList()
                      : <String>[];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${qIdx + 1}. ${q['question'] ?? ''}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          ...List.generate(opts.length, (oIdx) {
                            return RadioListTile<int>(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: oIdx,
                              groupValue: answers[qIdx],
                              title: Text(opts[oIdx],
                                  style: const TextStyle(fontSize: 12.5)),
                              onChanged: (v) {
                                if (v != null) {
                                  setSheetState(() => answers[qIdx] = v);
                                }
                              },
                            );
                          }),
                        ],
                      ),
                    ),
                  );
                }),
                const Gap(10),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F766E),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Submit Quiz & Claim XP'),
                  onPressed: () async {
                    if (answers.length < quiz.length) {
                      context.showSnackBar('Please answer all quiz questions.');
                      return;
                    }
                    int correct = 0;
                    for (int i = 0; i < quiz.length; i++) {
                      final ans = quiz[i]['answer_index'] ?? quiz[i]['correct_index'] ?? 0;
                      if (answers[i] == ans) correct++;
                    }
                    final scorePct = ((correct / quiz.length) * 100).round();
                    final passed = scorePct >= 66;
                    final xpReward = (mod['xp_reward'] is num)
                        ? (mod['xp_reward'] as num).toInt()
                        : 100;

                    try {
                      await _supabase.from('intern_academy_progress').upsert({
                        'user_id': _userId.isNotEmpty ? _userId : _userName,
                        'module_id': mod['id'],
                        'score_percent': scorePct,
                        'passed': passed,
                        'xp_earned': passed ? xpReward : 0,
                        'completed_at': DateTime.now().toIso8601String(),
                      }, onConflict: 'user_id,module_id');
                    } catch (e) {
                      debugPrint('[InternAcademy] progress upsert notice: $e');
                    }

                    if (ctx.mounted) Navigator.pop(ctx);
                    if (mounted) {
                      context.showSnackBar(
                        passed
                            ? 'Passed ($scorePct%)! Earned +$xpReward XP.'
                            : 'Score $scorePct% — review the lesson and try again (need ≥ 66%).',
                      );
                      _loadWorkspace();
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Intern & Growth BI Studio',
          style: GoogleFonts.comfortaa(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadWorkspace),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: const Color(0xFF0F766E),
          labelColor: const Color(0xFF0F766E),
          tabs: [
            Tab(text: 'Tasks (${_tasks.length})'),
            Tab(text: 'Pitches (${_pitches.length})'),
            Tab(text: 'Academy (${_modules.length})'),
            const Tab(text: 'Leaderboard'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 1) {
            _showCreatePitchDialog();
          } else {
            _showCreateTaskDialog();
          }
        },
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(_tabController.index == 1 ? 'New Pitch' : 'New Task'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildTasksTab(),
                _buildPitchesTab(),
                _buildAcademyTab(),
                _buildLeaderboardTab(),
              ],
            ),
    );
  }

  Widget _buildTasksTab() {
    if (_tasks.isEmpty) {
      return const Center(
          child: Text('No operational tasks yet. Tap "New Task" to add one.',
              style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _tasks.length,
        separatorBuilder: (_, __) => const Gap(8),
        itemBuilder: (_, idx) {
          final t = _tasks[idx];
          final st = (t['status'] ?? 'pending').toString();
          final isDone = st == 'completed';
          return Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: IconButton(
                icon: Icon(
                  isDone
                      ? Icons.check_circle
                      : (st == 'in_progress'
                          ? Icons.timelapse
                          : Icons.radio_button_unchecked),
                  color: isDone
                      ? const Color(0xFF059669)
                      : const Color(0xFFE48629),
                ),
                onPressed: () => _cycleTaskStatus(t),
              ),
              title: Text(
                (t['title'] ?? 'Untitled Task').toString(),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                '${(t['description'] ?? '').toString()}\nPriority: ${(t['priority'] ?? 'medium').toString().toUpperCase()} • ${st.toUpperCase()}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }

  Widget _buildPitchesTab() {
    if (_pitches.isEmpty) {
      return const Center(
          child: Text('No growth pitches submitted yet.',
              style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _pitches.length,
        separatorBuilder: (_, __) => const Gap(10),
        itemBuilder: (_, idx) {
          final p = _pitches[idx];
          final st = (p['status'] ?? 'pending').toString().toLowerCase();
          final color = st == 'approved'
              ? const Color(0xFF059669)
              : (st == 'rejected' ? Colors.redAccent : const Color(0xFFE48629));
          return Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          (p['title'] ?? 'Pitch').toString(),
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          st.toUpperCase(),
                          style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.bold,
                              fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  if ((p['summary'] ?? '').toString().isNotEmpty) ...[
                    const Gap(6),
                    Text((p['summary'] ?? '').toString(),
                        style: const TextStyle(fontSize: 12.5)),
                  ],
                  if (_isAdmin && st == 'pending') ...[
                    const Gap(10),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _reviewPitch(p, 'approved'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('Approve'),
                        ),
                        const Gap(8),
                        OutlinedButton.icon(
                          onPressed: () => _reviewPitch(p, 'rejected'),
                          icon: const Icon(Icons.close,
                              size: 16, color: Colors.redAccent),
                          label: const Text('Reject',
                              style: TextStyle(color: Colors.redAccent)),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAcademyTab() {
    final passedIds = _progress
        .where((p) =>
            p['passed'] == true &&
            (_userId.isEmpty || p['user_id']?.toString() == _userId))
        .map((p) => p['module_id']?.toString())
        .toSet();

    if (_modules.isEmpty) {
      return const Center(
          child: Text('No academy modules published yet.',
              style: TextStyle(color: Colors.grey)));
    }
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _modules.length,
        separatorBuilder: (_, __) => const Gap(10),
        itemBuilder: (_, idx) {
          final m = _modules[idx];
          final passed = passedIds.contains(m['id']?.toString());
          return Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: CircleAvatar(
                backgroundColor: (passed
                        ? const Color(0xFF059669)
                        : const Color(0xFF0F766E))
                    .withValues(alpha: 0.14),
                child: Icon(
                  passed ? Icons.verified_rounded : Icons.menu_book_rounded,
                  color: passed
                      ? const Color(0xFF059669)
                      : const Color(0xFF0F766E),
                ),
              ),
              title: Text(
                (m['title'] ?? 'Module').toString(),
                style:
                    const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${m['description'] ?? ''}\n+${m['xp_reward'] ?? 100} XP • ${passed ? 'COMPLETED' : 'START LESSON & QUIZ'}',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openAcademyModule(m),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLeaderboardTab() {
    if (_leaderboard.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No XP recorded yet. Complete tasks, submit approved pitches, or pass Academy quizzes to rank on the live cohort leaderboard!',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadWorkspace,
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: _leaderboard.length,
        separatorBuilder: (_, __) => const Gap(8),
        itemBuilder: (_, idx) {
          final row = _leaderboard[idx];
          return Card(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: idx == 0
                    ? const Color(0xFFE48629)
                    : const Color(0xFF0F766E).withValues(alpha: 0.16),
                child: Text(
                  '#${idx + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: idx == 0 ? Colors.white : const Color(0xFF0F766E),
                  ),
                ),
              ),
              title: Text(row['name'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                '${row['tasks']} tasks • ${row['pitches']} approved pitches • ${row['modules']} modules',
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Text(
                '${row['xp']} XP',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF0F766E),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
