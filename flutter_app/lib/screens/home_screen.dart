import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/task_repository.dart';
import '../models/task_item.dart';
import '../theme/app_theme.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TaskRepository _repository;
  late final RealtimeChannel _syncChannel;
  List<TaskItem> _tasks = [];
  bool _loading = true;
  String? _loadError;
  int _page = 0;
  String _filter = 'Todas';
  String _search = '';
  String? _courseFilter;

  static const _filters = ['Todas', 'Pendientes', 'Completadas'];
  static const _courseColors = [
    AppColors.green,
    AppColors.lilac,
    AppColors.orange,
    Color(0xFF508D94),
    AppColors.coral,
  ];

  List<String> get _courses =>
      _tasks
          .map((task) => task.course.trim())
          .where((course) => course.isNotEmpty)
          .toSet()
          .toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  @override
  void initState() {
    super.initState();
    final client = Supabase.instance.client;
    _repository = TaskRepository(client);
    final userId = client.auth.currentUser!.id;
    _syncChannel =
        client
            .channel('task-sync-$userId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'tasks',
              callback: (_) => _loadTasks(),
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'task_time_entries',
              callback: (_) => _loadTasks(),
            )
          ..subscribe();
    _loadTasks();
  }

  @override
  void dispose() {
    unawaited(_syncChannel.unsubscribe());
    super.dispose();
  }

  Future<void> _loadTasks() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final tasks = await _repository.loadTasks();
      if (mounted) setState(() => _tasks = tasks);
    } catch (error) {
      if (mounted) setState(() => _loadError = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(Object error) {
    if (error is PostgrestException) {
      return 'No pudimos cargar tus tareas. ${error.message}';
    }
    return 'No pudimos conectar con tu espacio. Revisa tu conexión e inténtalo otra vez.';
  }

  Future<void> _perform(Future<void> Function() action, String success) async {
    try {
      await action();
      await _loadTasks();
      if (mounted) _toast(success);
    } catch (error) {
      if (mounted) _toast(_friendlyError(error), isError: true);
    }
  }

  void _toast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? AppColors.coral : AppColors.ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
  }

  Future<void> _addTask() async {
    final draft = await showDialog<_TaskDraft>(
      context: context,
      builder: (_) => _TaskFormDialog(courses: _courses),
    );
    if (draft == null) return;
    await _perform(
      () => _repository.createTask(
        title: draft.title,
        course: draft.course,
        notes: draft.notes,
        dueDate: draft.dueDate,
        estimatedMinutes: draft.estimatedMinutes,
      ),
      'Tarea añadida a tu lista.',
    );
  }

  Future<void> _logTime(TaskItem task) async {
    final draft = await showDialog<_TimeDraft>(
      context: context,
      builder: (_) => _TimeLogDialog(taskTitle: task.title),
    );
    if (draft == null) return;
    await _perform(
      () => _repository.logTime(
        taskId: task.id,
        minutes: draft.minutes,
        note: draft.note,
      ),
      'Tiempo registrado. ¡Buen trabajo!',
    );
  }

  Future<void> _toggleTask(TaskItem task, bool completed) async {
    await _perform(
      () => _repository.setCompleted(task, completed),
      completed ? 'Tarea completada.' : 'Tarea reabierta.',
    );
  }

  Future<void> _deleteTask(TaskItem task) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar esta tarea?'),
        content: Text(
          'Se eliminarán también las horas registradas para “${task.title}”.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.coral),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (shouldDelete == true) {
      await _perform(() => _repository.deleteTask(task.id), 'Tarea eliminada.');
    }
  }

  List<TaskItem> get _visibleTasks {
    final query = _search.trim().toLowerCase();
    return _tasks.where((task) {
      final matchesFilter = switch (_filter) {
        'Pendientes' => !task.isCompleted,
        'Completadas' => task.isCompleted,
        _ => true,
      };
      final matchesSearch =
          query.isEmpty ||
          task.title.toLowerCase().contains(query) ||
          task.course.toLowerCase().contains(query);
      final matchesCourse =
          _courseFilter == null || task.course == _courseFilter;
      return matchesFilter && matchesSearch && matchesCourse;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 760;
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                if (!narrow)
                  _Sidebar(
                    page: _page,
                    email:
                        Supabase.instance.client.auth.currentUser?.email ?? '',
                    onSelect: (value) => setState(() => _page = value),
                    onSignOut: () => Supabase.instance.client.auth.signOut(),
                  ),
                Expanded(
                  child: Column(
                    children: [
                      if (narrow)
                        _MobileTopBar(
                          email:
                              Supabase
                                  .instance
                                  .client
                                  .auth
                                  .currentUser
                                  ?.email ??
                              '',
                          onSignOut: () =>
                              Supabase.instance.client.auth.signOut(),
                        ),
                      Expanded(
                        child: RefreshIndicator(
                          color: AppColors.green,
                          onRefresh: _loadTasks,
                          child: SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              narrow ? 17 : 36,
                              22,
                              narrow ? 17 : 36,
                              100,
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 1220,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _PageHeader(
                                      page: _page,
                                      onAdd: _addTask,
                                      compact: narrow,
                                    ),
                                    if (_loadError != null) ...[
                                      const SizedBox(height: 16),
                                      _ErrorBanner(
                                        message: _loadError!,
                                        onRetry: _loadTasks,
                                      ),
                                    ],
                                    if (_loadError == null ||
                                        _tasks.isNotEmpty) ...[
                                      const SizedBox(height: 23),
                                      if (_loading && _tasks.isEmpty)
                                        const _LoadingState()
                                      else if (_page == 0)
                                        _DashboardView(
                                          tasks: _tasks,
                                          courseColors: _courseColors,
                                          onOpenTasks: () =>
                                              setState(() => _page = 1),
                                          onAdd: _addTask,
                                          onLogTime: _logTime,
                                          onToggle: _toggleTask,
                                        )
                                      else if (_page == 1)
                                        _TasksView(
                                          tasks: _visibleTasks,
                                          filter: _filter,
                                          filters: _filters,
                                          courses: _courses,
                                          selectedCourse: _courseFilter,
                                          search: _search,
                                          onFilter: (value) =>
                                              setState(() => _filter = value),
                                          onCourseFilter: (value) => setState(
                                            () => _courseFilter = value,
                                          ),
                                          onSearch: (value) =>
                                              setState(() => _search = value),
                                          onAdd: _addTask,
                                          onLogTime: _logTime,
                                          onToggle: _toggleTask,
                                          onDelete: _deleteTask,
                                        )
                                      else
                                        _SummaryView(
                                          tasks: _tasks,
                                          courseColors: _courseColors,
                                        ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: narrow
              ? NavigationBar(
                  selectedIndex: _page,
                  onDestinationSelected: (index) =>
                      setState(() => _page = index),
                  backgroundColor: Colors.white,
                  indicatorColor: AppColors.mint,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.grid_view_rounded),
                      label: 'Inicio',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.checklist_rounded),
                      label: 'Tareas',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.insights_rounded),
                      label: 'Resumen',
                    ),
                  ],
                )
              : null,
          floatingActionButton: narrow && _page == 1
              ? FloatingActionButton.extended(
                  onPressed: _addTask,
                  backgroundColor: AppColors.ink,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Nueva tarea'),
                )
              : null,
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.page,
    required this.email,
    required this.onSelect,
    required this.onSignOut,
  });

  final int page;
  final String email;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 250,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(20, 24, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Brand(),
          const SizedBox(height: 38),
          const Text(
            'TU ESPACIO',
            style: TextStyle(
              color: AppColors.muted,
              fontSize: 10,
              letterSpacing: 1.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _NavItem(
            icon: Icons.grid_view_rounded,
            label: 'Inicio',
            selected: page == 0,
            onTap: () => onSelect(0),
          ),
          _NavItem(
            icon: Icons.checklist_rounded,
            label: 'Mis tareas',
            selected: page == 1,
            onTap: () => onSelect(1),
          ),
          _NavItem(
            icon: Icons.insights_rounded,
            label: 'Mi resumen',
            selected: page == 2,
            onTap: () => onSelect(2),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: AppColors.mint,
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 19,
                    color: AppColors.green,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar sesión',
                  onPressed: onSignOut,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.logout_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 39,
          height: 39,
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.hourglass_bottom_rounded,
            color: AppColors.lime,
            size: 21,
          ),
        ),
        const SizedBox(width: 10),
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ritmia',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            Text(
              'TU RITMO, TU PROGRESO',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 8,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: ListTile(
        selected: selected,
        selectedTileColor: AppColors.mint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        leading: Icon(
          icon,
          color: selected ? AppColors.green : AppColors.muted,
          size: 21,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.ink : AppColors.muted,
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        onTap: onTap,
        dense: true,
        minLeadingWidth: 24,
      ),
    );
  }
}

class _MobileTopBar extends StatelessWidget {
  const _MobileTopBar({required this.email, required this.onSignOut});

  final String email;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 4),
      child: Row(
        children: [
          const _Brand(),
          const Spacer(),
          Tooltip(
            message: email,
            child: IconButton(
              onPressed: onSignOut,
              tooltip: 'Cerrar sesión',
              icon: const CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.mint,
                child: Icon(
                  Icons.logout_rounded,
                  size: 17,
                  color: AppColors.green,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  const _PageHeader({
    required this.page,
    required this.onAdd,
    required this.compact,
  });

  final int page;
  final VoidCallback onAdd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final metadataName = user?.userMetadata?['full_name'];
    final userName = metadataName is String && metadataName.trim().isNotEmpty
        ? metadataName.trim()
        : user?.email?.split('@').first ?? 'estudiante';
    final titles = ['Hola, $userName 👋', 'Mis tareas', 'Tu progreso'];
    final subtitles = [
      'Un buen plan deja espacio para avanzar.',
      'Lo que tienes en marcha, en un solo lugar.',
      'Cada bloque de tiempo suma.',
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titles[page],
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(fontSize: compact ? 25 : 29),
              ),
              const SizedBox(height: 5),
              Text(
                subtitles[page],
                style: const TextStyle(color: AppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
        if (!compact || page == 0)
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(compact ? 'Nueva tarea' : 'Añadir tarea'),
          ),
      ],
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView({
    required this.tasks,
    required this.courseColors,
    required this.onOpenTasks,
    required this.onAdd,
    required this.onLogTime,
    required this.onToggle,
  });

  final List<TaskItem> tasks;
  final List<Color> courseColors;
  final VoidCallback onOpenTasks;
  final VoidCallback onAdd;
  final ValueChanged<TaskItem> onLogTime;
  final void Function(TaskItem, bool) onToggle;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pending = tasks.where((task) => !task.isCompleted).length;
    final overdue = tasks.where((task) => task.isOverdueAt(now)).length;
    final completed = tasks.where((task) => task.isCompleted).length;
    final weekMinutes = tasks.fold<int>(
      0,
      (total, task) => total + task.minutesThisWeek,
    );
    final today = DateTime(now.year, now.month, now.day);
    final lastVisibleDueDay = today.add(const Duration(days: 7));
    final dueSoon = tasks.where((task) {
      final due = task.dueDate;
      if (task.isCompleted || due == null) return false;
      final dueDay = DateTime(due.year, due.month, due.day);
      return !dueDay.isAfter(lastVisibleDueDay);
    }).toList()..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cardWidth = width < 570 ? (width - 14) / 2 : (width - 28) / 3;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [
                _StatCard(
                  width: cardWidth,
                  icon: Icons.timer_outlined,
                  label: 'Horas esta semana',
                  hint: 'Tiempo registrado desde el lunes',
                  value: _formatHours(weekMinutes),
                  color: AppColors.green,
                  tint: AppColors.mint,
                ),
                _StatCard(
                  width: cardWidth,
                  icon: Icons.pending_actions_rounded,
                  label: 'Pendientes',
                  hint:
                      'Tareas sin completar. Vencidas: su fecha de entrega '
                      'ya pasó',
                  value: '$pending',
                  alert: '$overdue ${overdue == 1 ? 'vencida' : 'vencidas'}',
                  alertActive: overdue > 0,
                  color: AppColors.orange,
                  tint: const Color(0xFFFFF1E2),
                ),
                _StatCard(
                  width: cardWidth,
                  icon: Icons.task_alt_rounded,
                  label: 'Completadas',
                  hint: 'Tareas marcadas como hechas',
                  value: '$completed',
                  color: AppColors.lilac,
                  tint: const Color(0xFFF0ECF8),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _WelcomeHero(
              weekMinutes: weekMinutes,
              tasks: tasks.length,
              onAdd: onAdd,
            ),
            const SizedBox(height: 18),
            _WeeklyStudyChart(tasks: tasks),
            const SizedBox(height: 28),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Próximos vencimientos',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: onOpenTasks,
                  child: const Text('Ver todas'),
                ),
              ],
            ),
            const SizedBox(height: 9),
            if (dueSoon.isEmpty)
              _EmptyState(
                icon: Icons.wb_sunny_outlined,
                title: 'Sin entregas esta semana',
                subtitle: tasks.isEmpty
                    ? 'Añade tu primera tarea y organiza tu semana.'
                    : 'Las tareas de los próximos 7 días aparecerán aquí.',
                actionLabel: tasks.isEmpty ? 'Crear primera tarea' : null,
                onAction: tasks.isEmpty ? onAdd : null,
              )
            else
              ...dueSoon
                  .take(3)
                  .map(
                    (task) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _TaskCard(
                        task: task,
                        onToggle: (value) => onToggle(task, value),
                        onLogTime: () => onLogTime(task),
                      ),
                    ),
                  ),
            const SizedBox(height: 20),
            Text(
              'Horas por curso',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            _CourseHoursCard(tasks: tasks, colors: courseColors),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.hint,
    required this.value,
    required this.color,
    required this.tint,
    this.alert,
    this.alertActive = false,
  });

  final double width;
  final IconData icon;
  final String label;
  final String hint;
  final String value;
  final Color color;
  final Color tint;
  final String? alert;

  /// Coral when there is something to act on; neutral otherwise (e.g. zero).
  final bool alertActive;

  @override
  Widget build(BuildContext context) {
    final alertColor = alertActive ? AppColors.coral : AppColors.muted;
    final card = Container(
      width: width,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 15),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontSize: 25,
                  color: AppColors.ink,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.7,
                ),
              ),
              if (alert != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: alertColor.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      alert!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: alertColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        ],
      ),
    );

    // One node: the label carries the numbers ("Pendientes: 2, 0 vencidas")
    // and the tooltip only adds the explanation, so nothing is announced twice.
    return Tooltip(
      message: hint,
      child: Semantics(
        container: true,
        label: alert == null ? '$label: $value' : '$label: $value, $alert',
        excludeSemantics: true,
        child: card,
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero({
    required this.weekMinutes,
    required this.tasks,
    required this.onAdd,
  });

  final int weekMinutes;
  final int tasks;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final day = DateFormat('EEEE d MMMM', 'es').format(DateTime.now());
    final weekHours = weekMinutes / 60;
    final progress = (weekHours / 12).clamp(0.0, 1.0).toDouble();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          colors: [Color(0xFF2D674E), AppColors.ink],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 530;
          final message = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.toUpperCase(),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .65),
                  fontSize: 10,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Avanza a tu ritmo.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.6,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                tasks == 0
                    ? 'Empieza por anotar lo que tienes pendiente.'
                    : 'Has registrado ${_formatHours(weekMinutes)} esta semana. Cada sesión cuenta.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .76),
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.lime,
                  padding: EdgeInsets.zero,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                onPressed: onAdd,
                icon: const Icon(Icons.add_circle_outline_rounded, size: 19),
                label: const Text('Planificar una tarea'),
              ),
            ],
          );
          final progressCircle = Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      backgroundColor: Colors.white.withValues(alpha: .14),
                      valueColor: const AlwaysStoppedAnimation(AppColors.lime),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            weekHours.toStringAsFixed(
                              weekHours % 1 == 0 ? 0 : 1,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'HORAS',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 9,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'meta sugerida: 12 h',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          );
          return narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    message,
                    const SizedBox(height: 22),
                    Center(child: progressCircle),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: message),
                    const SizedBox(width: 28),
                    SizedBox(width: 160, child: Center(child: progressCircle)),
                  ],
                );
        },
      ),
    );
  }
}

