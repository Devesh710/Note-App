import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const NotesApp());
}

// ─── Constants ───────────────────────────────────────────────────────────────

final String _geminiApiKey = dotenv.env['Gemini_API'] ?? '';
const String _geminiUrl =
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-3-flash-preview:generateContent';

// ─── App ─────────────────────────────────────────────────────────────────────

class NotesApp extends StatelessWidget {
  const NotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Notes',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF5F6368),
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF8F9FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 1,
          titleTextStyle: TextStyle(
            color: Color(0xFF202124),
            fontSize: 22,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
          ),
          iconTheme: IconThemeData(color: Color(0xFF5F6368)),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: Color(0xFFFFFFFF),
          foregroundColor: Color(0xFF202124),
          elevation: 3,
          shape: CircleBorder(),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFE0E0E0)),
          ),
          color: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF1F3F4),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: Color(0xFF1A73E8), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          hintStyle: const TextStyle(
            color: Color(0xFF9AA0A6),
            fontWeight: FontWeight.w400,
          ),
        ),
        dialogTheme: DialogThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      home: const NotesHomePage(),
    );
  }
}

// ─── Data Model ──────────────────────────────────────────────────────────────

class Note {
  String name;
  String title;
  String content;

  Note({required this.name, this.title = '', this.content = ''});

  Map<String, dynamic> toJson() => {
    'name': name,
    'title': title,
    'content': content,
  };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
    name: json['name'] as String,
    title: json['title'] as String? ?? '',
    content: json['content'] as String? ?? '',
  );
}

// ─── Gemini API Service ──────────────────────────────────────────────────────

class GeminiService {
  static Future<String> generate(String prompt) async {
    final response = await http.post(
      Uri.parse(_geminiUrl),
      headers: {
        'x-goog-api-key': _geminiApiKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
      }),
    );

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = json['candidates'] as List<dynamic>?;
      if (candidates != null && candidates.isNotEmpty) {
        final parts = candidates[0]['content']['parts'] as List<dynamic>?;
        if (parts != null && parts.isNotEmpty) {
          return parts[0]['text'] as String;
        }
      }
      return 'No response generated.';
    } else {
      throw Exception(
        'Gemini API error ${response.statusCode}: ${response.body}',
      );
    }
  }
}

// ─── Home Page ───────────────────────────────────────────────────────────────

class NotesHomePage extends StatefulWidget {
  const NotesHomePage({super.key});

  @override
  State<NotesHomePage> createState() => _NotesHomePageState();
}

