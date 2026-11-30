import 'package:material_ui/material_ui.dart';

import 'feasibility_runner.dart';

void main() {
  runApp(const FeasibilityApp());
}

class FeasibilityApp extends StatelessWidget {
  const FeasibilityApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hisaab Feasibility',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7C4DFF)),
        useMaterial3: true,
      ),
      home: const FeasibilityHomePage(),
    );
  }
}

class FeasibilityHomePage extends StatefulWidget {
  const FeasibilityHomePage({super.key});

  @override
  State<FeasibilityHomePage> createState() => _FeasibilityHomePageState();
}

class _FeasibilityHomePageState extends State<FeasibilityHomePage> {
  FeasibilityReport? _report;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _runChecks();
  }

  Future<void> _runChecks() async {
    try {
      final dir = await FeasibilityRunner.getDefaultTempDir();
      final report = await FeasibilityRunner.run(tempDir: dir);
      if (mounted) {
        setState(() => _report = report);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    return Scaffold(
      appBar: AppBar(title: const Text('Hisaab Feasibility')),
      body: _error != null
          ? Center(child: Text('Error: $_error'))
          : report == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  report.allPassed ? 'ALL PASSED' : 'FAILURES DETECTED',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final c in report.checks)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        c.passed ? Icons.check_circle : Icons.error,
                        color: c.passed ? Colors.green : Colors.red,
                      ),
                      title: Text(c.name),
                      subtitle: Text(c.detail),
                    ),
                  ),
              ],
            ),
    );
  }
}