class _TasksView extends StatelessWidget {
  const _TasksView({
    required this.tasks,
    required this.filter,
    required this.filters,
    required this.courses,
    required this.selectedCourse,
    required this.search,
    required this.onFilter,
    required this.onCourseFilter,
    required this.onSearch,
    required this.onAdd,
    required this.onLogTime,
    required this.onToggle,
    required this.onDelete,
  });

  final List<TaskItem> tasks;
  final String filter;
  final List<String> filters;
  final List<String> courses;
  final String? selectedCourse;
  final String search;
  final ValueChanged<String> onFilter;
  final ValueChanged<String?> onCourseFilter;
  final ValueChanged<String> onSearch;
  final VoidCallback onAdd;
  final ValueChanged<TaskItem> onLogTime;
  final void Function(TaskItem, bool) onToggle;
  final ValueChanged<TaskItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final hasActiveFilter =
        search.isNotEmpty || filter != 'Todas' || selectedCourse != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: onSearch,
          decoration: const InputDecoration(
            hintText: 'Buscar por tarea o curso…',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          children: filters
              .map(
                (item) => ChoiceChip(
                  label: Text(item),
                  selected: filter == item,
                  onSelected: (_) => onFilter(item),
                  labelStyle: TextStyle(
                    color: filter == item ? Colors.white : AppColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                  selectedColor: AppColors.ink,
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: filter == item ? AppColors.ink : AppColors.line,
                  ),
                ),
              )
              .toList(),
        ),
        if (courses.isNotEmpty) ...[
          const SizedBox(height: 13),
          Text(
            'Filtrar por curso',
            style: Theme.of(context).textTheme.labelLarge
                ?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilterChip(
                label: const Text('Todos los cursos'),
                selected: selectedCourse == null,
                onSelected: (_) => onCourseFilter(null),
                selectedColor: AppColors.mint,
              ),
              for (final course in courses)
                FilterChip(
                  avatar: CircleAvatar(
                    radius: 5,
                    backgroundColor: _courseColor(course),
                  ),
                  label: Text(course),
                  selected: selectedCourse == course,
                  onSelected: (_) => onCourseFilter(course),
                  selectedColor: AppColors.mint,
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        if (tasks.isEmpty)
          _EmptyState(
            icon: Icons.inbox_outlined,
            title: 'No hay tareas en esta vista',
            subtitle: hasActiveFilter
                ? 'Prueba otro filtro o una búsqueda distinta.'
                : 'Crea una tarea para empezar a organizarte.',
            actionLabel: hasActiveFilter ? null : 'Añadir tarea',
            onAction: hasActiveFilter ? null : onAdd,
          )
        else
          ...tasks.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _TaskCard(
                task: task,
                onToggle: (value) => onToggle(task, value),
                onLogTime: () => onLogTime(task),
                onDelete: () => onDelete(task),
              ),
            ),
          ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onToggle,
    required this.onLogTime,
    this.onDelete,
  });