class _NotesHomePageState extends State<NotesHomePage> {
  final List<Note> _notes = [];

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  // ── Local Storage ─────────────────────────────────────────────────────────

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString('notes');
    if (jsonString != null) {
      final List<dynamic> decoded = jsonDecode(jsonString);
      setState(() {
        _notes.clear();
        _notes.addAll(
          decoded.map((e) => Note.fromJson(e as Map<String, dynamic>)),
        );
      });
    }
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = jsonEncode(_notes.map((n) => n.toJson()).toList());
    await prefs.setString('notes', jsonString);
  }

  // ── Add Note Dialog ──────────────────────────────────────────────────────

  void _showAddNoteDialog() {
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text(
            'New note',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w500,
              color: Color(0xFF202124),
            ),
          ),
          content: SizedBox(
            width: 320,
            child: TextField(
              controller: textController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'Enter note name'),
              onSubmitted: (_) {
                _addNote(textController.text, ctx);
              },
            ),
          ),
          actionsPadding: const EdgeInsets.only(
            bottom: 16,
            left: 16,
            right: 16,
          ),
          actions: [
            Center(
              child: FilledButton(
                onPressed: () => _addNote(textController.text, ctx),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF1A73E8),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
                child: const Text('Done'),
              ),
            ),
          ],
        );
      },
    );
  }

  void _addNote(String name, BuildContext dialogContext) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      _notes.add(Note(name: trimmed, title: trimmed));
    });
    _saveNotes();
    Navigator.of(dialogContext).pop();
  }

  // ── AI Note Dialog ───────────────────────────────────────────────────────

  void _showAiDialog() {
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF4285F4), Color(0xFFAB47BC)],
                ).createShader(bounds),
                child: const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Generate with AI',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF202124),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 320,
            child: TextField(
              controller: textController,
              autofocus: true,
              maxLines: 4,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Enter a topic or rough text…',
              ),
              onSubmitted: (_) {
                _generateAiNote(textController.text, ctx);
              },
            ),
          ),
          actionsPadding: const EdgeInsets.only(
            bottom: 16,
            left: 16,
            right: 16,
          ),
          actions: [
            Center(
              child: FilledButton.icon(
                onPressed: () => _generateAiNote(textController.text, ctx),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Generate'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8E24AA),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _generateAiNote(
    String prompt,
    BuildContext dialogContext,
  ) async {
    final trimmed = prompt.trim();
    if (trimmed.isEmpty) return;

    // Close the input dialog
    Navigator.of(dialogContext).pop();

    // Show loading indicator
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF8E24AA)),
                SizedBox(height: 16),
                Text(
                  'Generating with AI…',
                  style: TextStyle(fontSize: 15, color: Color(0xFF5F6368)),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final generatedText = await GeminiService.generate(trimmed);

      // Dismiss loading
      if (mounted) Navigator.of(context).pop();

      // Create a note from the AI response
      setState(() {
        _notes.add(
          Note(name: 'AI: $trimmed', title: trimmed, content: generatedText),
        );
      });
      _saveNotes();
    } catch (e) {
      // Dismiss loading
      if (mounted) Navigator.of(context).pop();

      // Show error
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to generate: $e'),
            backgroundColor: const Color(0xFFD93025),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        );
      }
    }
  }

  // ── Open Note ────────────────────────────────────────────────────────────

  Future<void> _openNote(int index) async {
    final updatedNote = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => NoteDetailPage(note: _notes[index])),
    );

    if (updatedNote == 'deleted') {
      setState(() {
        _notes.removeAt(index);
      });
      _saveNotes();
    } else if (updatedNote != null && updatedNote is Note) {
      setState(() {
        _notes[index] = updatedNote;
      });
      _saveNotes();
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        centerTitle: false,
        actions: [
          // AI ✨ button in the app bar
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _showAiDialog,
              icon: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF4285F4), Color(0xFFAB47BC)],
                ).createShader(bounds),
                child: const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              label: const Text(
                'AI',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF8E24AA),
                ),
              ),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFF3E5F5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
              ),
            ),
          ),
        ],
      ),
      body: _notes.isEmpty ? _buildEmptyState() : _buildNotesList(),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddNoteDialog,
        tooltip: 'Add note',
        child: const Icon(Icons.add, size: 28),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lightbulb_outline_rounded,
            size: 80,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            'Notes you add appear here',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotesList() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.3,
        ),
        itemCount: _notes.length,
        itemBuilder: (context, index) {
          return _buildNoteCard(index);
        },
      ),
    );
  }

  Widget _buildNoteCard(int index) {
    final note = _notes[index];
    final isAiNote = note.name.startsWith('AI: ');

    return GestureDetector(
      onTap: () => _openNote(index),
      child: Card(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    note.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF202124),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (note.content.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Expanded(
                      child: Text(
                        note.content,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF5F6368),
                          height: 1.4,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Small AI badge on AI-generated cards
            if (isAiNote)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E5F5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '✨ AI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF8E24AA),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Detail Page ─────────────────────────────────────────────────────────────

class NoteDetailPage extends StatefulWidget {
  final Note note;

  const NoteDetailPage({super.key, required this.note});

  @override
  State<NoteDetailPage> createState() => _NoteDetailPageState();
}

class _NoteDetailPageState extends State<NoteDetailPage> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note.title);
    _contentController = TextEditingController(text: widget.note.content);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _goBack() {
    final updatedNote = Note(
      name: widget.note.name,
      title: _titleController.text,
      content: _contentController.text,
    );
    Navigator.of(context).pop(updatedNote);
  }

  Future<void> _confirmDelete() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete note?'),
        content: const Text('Are you sure you want to delete this note?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      Navigator.of(context).pop('deleted');
    }
  }

  void _showAiRewriteDialog() {
    final textController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Row(
            children: [
              ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF4285F4), Color(0xFFAB47BC)],
                ).createShader(bounds),
                child: const Icon(
                  Icons.auto_awesome,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'AI Rewrite',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF202124),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 320,
            child: TextField(
              controller: textController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'e.g., "summarize this" or "make it professional"',
              ),
              onSubmitted: (_) {
                _rewriteNote(textController.text, ctx);
              },
            ),
          ),
          actionsPadding: const EdgeInsets.only(
            bottom: 16,
            left: 16,
            right: 16,
          ),
          actions: [
            Center(
              child: FilledButton.icon(
                onPressed: () => _rewriteNote(textController.text, ctx),
                icon: const Icon(Icons.auto_awesome, size: 18),
                label: const Text('Rewrite'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8E24AA),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _rewriteNote(
    String instruction,
    BuildContext dialogContext,
  ) async {
    final trimmed = instruction.trim();
    if (trimmed.isEmpty) return;

    Navigator.of(dialogContext).pop();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Color(0xFF8E24AA)),
                SizedBox(height: 16),
                Text(
                  'AI is rewriting…',
                  style: TextStyle(fontSize: 15, color: Color(0xFF5F6368)),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final prompt =
          "Instruction: $trimmed\n\nCurrent Content:\n${_contentController.text}\n\nPlease rewrite the content as per the instruction. Return ONLY the rewritten text.";
      final rewrittenText = await GeminiService.generate(prompt);

      if (mounted) Navigator.of(context).pop();

      setState(() {
        _contentController.text = rewrittenText;
      });
    } catch (e) {
      if (mounted) Navigator.of(context).pop();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to rewrite: $e'),
            backgroundColor: const Color(0xFFD93025),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _goBack,
            tooltip: 'Back',
          ),
          title: const Text('Edit Note'),
          centerTitle: false,
          actions: [
            // AI Rewrite button
            IconButton(
              icon: ShaderMask(
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [Color(0xFF4285F4), Color(0xFFAB47BC)],
                ).createShader(bounds),
                child: const Icon(Icons.auto_awesome, color: Colors.white),
              ),
              onPressed: _showAiRewriteDialog,
              tooltip: 'AI Rewrite',
            ),
            // Delete button
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Color(0xFFD93025)),
              onPressed: _confirmDelete,
              tooltip: 'Delete',
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            children: [
              // Title field
              TextField(
                controller: _titleController,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w400,
                  color: Color(0xFF202124),
                ),
                decoration: InputDecoration(
                  hintText: 'Title',
                  filled: false,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  hintStyle: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey.shade400,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE0E0E0)),
              const SizedBox(height: 8),
              // Content field
              TextField(
                controller: _contentController,
                maxLines: null,
                minLines: 15,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF3C4043),
                  height: 1.6,
                ),
                decoration: InputDecoration(
                  hintText: 'Note',
                  filled: false,
                  border: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  hintStyle: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey.shade400,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
