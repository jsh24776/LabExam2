import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Labexam2_Regidor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
      ),
      home: const TodoPage(),
    );
  }
}

/// Central place for colors so the design stays consistent.
class AppColors {
  static const background = Color(0xFFF7F9FC);
  static const primary = Color(0xFF0E6A85);
  static const field = Color(0xFFEFF3F6);
  static const danger = Color(0xFFE05252);
  static const muted = Color(0xFF6B7280);
}

class TodoPage extends StatefulWidget {
  const TodoPage({super.key});

  @override
  State<TodoPage> createState() => _TodoPageState();
}

class _TodoPageState extends State<TodoPage> {
  final TextEditingController _controller = TextEditingController();

  // Reference to the "tasks" collection inside the Todo Firebase project.
  final CollectionReference<Map<String, dynamic>> _tasks =
      FirebaseFirestore.instance.collection('tasks');

  static const int _maxLength = 100;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ---------- Helpers ----------

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Input validation: returns an error message, or null if the text is valid.
  String? _validate(String text) {
    if (text.isEmpty) return 'Task cannot be empty.';
    if (text.length > _maxLength) {
      return 'Task must be $_maxLength characters or less.';
    }
    return null;
  }

  // ---------- CREATE ----------

  Future<void> _addTask() async {
    final text = _controller.text.trim();
    final error = _validate(text);
    if (error != null) {
      _showMessage(error);
      return;
    }

    try {
      await _tasks.add({
        'title': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _controller.clear();
      FocusScope.of(context).unfocus();
    } catch (e) {
      _showMessage('Failed to add task: $e');
    }
  }

  // ---------- UPDATE ----------

  Future<void> _editTask(String id, String currentTitle) async {
    // The dialog owns (and disposes) its own controller, which avoids
    // disposing it while the closing animation is still running.
    final newTitle = await showDialog<String>(
      context: context,
      builder: (context) => _EditTaskDialog(
        initialTitle: currentTitle,
        maxLength: _maxLength,
      ),
    );

    if (newTitle == null) return; // dialog cancelled

    final error = _validate(newTitle);
    if (error != null) {
      _showMessage(error);
      return;
    }

    try {
      await _tasks.doc(id).update({'title': newTitle});
    } catch (e) {
      _showMessage('Failed to update task: $e');
    }
  }

  // ---------- DELETE ----------

  Future<void> _deleteTask(String id) async {
    try {
      await _tasks.doc(id).delete();
    } catch (e) {
      _showMessage('Failed to delete task: $e');
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Labexam2_Regidor',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 22),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            _buildInputRow(),
            const SizedBox(height: 16),
            Expanded(child: _buildTaskList()),
          ],
        ),
      ),
    );
  }

  /// TextField + Add button
  Widget _buildInputRow() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _addTask(),
            decoration: InputDecoration(
              hintText: 'Add a new task...',
              filled: true,
              fillColor: AppColors.field,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 58,
          height: 58,
          child: FilledButton(
            onPressed: _addTask,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Icon(Icons.add, size: 28, color: Colors.white),
          ),
        ),
      ],
    );
  }

  /// READ: StreamBuilder listens to Firestore and rebuilds automatically.
  Widget _buildTaskList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _tasks.orderBy('createdAt').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(
            child: Text('No tasks yet. Add one above!',
                style: TextStyle(color: AppColors.muted)),
          );
        }

        return ListView.separated(
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final title = (doc.data()['title'] ?? '') as String;
            return _buildTaskCard(doc.id, title);
          },
        );
      },
    );
  }

  /// One task card with Edit and Delete buttons.
  Widget _buildTaskCard(String id, String title) {
    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 15)),
            ),
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined, color: AppColors.muted),
              onPressed: () => _editTask(id, title),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              onPressed: () => _deleteTask(id),
            ),
          ],
        ),
      ),
    );
  }
}

/// Edit dialog as its own StatefulWidget so the controller's lifecycle
/// is tied to the dialog itself.
class _EditTaskDialog extends StatefulWidget {
  final String initialTitle;
  final int maxLength;

  const _EditTaskDialog({
    required this.initialTitle,
    required this.maxLength,
  });

  @override
  State<_EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<_EditTaskDialog> {
  late final TextEditingController _editController;

  @override
  void initState() {
    super.initState();
    _editController = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _editController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Task'),
      content: TextField(
        controller: _editController,
        autofocus: true,
        maxLength: widget.maxLength,
        decoration: const InputDecoration(hintText: 'Update your task'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
          onPressed: () =>
              Navigator.pop(context, _editController.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}