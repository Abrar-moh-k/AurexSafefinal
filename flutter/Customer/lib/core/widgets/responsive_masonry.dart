import 'package:flutter/material.dart';

class ResponsiveMasonry extends StatelessWidget {
  const ResponsiveMasonry({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.padding = EdgeInsets.zero,
    this.spacing = 12,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsets padding;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900 ? 2 : 1;
        if (columns == 1) {
          return Padding(
            padding: padding,
            child: Column(
              children: [
                for (var index = 0; index < itemCount; index++) ...[
                  itemBuilder(context, index),
                  if (index < itemCount - 1) SizedBox(height: spacing),
                ],
              ],
            ),
          );
        }

        final columnItems = List.generate(columns, (_) => <Widget>[]);
        for (var index = 0; index < itemCount; index++) {
          columnItems[index % columns].add(itemBuilder(context, index));
        }

        return Padding(
          padding: padding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var column = 0; column < columns; column++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: column == 0 ? spacing / 2 : 0, left: column == 1 ? spacing / 2 : 0),
                    child: Column(
                      children: [
                        for (var index = 0; index < columnItems[column].length; index++) ...[
                          columnItems[column][index],
                          if (index < columnItems[column].length - 1) SizedBox(height: spacing),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
