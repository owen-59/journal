import "package:flutter/material.dart";
import "package:local_journal/widgets/image_view.dart";

class ImagesList extends StatelessWidget {
  final DateTime entryDt;
  final List<String> names;
  final void Function(String) removeCallback;
  final void Function(String) renameCallback;

  const ImagesList({
    super.key,
    required this.entryDt,
    required this.names,
    required this.removeCallback,
    required this.renameCallback,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: names.length,
      itemBuilder: (_, index) => ImageView(
        entryDt: entryDt,
        name: names[index],
        removeCallback: () => removeCallback(names[index]),
        renameCallback: () => renameCallback(names[index]),
      ),
    );
  }
}
