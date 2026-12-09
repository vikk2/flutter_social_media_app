import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaifinn_mobile/config/neumorphic.dart';
import 'package:kaifinn_mobile/config/text_styles.dart';

const Color _kBrandBlue = Color(0xFF00003C);

class NeuTabBar extends StatelessWidget {
  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const NeuTabBar({
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return NeuInset(
      radius: 26,
      depth: 5,
      padding: const EdgeInsets.all(5),
      child: Row(
        children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: NeuTabPill(
                label: labels[i],
                selected: i == selectedIndex,
                onTap: () => onSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

class NeuTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const NeuTabPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: selected
          ? neuCard(radius: 22, distance: 3, blur: 7)
          : const BoxDecoration(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            child: Text(
              label,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: selected ? _kBrandBlue : kTextMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
