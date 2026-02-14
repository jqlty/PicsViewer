import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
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

class HighResViewer extends StatefulWidget {
  const HighResViewer({super.key});

  @override
  State<HighResViewer> createState() => _HighResViewerState();
}

class _HighResViewerState extends State<HighResViewer> {
  Uint8List? imageBytes;
  String? loadError;
  bool get isLoading => imageBytes == null && loadError == null;

  @override
  void initState() {
    super.initState();
    _loadImg();
  }

  Future<void> _loadImg() async {
    // 【请修改这里！】换成你电脑上一张真实的高清大图路径
    const path = "/Users/liujiaqi/Downloads/sfk_WPPrint_12k_art__.jpg";
    try {
      final bytes = await api.loadImageOptimized(path: path);
      if (mounted) setState(() {
        imageBytes = bytes;
        loadError = null;
      });
    } catch (e, st) {
      if (mounted) setState(() {
        loadError = '加载失败: $e\n\n请确认：\n1. 文件存在: $path\n2. 已执行 cargo build --release（在 rust_lib 目录）';
        imageBytes = null;
      });
      debugPrint('loadImageOptimized error: $e\n$st');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Rust + Flutter 高性能查看器")),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : loadError != null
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
                          onPressed: () {
                            setState(() => loadError = null);
                            _loadImg();
                          },
                          child: const Text('重试'),
                        ),
                      ],
                    ),
                  ),
                )
              : Center(
              child: InteractiveViewer(
                maxScale: 10,
                child: Image.memory(
                  imageBytes!,
                  filterQuality: FilterQuality.high, // 开启高质量缩放
                ),
              ),
            ),
    );
  }
}
