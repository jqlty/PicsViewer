import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'bridge_generated.dart';

// 初始化 Rust 接口
final _dylib = Platform.isMacOS
    ? DynamicLibrary.executable() // macOS 静态链接方式
    : DynamicLibrary.open('rust_lib.dll'); // Windows 动态链接方式

final api = RustLibImpl(_dylib);

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: const HighResViewer(),
    );
  }
}

class PrevImageIntent extends Intent {
  const PrevImageIntent();
}

class NextImageIntent extends Intent {
  const NextImageIntent();
}

class HighResViewer extends StatefulWidget {
  const HighResViewer({super.key});

  @override
  State<HighResViewer> createState() => _HighResViewerState();
}

class _HighResViewerState extends State<HighResViewer> {
  List<String> imagePaths = [];
  int currentIndex = 0;
  Uint8List? imageBytes;
  String? loadError;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;
    final paths = result.files
        .map((f) => f.path)
        .where((p) => p != null && p.isNotEmpty)
        .cast<String>()
        .toList();
    if (paths.isEmpty) return;
    if (mounted) {
      setState(() {
        imagePaths = paths;
        currentIndex = 0;
        loadError = null;
      });
      _loadImageAt(0);
    }
  }

  Future<void> _loadImageAt(int index) async {
    if (index < 0 || index >= imagePaths.length) return;
    final path = imagePaths[index];
    if (mounted) setState(() {
      isLoading = true;
      loadError = null;
    });
    try {
      final bytes = await api.loadImageOptimized(path: path);
      if (mounted) setState(() {
        imageBytes = bytes;
        loadError = null;
        isLoading = false;
      });
    } catch (e, st) {
      if (mounted) setState(() {
        loadError = '加载失败: $e\n\n文件: $path';
        imageBytes = null;
        isLoading = false;
      });
      debugPrint('loadImageOptimized error: $e\n$st');
    }
  }

  void _goPrev() {
    if (imagePaths.isEmpty || currentIndex <= 0) return;
    setState(() => currentIndex--);
    _loadImageAt(currentIndex);
  }

  void _goNext() {
    if (imagePaths.isEmpty || currentIndex >= imagePaths.length - 1) return;
    setState(() => currentIndex++);
    _loadImageAt(currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final hasImages = imagePaths.isNotEmpty;
    final showLoading = hasImages && isLoading;
    final showError = hasImages && loadError != null;
    final showImage = hasImages && !isLoading && loadError == null && imageBytes != null;

    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        LogicalKeySet(LogicalKeyboardKey.arrowLeft): const PrevImageIntent(),
        LogicalKeySet(LogicalKeyboardKey.arrowRight): const NextImageIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          PrevImageIntent: CallbackAction<PrevImageIntent>(
            onInvoke: (_) {
              _goPrev();
              return null;
            },
          ),
          NextImageIntent: CallbackAction<NextImageIntent>(
            onInvoke: (_) {
              _goNext();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                hasImages
                    ? '图片 ${currentIndex + 1} / ${imagePaths.length}'
                    : 'Rust + Flutter 高性能查看器',
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.folder_open),
                  tooltip: '选择图片',
                  onPressed: _pickImages,
                ),
              ],
            ),
            body: imagePaths.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.photo_library_outlined, size: 64),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _pickImages,
                          icon: const Icon(Icons.add_photo_alternate),
                          label: const Text('选择图片'),
                        ),
                      ],
                    ),
                  )
                : showLoading
                    ? const Center(child: CircularProgressIndicator())
                    : showError
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.error_outline, size: 48, color: Colors.red),
                                  const SizedBox(height: 16),
                                  Text(loadError!, style: const TextStyle(fontSize: 14)),
                                  const SizedBox(height: 16),
                                  FilledButton(
                                    onPressed: () => _loadImageAt(currentIndex),
                                    child: const Text('重试'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: InteractiveViewer(
                                    maxScale: 10,
                                    child: Image.memory(
                                      imageBytes!,
                                      filterQuality: FilterQuality.high,
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8.0),
                                  child: Text(
                                    '← → 切换图片',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
          ),
        ),
      ),
    );
  }
}
