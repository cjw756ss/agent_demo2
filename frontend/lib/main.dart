import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const ManusWorkbenchApp());
}

class ManusWorkbenchApp extends StatelessWidget {
  const ManusWorkbenchApp({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF143642);
    const accent = Color(0xFFE76F51);
    const mist = Color(0xFFF5F1E8);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Manus Workbench',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: mist,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.light,
          primary: ink,
          secondary: accent,
          surface: Colors.white,
        ),
        textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'Georgia',
          bodyColor: ink,
          displayColor: ink,
        ),
      ),
      home: const WorkbenchPage(),
    );
  }
}

class WorkbenchPage extends StatefulWidget {
  const WorkbenchPage({super.key});

  @override
  State<WorkbenchPage> createState() => _WorkbenchPageState();
}

class _WorkbenchPageState extends State<WorkbenchPage> {
  final _backendUrlController = TextEditingController(
    text: 'http://127.0.0.1:8000',
  );
  final _promptController = TextEditingController(
    text:
        'Build a Manus-style onboarding flow for a LangGraph agent product that targets developers.',
  );
  final _contextController = TextEditingController(
    text:
        'The product uses multiple OpenAI-compatible models and should feel premium, autonomous, and execution-oriented.',
  );

  BackendHealth? _health;
  ModelCatalog? _catalog;
  RunResponse? _runResponse;
  bool _loadingBackend = false;
  bool _running = false;
  String? _error;
  String? _selectedProfileId;
  final Map<String, String?> _roleSelections = {
    'planner': null,
    'executor': null,
    'critic': null,
    'reporter': null,
  };

  @override
  void initState() {
    super.initState();
    _loadBackendData();
  }

  @override
  void dispose() {
    _backendUrlController.dispose();
    _promptController.dispose();
    _contextController.dispose();
    super.dispose();
  }