  final TaskItem task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onLogTime;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final courseColor = _courseColor(task.course);
    final now = DateTime.now();
    final overdue = task.isOverdueAt(now);
    final daysToDue = task.dueDate == null
        ? null
        : DateTime(
            task.dueDate!.year,
            task.dueDate!.month,
            task.dueDate!.day,
          ).difference(DateTime(now.year, now.month, now.day)).inDays;
    final dueColor = overdue
        ? AppColors.coral
        : daysToDue != null && daysToDue <= 2
        ? AppColors.orange
        : AppColors.muted;
    final progress = task.estimatedMinutes == null || task.estimatedMinutes == 0
        ? null
        : (task.minutesSpent / task.estimatedMinutes!)
              .clamp(0.0, 1.0)
              .toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 15, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: task.isCompleted,
                onChanged: (value) => onToggle(value ?? false),
                activeColor: AppColors.green,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          color: task.isCompleted
                              ? AppColors.muted
                              : AppColors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (task.notes != null && task.notes!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          task.notes!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (onDelete != null)
                PopupMenuButton<String>(
                  tooltip: 'Opciones',
                  onSelected: (value) {
                    if (value == 'delete') onDelete!();
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Eliminar tarea'),
                    ),
                  ],
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 47),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(label: task.course, color: courseColor),
                if (task.dueDate != null)
                  _Pill(
                    label: _dueDateLabel(task, now),
                    color: dueColor,
                    icon: overdue
                        ? Icons.warning_amber_rounded
                        : Icons.calendar_today_rounded,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(left: 47),
            child: Row(
              children: [
                Icon(Icons.schedule_rounded, size: 16, color: AppColors.green),
                const SizedBox(width: 6),
                Text(
                  _formatDuration(task.minutesSpent),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
                if (task.estimatedMinutes != null) ...[
                  const SizedBox(width: 5),
                  Text(
                    'de ${_formatDuration(task.estimatedMinutes!)}',
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                    ),
                  ),
                ],
                const Spacer(),
                if (!task.isCompleted)
                  TextButton.icon(
                    onPressed: onLogTime,
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Registrar horas'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.green,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                    ),
                  ),
              ],
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 3),
            Padding(
              padding: const EdgeInsets.only(left: 47),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: AppColors.mint,
                  valueColor: AlwaysStoppedAnimation(
                    task.isCompleted ? AppColors.lilac : AppColors.green,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryView extends StatelessWidget {
  const _SummaryView({required this.tasks, required this.courseColors});

  final List<TaskItem> tasks;
  final List<Color> courseColors;

  @override
  Widget build(BuildContext context) {
    final totalMinutes = tasks.fold<int>(
      0,
      (total, task) => total + task.minutesSpent,
    );
    final completed = tasks.where((task) => task.isCompleted).length;
    final completion = tasks.isEmpty ? 0.0 : completed / tasks.length;
    final courseTotals = <String, int>{};
    for (final task in tasks) {
      courseTotals.update(
        task.course,
        (value) => value + task.minutesSpent,
        ifAbsent: () => task.minutesSpent,
      );
    }
    final entries = courseTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxMinutes = entries.isEmpty
        ? 1
        : math.max(1, entries.first.value).toInt();
    final pending = tasks.length - completed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppColors.ink,
            borderRadius: BorderRadius.circular(26),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 440;
              final progress = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 94,
                    height: 94,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: completion,
                          strokeWidth: 8,
                          strokeCap: StrokeCap.round,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.lime,
                          ),
                        ),
                        Center(
                          child: Text(
                            '${(completion * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'completado',
                    style: TextStyle(color: Colors.white70, fontSize: 11),
                  ),
                ],
              );
              final text = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Tu esfuerzo, en números',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Llevas ${_formatHours(totalMinutes)} registrados entre tus tareas.',
                    style: const TextStyle(color: Colors.white70, height: 1.45),
                  ),
                  const SizedBox(height: 17),
                  Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    children: [
                      _HeroMiniStat(label: 'Tareas', value: '${tasks.length}'),
                      _HeroMiniStat(label: 'Pendientes', value: '$pending'),
                      _HeroMiniStat(label: 'Completadas', value: '$completed'),
                    ],
                  ),
                ],
              );
              return stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        text,
                        const SizedBox(height: 22),
                        Center(child: progress),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: text),
                        const SizedBox(width: 20),
                        progress,
                      ],
                    );
            },
          ),
        ),
        const SizedBox(height: 26),
        Text(
          'Distribución por curso',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          const _EmptyState(
            icon: Icons.bar_chart_rounded,
            title: 'Aún no hay horas registradas',
            subtitle: 'Cuando registres sesiones, verás aquí cómo distribuyes tu tiempo.',
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    _CourseBar(
                      name: entries[i].key,
                      minutes: entries[i].value,
                      maxMinutes: maxMinutes,
                      color: courseColors[i % courseColors.length],
                    ),
                    if (i != entries.length - 1) const SizedBox(height: 19),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
        Text('Horas por tarea', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (tasks.isEmpty)
          const _EmptyState(
            icon: Icons.auto_awesome_outlined,
            title: 'Tu resumen empieza con una tarea',
            subtitle: 'Añade una tarea y registra el tiempo que le dedicas.',
          )
        else
          ...tasks.map(
            (task) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.line),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _courseColor(task.course),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            task.course,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _formatDuration(task.minutesSpent),
                      style: const TextStyle(
                        color: AppColors.green,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  const _HeroMiniStat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: AppColors.lime,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
    ],
  );
}

class _CourseHoursCard extends StatelessWidget {
  const _CourseHoursCard({required this.tasks, required this.colors});
  final List<TaskItem> tasks;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final totals = <String, int>{};
    for (final task in tasks) {
      totals.update(
        task.course,
        (value) => value + task.minutesSpent,
        ifAbsent: () => task.minutesSpent,
      );
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (entries.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.line),
        ),
        child: const Text(
          'Las horas registradas se organizarán aquí por curso.',
          style: TextStyle(color: AppColors.muted, fontSize: 12),
        ),
      );
    }
    final maxMinutes = math.max(1, entries.first.value).toInt();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.take(4).length; i++) ...[
            _CourseBar(
              name: entries[i].key,
              minutes: entries[i].value,
              maxMinutes: maxMinutes,
              color: colors[i % colors.length],
            ),
            if (i != entries.take(4).length - 1) const SizedBox(height: 15),
          ],
        ],
      ),
    );
  }
}

