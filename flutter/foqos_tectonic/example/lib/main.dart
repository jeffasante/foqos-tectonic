import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:foqos_tectonic/foqos_tectonic.dart';
import 'package:printing/printing.dart';

const sampleDocument = r'''
\documentclass{article}
\usepackage{amsmath,amssymb}
\begin{document}
\section*{Offline Tectonic from Flutter}
This PDF was compiled entirely on the device.
\[
  \int_0^1 x^2\,dx = \frac{1}{3}
\]
\end{document}
''';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const CompilerScreen(),
    );
  }
}

class CompilerScreen extends StatefulWidget {
  const CompilerScreen({super.key});

  @override
  State<CompilerScreen> createState() => _CompilerScreenState();
}

class _CompilerScreenState extends State<CompilerScreen> {
  final controller = TextEditingController(text: sampleDocument);
  Uint8List? pdf;
  String? error;
  bool compiling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => compile());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> compile() async {
    setState(() {
      compiling = true;
      error = null;
    });
    try {
      final result = await FoqosTectonic.compile(controller.text);
      if (!mounted) return;
      debugPrint('FOQOS_TECTONIC_EXAMPLE_OK bytes=${result.length}');
      setState(() => pdf = result);
    } catch (exception) {
      if (!mounted) return;
      debugPrint('FOQOS_TECTONIC_EXAMPLE_FAILED $exception');
      setState(() {
        pdf = null;
        error = exception.toString();
      });
    } finally {
      if (mounted) setState(() => compiling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Foqos Tectonic Example')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: controller,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  textAlignVertical: TextAlignVertical.top,
                  style: const TextStyle(fontFamily: 'monospace'),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    labelText: 'Complete LaTeX document',
                    alignLabelWithHint: true,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: compiling ? null : compile,
                  child: Text(compiling ? 'Compiling' : 'Compile offline'),
                ),
              ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SelectableText(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (pdf != null) ...[
                const SizedBox(height: 12),
                Expanded(
                  flex: 3,
                  child: PdfPreview(
                    build: (_) async => pdf!,
                    allowPrinting: true,
                    allowSharing: true,
                    canChangePageFormat: false,
                    pdfFileName: 'tectonic-example.pdf',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
