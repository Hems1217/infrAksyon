import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/incident_model.dart';
import 'app_theme.dart';

/// Shared synchronized Road Damage classification fields used by both:
/// 1. Map Tab -> "Report Road Damage" camera modal
/// 2. My Report Tab -> "+ New Report" form
class RoadDamageClassificationSection extends StatelessWidget {
  final String selectedRoadType;
  final String selectedDamageType;
  final String selectedDistressType;
  final bool showAllDistresses;
  final TextEditingController lengthCtrl;
  final TextEditingController widthCtrl;
  final TextEditingController notesCtrl;
  final String computedQuantitySummary;
  final ValueChanged<String> onRoadTypeChanged;
  final ValueChanged<String> onDamageTypeChanged;
  final ValueChanged<String> onDistressTypeChanged;
  final VoidCallback onToggleShowAllDistresses;

  const RoadDamageClassificationSection({
    super.key,
    required this.selectedRoadType,
    required this.selectedDamageType,
    required this.selectedDistressType,
    required this.showAllDistresses,
    required this.lengthCtrl,
    required this.widthCtrl,
    required this.notesCtrl,
    required this.computedQuantitySummary,
    required this.onRoadTypeChanged,
    required this.onDamageTypeChanged,
    required this.onDistressTypeChanged,
    required this.onToggleShowAllDistresses,
  });

  @override
  Widget build(BuildContext context) {
    final defects = RoadDamageCatalog.defectsForRoadType(selectedRoadType);
    final allForRoad =
        RoadDamageCatalog.allDistressesForRoadType(selectedRoadType);
    final distressOptions = showAllDistresses
        ? allForRoad
        : RoadDamageCatalog.recommendedDistressesFor(
            selectedDamageType,
            roadType: selectedRoadType,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Choose Road Type: Concrete Road vs Asphalt Road
        Text(
          '1. Select Kind of Road',
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: RoadDamageCatalog.roadTypes.map((type) {
            final selected = selectedRoadType == type;
            final isConcrete = type == RoadDamageCatalog.concreteRoad;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: isConcrete ? 6 : 0,
                  left: isConcrete ? 0 : 6,
                ),
                child: GestureDetector(
                  onTap: () => onRoadTypeChanged(type),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primaryOrange.withValues(alpha: 0.08)
                          : AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? AppColors.primaryOrange
                            : AppColors.subtleBorder,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isConcrete
                              ? Icons.grid_view_rounded
                              : Icons.edit_road_rounded,
                          size: 19,
                          color: selected
                              ? AppColors.primaryOrange
                              : AppColors.mutedSlate,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            type,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? AppColors.primaryOrange
                                  : AppColors.charcoal,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // 2. Primary Damage Choice for Concrete or Asphalt
        Text(
          '2. $selectedRoadType Damage Type',
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: defects.map((defect) {
            final selected = selectedDamageType == defect;
            return ChoiceChip(
              label: Text(defect),
              selected: selected,
              onSelected: (_) => onDamageTypeChanged(defect),
              selectedColor: AppColors.primaryOrange,
              backgroundColor: AppColors.inputFill,
              labelStyle: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.pureWhite : AppColors.charcoal,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: selected
                      ? AppColors.primaryOrange
                      : AppColors.subtleBorder,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),

        // 3. Distress Classification
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '3. Select Distress Classification',
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.charcoal,
                ),
              ),
            ),
            TextButton(
              onPressed: onToggleShowAllDistresses,
              child: Text(
                showAllDistresses
                    ? 'Filter by defect'
                    : 'Show all (${allForRoad.length})',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryOrange,
                ),
              ),
            ),
          ],
        ),
        Container(
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.subtleBorder),
          ),
          child: Column(
            children: distressOptions.map((distress) {
              final selected = selectedDistressType == distress;
              return InkWell(
                onTap: () => onDistressTypeChanged(distress),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primaryOrange.withValues(alpha: 0.08)
                        : Colors.transparent,
                    border: const Border(
                      bottom: BorderSide(
                        color: AppColors.subtleBorder,
                        width: 0.7,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: selected
                            ? AppColors.primaryOrange
                            : AppColors.placeholderGray,
                        size: 19,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          distress,
                          style: GoogleFonts.inter(
                            fontSize: 13.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected
                                ? AppColors.primaryOrange
                                : AppColors.charcoal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 18),

        // 4. Quantity (Measure of Distress: Length / Width)
        Text(
          '4. Quantity (Measure of Distress)',
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Enter the estimated Length and/or Width of the road distress in meters.',
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.mutedSlate,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: lengthCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Length (m)',
                  hintText: 'e.g. 2.5',
                  prefixIcon: Icon(Icons.straighten_rounded, size: 19),
                ),
                validator: (v) {
                  final l = double.tryParse((v ?? '').trim());
                  final w = double.tryParse(widthCtrl.text.trim());
                  if ((l == null || l <= 0) && (w == null || w <= 0)) {
                    return 'Required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: widthCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Width (m)',
                  hintText: 'e.g. 1.2',
                  prefixIcon: Icon(Icons.swap_horiz_rounded, size: 19),
                ),
              ),
            ),
          ],
        ),
        if (computedQuantitySummary.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: AppColors.primaryOrange.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Computed Quantity: $computedQuantitySummary',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryOrange,
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        TextFormField(
          controller: notesCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText:
                'Optional landmark or additional notes (e.g. near barangay hall)...',
          ),
        ),
      ],
    );
  }
}

String formatQuantitySummary(String lengthText, String widthText) {
  final l = double.tryParse(lengthText.trim());
  final w = double.tryParse(widthText.trim());
  if (l != null && l > 0 && w != null && w > 0) {
    final area = l * w;
    return 'L: ${l.toStringAsFixed(2)} m × W: ${w.toStringAsFixed(2)} m (${area.toStringAsFixed(2)} sq.m)';
  }
  if (l != null && l > 0) {
    return 'Length: ${l.toStringAsFixed(2)} m';
  }
  if (w != null && w > 0) {
    return 'Width: ${w.toStringAsFixed(2)} m';
  }
  return '';
}

double computeNumericMeasure(String lengthText, String widthText) {
  final l = double.tryParse(lengthText.trim()) ?? 0;
  final w = double.tryParse(widthText.trim()) ?? 0;
  if (l > 0 && w > 0) {
    final area = l * w;
    return area >= l && area >= w ? area : (l > w ? l : w);
  }
  if (l > 0) return l;
  if (w > 0) return w;
  return 0;
}
