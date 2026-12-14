import "package:auto_route/auto_route.dart";
import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:intl/intl.dart";
import "package:local_journal/providers/entry.dart";
import "package:local_journal/providers/entry_main_image.dart";
import "package:local_journal/providers/image.dart";
import "package:local_journal/router.gr.dart";
import "package:local_journal/widgets/entry_card_template.dart";
import "package:local_journal/widgets/error_card.dart";
import "package:riverpod_annotation/experimental/scope.dart";
import "package:substring_highlight/substring_highlight.dart";

@Dependencies([EntryNotifier, entryMainImage])
class EntryCard extends ConsumerWidget {
  final DateTime entryDt;
  final String? searchText;

  const EntryCard({super.key, required this.entryDt, this.searchText});

  void _redirectToEntry(BuildContext context) {
    context.pushRoute(EntryEditorRoute(dt: entryDt));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(entryProvider(entryDt));
    final image = ref.watch(
      entryMainImageProvider(entryDt, QualityLevel.thumbnailLarge),
    );

    return GestureDetector(
      onTap: () => _redirectToEntry(context),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(left: 20, right: 20, top: 5),
        padding: const EdgeInsets.only(bottom: 5),
        child: IntrinsicHeight(
          child: Stack(
            alignment: Alignment.center,
            children: [
              EntryCardTemplate(),
              switch (entry) {
                AsyncError(:final error, :final stackTrace) => ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (_) =>
                        ErrorCard(error: error, stackTrace: stackTrace),
                  ),
                  child: Text("Error"),
                ),
                AsyncData(:final value) => Column(
                  children: [
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IntrinsicHeight(
                                  child: Stack(
                                    children: [
                                      Text(
                                        "\n\n",
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyLarge,
                                      ),
                                      SubstringHighlight(
                                        text: value.body,
                                        term: searchText ?? "",
                                        textStyle:
                                            Theme.of(context)
                                                .textTheme
                                                .bodyLarge ??
                                            DefaultTextStyle.of(context).style,
                                        textStyleHighlight:
                                            (Theme.of(context)
                                                        .textTheme
                                                        .bodyLarge ??
                                                    DefaultTextStyle.of(context)
                                                        .style)
                                                .copyWith(
                                                  backgroundColor:
                                                      Theme.of(context)
                                                          .colorScheme
                                                          .primaryContainer,
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onPrimaryContainer,
                                                ),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Spacer(),
                                Text(
                                  "${DateFormat("HH:mm E dd MMMM").format(entryDt)}${value.tags.isNotEmpty ? " - " : ""}${value.tags.join(", ")}",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelMedium
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          switch (image) {
                            AsyncData(value: final imageBytes)
                                when imageBytes != null =>
                              Padding(
                                padding: const EdgeInsetsGeometry.only(
                                  left: 4.0,
                                ),
                                child: SizedBox.square(
                                  dimension: 80,
                                  child: ClipRRect(
                                    borderRadius: const BorderRadius.all(
                                      Radius.circular(4.0),
                                    ),
                                    child: Image.memory(
                                      imageBytes,
                                      fit: BoxFit.cover,
                                      frameBuilder:
                                          (
                                            context,
                                            child,
                                            frame,
                                            _,
                                          ) => frame == null
                                          ? const Center(
                                              child:
                                                  CircularProgressIndicator(),
                                            )
                                          : child,
                                    ),
                                  ),
                                ),
                              ),
                            _ => SizedBox.shrink(),
                          },
                        ],
                      ),
                    ),
                  ],
                ),
                _ => const Center(child: CircularProgressIndicator()),
              },
            ],
          ),
        ),
      ),
    );
  }
}