  Future<void> _loadBackendData() async {
    setState(() {
      _loadingBackend = true;
      _error = null;
    });

    final baseUrl = _backendUrlController.text.trim();
    try {
      final healthResponse = await http.get(Uri.parse('$baseUrl/api/health'));
      final modelsResponse = await http.get(Uri.parse('$baseUrl/api/models'));

      if (healthResponse.statusCode >= 400) {
        throw Exception('Failed to load health: ${healthResponse.body}');
      }
      if (modelsResponse.statusCode >= 400) {
        throw Exception('Failed to load models: ${modelsResponse.body}');
      }

      final health = BackendHealth.fromJson(
        jsonDecode(healthResponse.body) as Map<String, dynamic>,
      );
      final catalog = ModelCatalog.fromJson(
        jsonDecode(modelsResponse.body) as Map<String, dynamic>,
      );

      setState(() {
        _health = health;
        _catalog = catalog;
        _loadingBackend = false;
        _selectedProfileId = catalog.routingProfiles.isNotEmpty
            ? catalog.routingProfiles.first.id
            : null;
        final defaults = _selectedProfileId == null
            ? catalog.roleModels
            : catalog.routingProfiles.first.roleModels;
        _roleSelections.updateAll(
          (role, _) => defaults[role] ?? catalog.defaultModel,
        );
      });
    } catch (error) {
      setState(() {
        _loadingBackend = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _runTask() async {
    final prompt = _promptController.text.trim();
    if (prompt.isEmpty) {
      setState(() {
        _error = 'Prompt cannot be empty.';
      });
      return;
    }

    setState(() {
      _running = true;
      _error = null;
    });

    final baseUrl = _backendUrlController.text.trim();
    final payload = <String, dynamic>{
      'prompt': prompt,
      'context': _contextController.text.trim(),
      'routing_profile': _selectedProfileId,
      'planner_model': _roleSelections['planner'],
      'executor_model': _roleSelections['executor'],
      'critic_model': _roleSelections['critic'],
      'reporter_model': _roleSelections['reporter'],
    };

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/runs'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(payload),
      );

      if (response.statusCode >= 400) {
        throw Exception(response.body);
      }

      setState(() {
        _runResponse = RunResponse.fromJson(
          jsonDecode(response.body) as Map<String, dynamic>,
        );
        _running = false;
      });
    } catch (error) {
      setState(() {
        _running = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF5F1E8), Color(0xFFE9F0F4), Color(0xFFF8E0D7)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -120,
              right: -80,
              child: _GlowOrb(
                color: const Color(0xFFEAAC8B).withValues(alpha: 0.34),
                size: 280,
              ),
            ),
            Positioned(
              left: -90,
              bottom: 40,
              child: _GlowOrb(
                color: const Color(0xFF4F6D7A).withValues(alpha: 0.18),
                size: 260,
              ),
            ),
            SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 1120;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(context),
                        const SizedBox(height: 24),
                        compact
                            ? Column(
                                children: [
                                  _buildComposerColumn(context),
                                  const SizedBox(height: 18),
                                  _buildWorkspaceColumn(context),
                                ],
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 11,
                                    child: _buildComposerColumn(context),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 13,
                                    child: _buildWorkspaceColumn(context),
                                  ),
                                ],
                              ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final health = _health;
    final statusColor = health?.ok == true
        ? const Color(0xFF2A9D8F)
        : const Color(0xFFE76F51);

    return _Panel(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF143642),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'MANUS WORKBENCH',
                  style: TextStyle(
                    color: Colors.white,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.24),
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  health == null
                      ? 'Backend unknown'
                      : health.ok
                      ? 'Backend ready'
                      : 'Backend degraded',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_catalog != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.74),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${_catalog!.availableModels.length} models available',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            'Autonomous workspace for a LangGraph-powered Manus experience.',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Run one task, let the planner split it, let the executor work it, and keep role-model routing visible enough that your product feels deliberate instead of generic.',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: const Color(0xFF335C67),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposerColumn(BuildContext context) {
    return Column(
      children: [
        _buildConnectionPanel(),
        const SizedBox(height: 18),
        _buildTaskPanel(context),
        const SizedBox(height: 18),
        _buildModelPanel(context),
      ],
    );
  }

  Widget _buildWorkspaceColumn(BuildContext context) {
    return Column(
      children: [
        _buildRunOverview(context),
        const SizedBox(height: 18),
        _buildPlanPanel(context),
        const SizedBox(height: 18),
        _buildStepResultsPanel(context),
        const SizedBox(height: 18),
        _buildArtifactsPanel(context),
      ],
    );
  }

  Widget _buildConnectionPanel() {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Backend Connection'),
          const SizedBox(height: 12),
          TextField(
            controller: _backendUrlController,
            decoration: const InputDecoration(
              labelText: 'Backend URL',
              hintText: 'http://127.0.0.1:8000',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              FilledButton.tonalIcon(
                onPressed: _loadingBackend ? null : _loadBackendData,
                icon: const Icon(Icons.sync),
                label: Text(_loadingBackend ? 'Refreshing...' : 'Refresh'),
              ),
              const SizedBox(width: 12),
              if (_health != null)
                Expanded(
                  child: Text(
                    _health!.ok
                        ? 'Default model: ${_health!.defaultModel}'
                        : 'Missing packages: ${_health!.missingPackages.join(', ')}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF335C67),
                    ),
                  ),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                color: Color(0xFFB00020),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTaskPanel(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Task Composer'),
          const SizedBox(height: 8),
          const Text(
            'Give the agent a real objective, not a generic prompt. Manus feels best when the requested output is concrete.',
            style: TextStyle(color: Color(0xFF335C67), height: 1.4),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _promptController,
            minLines: 4,
            maxLines: 7,
            decoration: const InputDecoration(
              labelText: 'Prompt',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _contextController,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Context',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: _running ? null : _runTask,
                icon: Icon(_running ? Icons.hourglass_top : Icons.play_arrow),
                label: Text(_running ? 'Running...' : 'Run Task'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  _promptController.text =
                      'Design the first-run experience for a Manus-style coding assistant that uses planner, executor, critic, and reporter roles.';
                  _contextController.text =
                      'The product should feel premium and operational, with visible progress, model routing, and deliverable cards.';
                },
                icon: const Icon(Icons.auto_awesome),
                label: const Text('Load Sample'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModelPanel(BuildContext context) {
    final catalog = _catalog;
    final available = catalog?.availableModels ?? const <String>[];

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Role Model Routing'),
          const SizedBox(height: 8),
          const Text(
            'This is the part that makes the product feel orchestrated instead of monolithic: planning, execution, critique, and delivery can each be routed to different models.',
            style: TextStyle(color: Color(0xFF335C67), height: 1.4),
          ),
          if (catalog != null && catalog.routingProfiles.isNotEmpty) ...[
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: catalog.routingProfiles
                  .map(
                    (profile) => _RoutingProfileCard(
                      profile: profile,
                      selected: profile.id == _selectedProfileId,
                      onApply: () {
                        setState(() {
                          _selectedProfileId = profile.id;
                          _roleSelections.updateAll(
                            (role, _) =>
                                profile.roleModels[role] ??
                                catalog.defaultModel,
                          );
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 18),
          for (final role in _roleSelections.keys) ...[
            _RolePicker(
              label: role,
              selectedValue: _roleSelections[role],
              options: available,
              onChanged: (value) {
                setState(() {
                  _selectedProfileId = null;
                  _roleSelections[role] = value;
                });
              },
            ),
            const SizedBox(height: 14),
          ],
          if (catalog != null && catalog.aliases.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: catalog.aliases
                  .map(
                    (alias) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFD7E3EA)),
                      ),
                      child: Text(
                        '${alias.label}: ${alias.value}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRunOverview(BuildContext context) {
    final run = _runResponse;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Run Overview'),
          const SizedBox(height: 18),
          if (run == null)
            const Text(
              'No run yet. Once you execute a task, this panel will show the title, active routing, and generated delivery.',
              style: TextStyle(color: Color(0xFF335C67), height: 1.45),
            )
          else ...[
            Text(
              run.title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _MetricChip(label: 'Status', value: run.status),
                _MetricChip(label: 'Steps', value: '${run.plan.length}'),
                _MetricChip(
                  label: 'Artifacts',
                  value: '${run.artifacts.length}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: run.selectedModels.entries
                  .map((entry) => _Badge(text: '${entry.key}: ${entry.value}'))
                  .toList(),
            ),
            const SizedBox(height: 18),
            Text(
              run.finalResponse,
              style: const TextStyle(
                fontSize: 15,
                height: 1.55,
                color: Color(0xFF23414B),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanPanel(BuildContext context) {
    final plan = _runResponse?.plan ?? const <PlanStepData>[];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Execution Plan'),
          const SizedBox(height: 16),
          if (plan.isEmpty)
            const Text(
              'The planner output will appear here as a visible sequence of goals.',
              style: TextStyle(color: Color(0xFF335C67)),
            )
          else
            for (var index = 0; index < plan.length; index++) ...[
              _PlanTile(index: index + 1, step: plan[index]),
              if (index != plan.length - 1) const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _buildStepResultsPanel(BuildContext context) {
    final results = _runResponse?.stepResults ?? const <StepResultData>[];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Execution Notes'),
          const SizedBox(height: 16),
          if (results.isEmpty)
            const Text(
              'Completed step outputs will stack here so the run feels inspectable, not magical.',
              style: TextStyle(color: Color(0xFF335C67)),
            )
          else
            for (final result in results) ...[
              _ResultCard(result: result),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }

  Widget _buildArtifactsPanel(BuildContext context) {
    final artifacts = _runResponse?.artifacts ?? const <ArtifactData>[];
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Deliverables'),
          const SizedBox(height: 16),
          if (artifacts.isEmpty)
            const Text(
              'The reporter role can output summary cards, notes, or structured artifacts for the UI to render.',
              style: TextStyle(color: Color(0xFF335C67)),
            )
          else
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: artifacts
                  .map(
                    (artifact) => SizedBox(
                      width: 280,
                      child: _ArtifactCard(artifact: artifact),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(22)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.76),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFD9E3E8)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140D1B1E),
            blurRadius: 30,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0.0)],
          ),
        ),
      ),
    );
  }
}

class _RolePicker extends StatelessWidget {
  const _RolePicker({
    required this.label,
    required this.selectedValue,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String? selectedValue;
  final List<String> options;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      initialValue: options.contains(selectedValue) ? selectedValue : null,
      decoration: InputDecoration(
        labelText: label[0].toUpperCase() + label.substring(1),
      ),
      items: options
          .map(
            (option) => DropdownMenuItem<String>(
              value: option,
              child: Text(option, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _RoutingProfileCard extends StatelessWidget {
  const _RoutingProfileCard({
    required this.profile,
    required this.selected,
    required this.onApply,
  });

  final RoutingProfileData profile;
  final bool selected;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: selected ? const Color(0xFF143642) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? const Color(0xFF143642) : const Color(0xFFD9E3E8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            profile.label,
            style: TextStyle(
              color: selected ? Colors.white : const Color(0xFF143642),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            profile.description,
            style: TextStyle(
              color: selected ? Colors.white70 : const Color(0xFF335C67),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.tonal(
            onPressed: onApply,
            style: FilledButton.styleFrom(
              backgroundColor: selected
                  ? Colors.white.withValues(alpha: 0.16)
                  : Colors.white,
              foregroundColor: selected
                  ? Colors.white
                  : const Color(0xFF143642),
            ),
            child: Text(selected ? 'Active' : 'Apply'),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD8E2E8)),
      ),
      child: RichText(
        text: TextSpan(
          style: DefaultTextStyle.of(context).style,
          children: [
            TextSpan(
              text: '$label ',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF55727D),
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.index, required this.step});

  final int index;
  final PlanStepData step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFDFCF9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE6E0D8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0xFF143642),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  step.objective,
                  style: const TextStyle(
                    color: Color(0xFF335C67),
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _Badge(text: step.role),
                    if (step.toolHint != null && step.toolHint!.isNotEmpty)
                      _Badge(text: step.toolHint!),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final StepResultData result;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD9E3E8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  result.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              _Badge(text: result.role),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            result.output,
            style: const TextStyle(color: Color(0xFF23414B), height: 1.5),
          ),
          if (result.toolUsed != null && result.toolUsed!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Tool hint: ${result.toolUsed}',
              style: const TextStyle(
                color: Color(0xFF55727D),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArtifactCard extends StatelessWidget {
  const _ArtifactCard({required this.artifact});

  final ArtifactData artifact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBF4), Color(0xFFF5F7FA)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE1E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  artifact.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
              _Badge(text: artifact.kind),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            artifact.content,
            style: const TextStyle(height: 1.5, color: Color(0xFF23414B)),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF143642).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF143642),
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class BackendHealth {
  const BackendHealth({
    required this.ok,
    required this.status,
    required this.missingPackages,
    required this.defaultModel,
  });

  final bool ok;
  final String status;
  final List<String> missingPackages;
  final String defaultModel;

  factory BackendHealth.fromJson(Map<String, dynamic> json) {
    return BackendHealth(
      ok: json['ok'] as bool? ?? false,
      status: json['status'] as String? ?? 'degraded',
      missingPackages: (json['missing_packages'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      defaultModel: json['default_model'] as String? ?? '',
    );
  }
}

class ModelAliasData {
  const ModelAliasData({
    required this.key,
    required this.label,
    required this.value,
    required this.source,
  });

  final String key;
  final String label;
  final String value;
  final String source;

  factory ModelAliasData.fromJson(Map<String, dynamic> json) {
    return ModelAliasData(
      key: json['key'] as String? ?? '',
      label: json['label'] as String? ?? '',
      value: json['value'] as String? ?? '',
      source: json['source'] as String? ?? '',
    );
  }
}

class ModelCatalog {
  const ModelCatalog({
    required this.defaultModel,
    required this.roleModels,
    required this.availableModels,
    required this.aliases,
    required this.routingProfiles,
  });

  final String defaultModel;
  final Map<String, String> roleModels;
  final List<String> availableModels;
  final List<ModelAliasData> aliases;
  final List<RoutingProfileData> routingProfiles;

  factory ModelCatalog.fromJson(Map<String, dynamic> json) {
    final roleModelsRaw = json['role_models'] as Map<String, dynamic>? ?? {};
    return ModelCatalog(
      defaultModel: json['default_model'] as String? ?? '',
      roleModels: roleModelsRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      availableModels: (json['available_models'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(),
      aliases: (json['aliases'] as List<dynamic>? ?? const [])
          .map((item) => ModelAliasData.fromJson(item as Map<String, dynamic>))
          .toList(),
      routingProfiles: (json['routing_profiles'] as List<dynamic>? ?? const [])
          .map(
            (item) => RoutingProfileData.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class RoutingProfileData {
  const RoutingProfileData({
    required this.id,
    required this.label,
    required this.description,
    required this.roleModels,
  });

  final String id;
  final String label;
  final String description;
  final Map<String, String> roleModels;

  factory RoutingProfileData.fromJson(Map<String, dynamic> json) {
    final roleModelsRaw = json['role_models'] as Map<String, dynamic>? ?? {};
    return RoutingProfileData(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      description: json['description'] as String? ?? '',
      roleModels: roleModelsRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
    );
  }
}

class RunResponse {
  const RunResponse({
    required this.runId,
    required this.title,
    required this.status,
    required this.selectedModels,
    required this.plan,
    required this.stepResults,
    required this.artifacts,
    required this.finalResponse,
  });

  final String runId;
  final String title;
  final String status;
  final Map<String, String> selectedModels;
  final List<PlanStepData> plan;
  final List<StepResultData> stepResults;
  final List<ArtifactData> artifacts;
  final String finalResponse;

  factory RunResponse.fromJson(Map<String, dynamic> json) {
    final selectedModelsRaw =
        json['selected_models'] as Map<String, dynamic>? ?? {};
    return RunResponse(
      runId: json['run_id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      status: json['status'] as String? ?? '',
      selectedModels: selectedModelsRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
      plan: (json['plan'] as List<dynamic>? ?? const [])
          .map((item) => PlanStepData.fromJson(item as Map<String, dynamic>))
          .toList(),
      stepResults: (json['step_results'] as List<dynamic>? ?? const [])
          .map((item) => StepResultData.fromJson(item as Map<String, dynamic>))
          .toList(),
      artifacts: (json['artifacts'] as List<dynamic>? ?? const [])
          .map((item) => ArtifactData.fromJson(item as Map<String, dynamic>))
          .toList(),
      finalResponse: json['final_response'] as String? ?? '',
    );
  }
}

class PlanStepData {
  const PlanStepData({
    required this.id,
    required this.title,
    required this.objective,
    required this.role,
    required this.toolHint,
  });

  final String id;
  final String title;
  final String objective;
  final String role;
  final String? toolHint;

  factory PlanStepData.fromJson(Map<String, dynamic> json) {
    return PlanStepData(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      objective: json['objective'] as String? ?? '',
      role: json['role'] as String? ?? '',
      toolHint: json['tool_hint'] as String?,
    );
  }
}

class StepResultData {
  const StepResultData({
    required this.stepId,
    required this.title,
    required this.role,
    required this.status,
    required this.output,
    required this.toolUsed,
  });

  final String stepId;
  final String title;
  final String role;
  final String status;
  final String output;
  final String? toolUsed;

  factory StepResultData.fromJson(Map<String, dynamic> json) {
    return StepResultData(
      stepId: json['step_id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      role: json['role'] as String? ?? '',
      status: json['status'] as String? ?? '',
      output: json['output'] as String? ?? '',
      toolUsed: json['tool_used'] as String?,
    );
  }
}

class ArtifactData {
  const ArtifactData({
    required this.kind,
    required this.title,
    required this.content,
  });

  final String kind;
  final String title;
  final String content;

  factory ArtifactData.fromJson(Map<String, dynamic> json) {
    return ArtifactData(
      kind: json['kind'] as String? ?? '',
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
    );
  }
}
