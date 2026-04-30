import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class FotoGrid extends StatelessWidget {
  final List<String> fotos;
  final VoidCallback? onAdd;
  final void Function(int index)? onRemove;
  final bool readOnly;

  const FotoGrid({
    super.key,
    required this.fotos,
    this.onAdd,
    this.onRemove,
    this.readOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = fotos.length + (readOnly ? 0 : 1);
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
      ),
      itemCount: items,
      itemBuilder: (context, index) {
        if (!readOnly && index == fotos.length) {
          return _AddButton(onTap: onAdd);
        }
        return _FotoThumb(
          path: fotos[index],
          onRemove: readOnly ? null : () => onRemove?.call(index),
          onTap: () => _showFullscreen(context, index),
        );
      },
    );
  }

  void _showFullscreen(BuildContext context, int startIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FotoViewer(fotos: fotos, initialIndex: startIndex),
      ),
    );
  }
}

class _FotoThumb extends StatelessWidget {
  final String path;
  final VoidCallback? onRemove;
  final VoidCallback onTap;

  const _FotoThumb({required this.path, this.onRemove, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isRemote = path.startsWith('http://') || path.startsWith('https://');
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: (kIsWeb || isRemote)
                ? Image.network(
                    path,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  )
                : Image.file(
                    File(path),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: Colors.grey.shade200,
                      child: const Icon(Icons.broken_image, color: Colors.grey),
                    ),
                  ),
          ),
          if (onRemove != null)
            Positioned(
              top: 2,
              right: 2,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(2),
                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback? onTap;
  const _AddButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.4),
            width: 1.5,
            style: BorderStyle.solid,
          ),
          borderRadius: BorderRadius.circular(8),
          color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_a_photo,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 4),
            Text(
              'Foto',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FotoViewer extends StatefulWidget {
  final List<String> fotos;
  final int initialIndex;
  const _FotoViewer({required this.fotos, required this.initialIndex});

  @override
  State<_FotoViewer> createState() => _FotoViewerState();
}

class _FotoViewerState extends State<_FotoViewer> {
  late final PageController _ctrl;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _ctrl = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_current + 1} / ${widget.fotos.length}'),
      ),
      body: PageView.builder(
        controller: _ctrl,
        onPageChanged: (i) => setState(() => _current = i),
        itemCount: widget.fotos.length,
        itemBuilder: (context, index) => InteractiveViewer(
          child: Center(
            child: kIsWeb || widget.fotos[index].startsWith('http')
                ? Image.network(
                    widget.fotos[index],
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image, color: Colors.white),
                  )
                : Image.file(
                    File(widget.fotos[index]),
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        const Icon(Icons.broken_image, color: Colors.white),
                  ),
          ),
        ),
      ),
    );
  }
}