class _WeeklyStudyChart extends StatelessWidget {
  const _WeeklyStudyChart({required this.tasks});

  final List<TaskItem> tasks;

  @override
  Widget build(BuildContext context) {
    final minutesByDay = List<int>.filled(7, 0);
    for (final task in tasks) {
      for (var day = 0; day < minutesByDay.length; day++) {
        minutesByDay[day] += task.minutesByDayThisWeek[day];
      }
    }
    final maxMinutes = math
        .max(
          1,
          minutesByDay.reduce((left, right) => left > right ? left : right),
        )
        .toDouble();
    final totalMinutes = minutesByDay.fold<int>(0, (sum, value) => sum + value);
    final todayIndex = DateTime.now().weekday - 1;
    const days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    const dayNames = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 17, 18, 15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tu semana',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Horas registradas por día',
                      style: TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Text(
                _formatHours(totalMinutes),
                style: const TextStyle(
                  color: AppColors.green,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var day = 0; day < days.length; day++)
                  Expanded(
                    child: Tooltip(
                      message:
                          '${dayNames[day]}: ${_formatDuration(minutesByDay[day])}',
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SizedBox(
                            height: 17,
                            child: FittedBox(
                              child: Text(
                                minutesByDay[day] == 0
                                    ? ' '
                                    : minutesByDay[day] >= 60
                                    ? '${minutesByDay[day] ~/ 60}h'
                                    : '${minutesByDay[day]}m',
                                style: const TextStyle(
                                  color: AppColors.muted,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          SizedBox(
                            height: 82,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Container(
                                width: 20,
                                height: minutesByDay[day] == 0
                                    ? 4
                                    : 82 * minutesByDay[day] / maxMinutes,
                                decoration: BoxDecoration(
                                  color: day == todayIndex
                                      ? AppColors.green
                                      : AppColors.green.withValues(alpha: .34),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            days[day],
                            style: TextStyle(
                              color: day == todayIndex
                                  ? AppColors.ink
                                  : AppColors.muted,
                              fontSize: 10,
                              fontWeight: day == todayIndex
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseBar extends StatelessWidget {
  const _CourseBar({
    required this.name,
    required this.minutes,
    required this.maxMinutes,
    required this.color,
  });
  final String name;
  final int minutes;
  final int maxMinutes;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
            Text(
              _formatDuration(minutes),
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (minutes / maxMinutes).clamp(0.0, 1.0).toDouble(),
            minHeight: 7,
            backgroundColor: AppColors.paper,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Container(
            width: 47,
            height: 47,
            decoration: BoxDecoration(
              color: AppColors.mint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: AppColors.green),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.coral.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, color: AppColors.coral),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: AppColors.ink, fontSize: 12),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Reintentar')),
      ],
    ),
  );
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final cardWidth = width < 570 ? (width - 14) / 2 : (width - 28) / 3;
      return Column(
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [
              for (var i = 0; i < 3; i++)
                _SkeletonBlock(width: cardWidth, height: 122),
            ],
          ),
          const SizedBox(height: 20),
          const _SkeletonBlock(width: double.infinity, height: 176),
          const SizedBox(height: 18),
          const _SkeletonBlock(width: double.infinity, height: 190),
          const SizedBox(height: 22),
          for (var i = 0; i < 2; i++) ...[
            const _SkeletonBlock(width: double.infinity, height: 90),
            const SizedBox(height: 12),
          ],
        ],
      );
    },
  );
}

class _SkeletonBlock extends StatelessWidget {
  const _SkeletonBlock({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(21),
      border: Border.all(color: AppColors.line),
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          FractionallySizedBox(
            widthFactor: .72,
            child: Container(
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.paper,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TaskDraft {
  const _TaskDraft({
    required this.title,
    required this.course,
    this.notes,
    this.dueDate,
    this.estimatedMinutes,
  });
  final String title;
  final String course;
  final String? notes;
  final DateTime? dueDate;
  final int? estimatedMinutes;
}

class _TaskFormDialog extends StatefulWidget {
  const _TaskFormDialog({required this.courses});

  final List<String> courses;

  @override
  State<_TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<_TaskFormDialog> {
  static const _createCourseOption = '__create_course__';
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _course = TextEditingController();
  final _notes = TextEditingController();
  final _estimate = TextEditingController();
  String? _selectedCourse;
  bool _creatingCourse = false;
  DateTime? _dueDate;

  @override
  void dispose() {
    _title.dispose();
    _course.dispose();
    _notes.dispose();
    _estimate.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Elige la fecha de entrega',
    );
    if (selected != null) setState(() => _dueDate = selected);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final estimate = _estimate.text.trim().isEmpty
        ? null
        : (double.parse(_estimate.text.trim().replaceAll(',', '.')) * 60)
              .round();
    Navigator.pop(
      context,
      _TaskDraft(
        title: _title.text.trim(),
        course: widget.courses.isEmpty || _creatingCourse
            ? _course.text.trim()
            : _selectedCourse!.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        dueDate: _dueDate,
        estimatedMinutes: estimate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text(
        'Nueva tarea',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 430,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _title,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: '¿Qué tienes que hacer?',
                  prefixIcon: Icon(Icons.edit_note_rounded),
                ),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Escribe el nombre de la tarea.'
                    : null,
              ),
              const SizedBox(height: 12),
              if (widget.courses.isEmpty || _creatingCourse)
                Column(
                  children: [
                    TextFormField(
                      controller: _course,
                      maxLength: 80,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Curso o materia',
                        prefixIcon: Icon(Icons.menu_book_rounded),
                      ),
                      validator: (value) => (value?.trim().isEmpty ?? true)
                          ? 'Indica el curso.'
                          : null,
                    ),
                    if (widget.courses.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            _creatingCourse = false;
                            _course.clear();
                          }),
                          icon: const Icon(Icons.list_alt_rounded, size: 18),
                          label: const Text('Elegir un curso guardado'),
                        ),
                      ),
                  ],
                )
              else
                DropdownButtonFormField<String>(
                  initialValue: _selectedCourse,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Curso o materia',
                    prefixIcon: Icon(Icons.menu_book_rounded),
                  ),
                  items: [
                    for (final course in widget.courses)
                      DropdownMenuItem(value: course, child: Text(course)),
                    const DropdownMenuItem(
                      value: _createCourseOption,
                      child: Row(
                        children: [
                          Icon(Icons.add_rounded),
                          SizedBox(width: 8),
                          Text('Agregar un curso'),
                        ],
                      ),
                    ),
                  ],
                  validator: (value) => value == null
                      ? 'Selecciona un curso o agrega uno nuevo.'
                      : null,
                  onChanged: (value) {
                    if (value == _createCourseOption) {
                      setState(() {
                        _creatingCourse = true;
                        _selectedCourse = null;
                      });
                    } else {
                      setState(() => _selectedCourse = value);
                    }
                  },
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Detalles (opcional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _estimate,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Tiempo estimado en horas (opcional)',
                  prefixIcon: Icon(Icons.timelapse_rounded),
                  hintText: 'Ej. 2.5',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final number = double.tryParse(
                    value.trim().replaceAll(',', '.'),
                  );
                  if (number == null || number < 0 || number > 500) {
                    return 'Ingresa un número entre 0 y 500.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Fecha de entrega (opcional)',
                    prefixIcon: Icon(Icons.calendar_month_rounded),
                  ),
                  child: Text(
                    _dueDate == null
                        ? 'Sin fecha'
                        : DateFormat('d MMMM y', 'es').format(_dueDate!),
                    style: TextStyle(
                      color: _dueDate == null ? AppColors.muted : AppColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _save, child: const Text('Guardar tarea')),
      ],
    );
  }
}

class _TimeDraft {
  const _TimeDraft({required this.minutes, this.note});
  final int minutes;
  final String? note;
}

class _TimeLogDialog extends StatefulWidget {
  const _TimeLogDialog({required this.taskTitle});
  final String taskTitle;

  @override
  State<_TimeLogDialog> createState() => _TimeLogDialogState();
}

class _TimeLogDialogState extends State<_TimeLogDialog> {
  final _formKey = GlobalKey<FormState>();
  final _hours = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _hours.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final minutes = (double.parse(_hours.text.trim().replaceAll(',', '.')) * 60)
        .round();
    Navigator.pop(
      context,
      _TimeDraft(
        minutes: minutes,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text(
        'Registrar tiempo',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 390,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.taskTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _hours,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Duración en horas',
                  prefixIcon: Icon(Icons.timer_outlined),
                  hintText: 'Ej. 1.5',
                ),
                validator: (value) {
                  final number = double.tryParse(
                    (value ?? '').trim().replaceAll(',', '.'),
                  );
                  if (number == null || number <= 0 || number > 24) {
                    return 'Ingresa un tiempo mayor a 0 y hasta 24 horas.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: '¿Qué avanzaste? (opcional)',
                  prefixIcon: Icon(Icons.sticky_note_2_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Guardar sesión'),
        ),
      ],
    );
  }
}

String _dueDateLabel(TaskItem task, DateTime now) {
  final due = task.dueDate!;
  final dueDay = DateTime(due.year, due.month, due.day);
  final today = DateTime(now.year, now.month, now.day);
  final daysUntil = dueDay.difference(today).inDays;
  final date = DateFormat('d MMM', 'es').format(due);
  if (task.isCompleted) return 'Entrega · $date';
  if (daysUntil < 0) return 'Vencida · $date';
  if (daysUntil == 0) return 'Vence hoy · $date';
  if (daysUntil == 1) return 'Vence mañana · $date';
  if (daysUntil <= 7) return 'Vence en $daysUntil días · $date';
  return 'Entrega · $date';
}

String _formatHours(int minutes) {
  final hours = minutes ~/ 60;
  final remainder = minutes % 60;
  if (hours == 0) return '${remainder}m';
  return remainder == 0 ? '${hours}h' : '${hours}h ${remainder}m';
}

String _formatDuration(int minutes) {
  if (minutes == 0) return '0 min';
  final hours = minutes ~/ 60;
  final remaining = minutes % 60;
  if (hours == 0) return '$remaining min';
  if (remaining == 0) return '$hours h';
  return '$hours h $remaining min';
}

Color _courseColor(String course) {
  const palette = [
    AppColors.green,
    AppColors.lilac,
    AppColors.orange,
    Color(0xFF508D94),
    AppColors.coral,
  ];
  return palette[course.toLowerCase().hashCode.abs() % palette.length];
}
