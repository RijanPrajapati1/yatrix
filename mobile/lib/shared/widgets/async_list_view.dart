import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../app/theme/app_colors_ext.dart';
import '../../app/theme/app_dimensions.dart';
import 'app_error_widget.dart';

/// One place for every list screen's loading, error, empty and data states, so
/// they look and behave the same everywhere:
///
/// * **loading**: shimmering skeleton rows. They are the real row widget built
///   from `Model.skeleton()` data, so the placeholder always matches the layout.
/// * **error**: [AppErrorWidget] with a retry button.
/// * **empty**: the [empty] widget (usually an `EmptyState`). Pull-to-refresh
///   still works from it when [onRefresh] is set.
/// * **data**: the list, with pull-to-refresh when [onRefresh] is set.
///
/// Reshape the data first with `value.whenData(...)` (filtering, `feed.items`).
class AsyncListView<T> extends StatelessWidget {
  final AsyncValue<List<T>> value;

  /// Builds one row. Also used, with [skeletonItem] data, for the loading rows.
  final Widget Function(BuildContext context, T item) itemBuilder;

  /// Mock data for loading row [index]. Give each a distinct id: rows that
  /// use `ValueKey(item.id)` would otherwise share one key.
  final T Function(int index) skeletonItem;

  /// Shown when the list is empty.
  final Widget empty;

  final VoidCallback onRetry;

  /// Enables pull-to-refresh.
  final Future<void> Function()? onRefresh;

  final EdgeInsetsGeometry padding;
  final IndexedWidgetBuilder? separatorBuilder;
  final int skeletonCount;

  /// Shown above the rows once there is data (not while loading or empty).
  final Widget? header;

  /// Turns an error into the message shown to the user.
  final String Function(Object error)? errorText;

  const AsyncListView({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.skeletonItem,
    required this.empty,
    required this.onRetry,
    this.onRefresh,
    this.padding = const EdgeInsets.all(AppDimensions.spaceMd),
    this.separatorBuilder,
    this.skeletonCount = 5,
    this.header,
    this.errorText,
  });

  Widget _separator(BuildContext context, int index) =>
      separatorBuilder?.call(context, index) ?? const SizedBox(height: AppDimensions.spaceSm);

  Widget _refreshable(Widget child) =>
      onRefresh == null ? child : RefreshIndicator(onRefresh: onRefresh!, child: child);

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => Skeletonizer(
        enabled: true,
        // Themed here, not through an app-wide SkeletonizerConfig: an inherited
        // config above the Navigator crashed with "_dependents.isEmpty" when
        // dialogs opened and closed.
        effect: ShimmerEffect(
          baseColor: context.appColors.divider,
          highlightColor: context.appColors.surfaceAlt,
        ),
        child: ListView.separated(
          padding: padding,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: skeletonCount,
          separatorBuilder: _separator,
          itemBuilder: (context, index) => itemBuilder(context, skeletonItem(index)),
        ),
      ),
      error: (e, _) => AppErrorWidget(message: errorText?.call(e) ?? e.toString(), onRetry: onRetry),
      data: (items) {
        if (items.isEmpty) {
          // A scrollable, so pull-to-refresh also works from the empty state.
          return _refreshable(
            LayoutBuilder(
              builder: (context, constraints) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: constraints.hasBoundedHeight ? constraints.maxHeight : 360,
                    child: empty,
                  ),
                ],
              ),
            ),
          );
        }
        final offset = header == null ? 0 : 1;
        return _refreshable(
          ListView.separated(
            padding: padding,
            physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
            itemCount: items.length + offset,
            separatorBuilder: _separator,
            itemBuilder: (context, index) {
              if (header != null && index == 0) return header!;
              return itemBuilder(context, items[index - offset]);
            },
          ),
        );
      },
    );
  }
}
