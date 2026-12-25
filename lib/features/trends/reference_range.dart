/// Numeric reference-range parsing used by trends, the timeline, and summaries.
class ReferenceRange {
  const ReferenceRange._(
    this.min,
    this.max,
    this.minInclusive,
    this.maxInclusive,
  );

  const ReferenceRange.infinite({
    double? min,
    double? max,
    bool minInclusive = true,
    bool maxInclusive = true,
  }) : this._(min, max, minInclusive, maxInclusive);

  final double? min;
  final double? max;
  final bool minInclusive;
  final bool maxInclusive;

  static final RegExp _rangePattern = RegExp(
    r'^\s*(?<minOpen><=|>=|<|>)?\s*(?<min>-?\d+(?:\.\d+)?)\s*(?:-|–|—|to)\s*(?<maxOpen><=|>=|<|>)?\s*(?<max>-?\d+(?:\.\d+)?)',
  );

  static final RegExp _singlePattern = RegExp(
    r'^\s*(?<open><=|>=|<|>)\s*(?<value>-?\d+(?:\.\d+)?)',
  );

  /// Parses strings such as "12.0 – 15.5 g/dL", "< 200 mg/dL", or
  /// ">= 40 %". Returns null for non-numeric text such as "Negative".
  static ReferenceRange? parse(String? text) {
    final value = text?.trim();
    if (value == null || value.isEmpty) return null;
    if (RegExp(
      r'negative|positive|not detected',
      caseSensitive: false,
    ).hasMatch(value)) {
      return null;
    }

    final range = _rangePattern.firstMatch(value);
    if (range != null) {
      final minOpen = range.group(1);
      final min = double.parse(range.group(2)!);
      final maxOpen = range.group(3);
      final max = double.parse(range.group(4)!);
      final minInclusive = minOpen == null || minOpen == '>=';
      final maxInclusive = maxOpen == null || maxOpen == '<=';
      return ReferenceRange._(
        min <= max ? min : max,
        min <= max ? max : min,
        minInclusive,
        maxInclusive,
      );
    }

    final single = _singlePattern.firstMatch(value);
    if (single != null) {
      final open = single.group(1)!;
      final parsed = double.parse(single.group(2)!);
      return switch (open) {
        '<=' => ReferenceRange.infinite(max: parsed, maxInclusive: true),
        '>=' => ReferenceRange.infinite(min: parsed, minInclusive: true),
        '<' => ReferenceRange.infinite(max: parsed, maxInclusive: false),
        _ => ReferenceRange.infinite(min: parsed, minInclusive: false),
      };
    }

    return null;
  }

  bool contains(double value) {
    if (!value.isFinite) return false;
    if (min != null) {
      if (minInclusive) {
        if (value < min!) return false;
      } else if (value <= min!) {
        return false;
      }
    }
    if (max != null) {
      if (maxInclusive) {
        if (value > max!) return false;
      } else if (value >= max!) {
        return false;
      }
    }
    return true;
  }

  bool get isNumeric => min != null || max != null;
}
