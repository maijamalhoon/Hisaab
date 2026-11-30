import 'dart:math' as math;

/// Supported currency specification for a user's vault.
///
/// One currency per user is selected at setup and cannot be relabelled once
/// financial records exist.
class CurrencySpec {
  const CurrencySpec({
    required this.code,
    required this.symbol,
    this.minorDigits = 2,
    this.indianGrouping = false,
  });

  final String code;
  final String symbol;
  final int minorDigits;
  final bool indianGrouping;

  static const pkr = CurrencySpec(
    code: 'PKR',
    symbol: 'Rs',
    minorDigits: 2,
    indianGrouping: true,
  );

  static const usd = CurrencySpec(code: 'USD', symbol: r'$', minorDigits: 2);
  static const eur = CurrencySpec(code: 'EUR', symbol: '€', minorDigits: 2);
  static const gbp = CurrencySpec(code: 'GBP', symbol: '£', minorDigits: 2);
  static const aed = CurrencySpec(code: 'AED', symbol: 'AED', minorDigits: 2);
  static const sar = CurrencySpec(code: 'SAR', symbol: 'SAR', minorDigits: 2);
  static const inr = CurrencySpec(
    code: 'INR',
    symbol: '₹',
    minorDigits: 2,
    indianGrouping: true,
  );

  static const supported = <CurrencySpec>[pkr, usd, eur, gbp, aed, sar, inr];

  static CurrencySpec byCode(String code) {
    final upper = code.trim().toUpperCase();
    return supported.firstWhere((c) => c.code == upper, orElse: () => pkr);
  }
}

enum MoneyParseErrorCode {
  empty,
  invalidFormat,
  tooManyDecimals,
  mustBePositive,
  negativeNotAllowed,
  outOfRange,
}

class MoneyParseException implements FormatException {
  const MoneyParseException(this.code, this.message, [this.source]);

  final MoneyParseErrorCode code;
  @override
  final String message;
  @override
  final Object? source;

  @override
  int? get offset => null;

  @override
  String toString() => 'MoneyParseException($code): $message';
}

/// Signed 64-bit bounds matching SQLite INTEGER and PostgreSQL BIGINT.
final BigInt kMinInt64 = BigInt.parse('-9223372036854775808');
final BigInt kMaxInt64 = BigInt.parse('9223372036854775807');

/// Strict parser and formatter for exact integer minor-unit arithmetic.
///
/// Never uses IEEE-754 floating-point arithmetic.
abstract final class MoneyCodec {
  static final RegExp _groupedIntPattern = RegExp(
    r'^(?:\d+|\d{1,3}(?:,\d{3})+|\d{1,2}(?:,\d{2})*,\d{3})$',
  );

  /// Parses a user-entered monetary string into exact minor units.
  static BigInt parseMinorUnits(
    String raw, {
    int minorDigits = 2,
    bool allowZero = false,
    bool allowNegative = false,
  }) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const MoneyParseException(
        MoneyParseErrorCode.empty,
        'Enter an amount.',
      );
    }

    var negative = false;
    var unsigned = trimmed;
    if (unsigned.startsWith('-')) {
      negative = true;
      unsigned = unsigned.substring(1);
    } else if (unsigned.startsWith('+')) {
      unsigned = unsigned.substring(1);
    }

    if (unsigned.isEmpty) {
      throw MoneyParseException(
        MoneyParseErrorCode.invalidFormat,
        'Enter a valid numeric amount.',
        raw,
      );
    }

    // Reject scientific notation, letters, multiple dots, or malformed tokens.
    final dotCount = '.'.allMatches(unsigned).length;
    if (dotCount > 1) {
      throw MoneyParseException(
        MoneyParseErrorCode.invalidFormat,
        'Use at most one decimal point.',
        raw,
      );
    }

    final parts = unsigned.split('.');
    final wholePart = parts[0];
    final fracPart = parts.length == 2 ? parts[1] : '';

    if (wholePart.isEmpty && fracPart.isEmpty) {
      throw MoneyParseException(
        MoneyParseErrorCode.invalidFormat,
        'Enter a valid numeric amount.',
        raw,
      );
    }

    if (wholePart.isNotEmpty && !_groupedIntPattern.hasMatch(wholePart)) {
      throw MoneyParseException(
        MoneyParseErrorCode.invalidFormat,
        'Check number formatting and commas.',
        raw,
      );
    }

    if (fracPart.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fracPart)) {
      throw MoneyParseException(
        MoneyParseErrorCode.invalidFormat,
        'Decimals must contain digits only.',
        raw,
      );
    }

    if (fracPart.length > minorDigits) {
      throw MoneyParseException(
        MoneyParseErrorCode.tooManyDecimals,
        'Enter at most $minorDigits decimal places.',
        raw,
      );
    }

    final normalizedWhole = wholePart.isEmpty
        ? '0'
        : wholePart.replaceAll(',', '');
    final paddedFrac = fracPart.padRight(minorDigits, '0');
    final combined = normalizedWhole + paddedFrac;

    var value = BigInt.parse(combined);
    if (negative && value != BigInt.zero) {
      value = -value;
    }

    if (value < kMinInt64 || value > kMaxInt64) {
      throw MoneyParseException(
        MoneyParseErrorCode.outOfRange,
        'Amount exceeds supported 64-bit range.',
        raw,
      );
    }

    if (!allowNegative && value < BigInt.zero) {
      throw MoneyParseException(
        MoneyParseErrorCode.negativeNotAllowed,
        'Amount cannot be negative here.',
        raw,
      );
    }

    if (!allowZero && value == BigInt.zero) {
      throw MoneyParseException(
        MoneyParseErrorCode.mustBePositive,
        'Amount must be greater than zero.',
        raw,
      );
    }

    return value;
  }

  /// Formats exact minor units into a full-precision display string.
  static String format(
    BigInt minor, {
    CurrencySpec spec = CurrencySpec.pkr,
    bool showPlus = false,
    bool includeCode = false,
    bool alwaysShowDecimals = false,
  }) {
    final isNeg = minor < BigInt.zero;
    final abs = minor.abs();
    final scale = BigInt.from(10).pow(spec.minorDigits);
    final whole = abs ~/ scale;
    final frac = abs % scale;

    final wholeGrouped = _groupDigits(
      whole.toString(),
      indianGrouping: spec.indianGrouping,
    );

    final showFrac =
        spec.minorDigits > 0 && (alwaysShowDecimals || frac != BigInt.zero);
    final fracStr = showFrac
        ? '.${frac.toString().padLeft(spec.minorDigits, '0')}'
        : '';

    final sign = isNeg ? '−' : (showPlus && minor > BigInt.zero ? '+' : '');
    final prefix = includeCode ? spec.code : spec.symbol;
    final spacer = prefix.length == 1 ? '' : ' ';
    return '$sign$prefix$spacer$wholeGrouped$fracStr';
  }

  /// Formats minor units as an exact decimal string for transport/input fields.
  static String toDecimalString(BigInt minor, {int minorDigits = 2}) {
    final isNeg = minor < BigInt.zero;
    final abs = minor.abs();
    if (minorDigits == 0) {
      return '${isNeg ? '-' : ''}$abs';
    }
    final scale = BigInt.from(10).pow(minorDigits);
    final whole = abs ~/ scale;
    final frac = abs % scale;
    final prefix = isNeg ? '-' : '';
    if (frac == BigInt.zero) {
      return '$prefix$whole';
    }
    var fracStr = frac.toString().padLeft(minorDigits, '0');
    fracStr = fracStr.replaceFirst(RegExp(r'0+$'), '');
    return '$prefix$whole.$fracStr';
  }

  /// Compact display formatting for overview cards ONLY; never used for math.
  static String formatCompact(
    BigInt minor, {
    CurrencySpec spec = CurrencySpec.pkr,
  }) {
    final isNeg = minor < BigInt.zero;
    final abs = minor.abs();
    final scale = BigInt.from(10).pow(spec.minorDigits);
    final whole = abs ~/ scale;
    final sign = isNeg ? '−' : '';
    final prefix = spec.symbol;
    final spacer = prefix.length == 1 ? '' : ' ';

    if (spec.indianGrouping) {
      final crore = BigInt.from(10000000);
      final lakh = BigInt.from(100000);
      if (whole >= crore) {
        return '$sign$prefix$spacer${_scaledTwoDecimals(abs, crore * scale)} Cr';
      }
      if (whole >= lakh) {
        return '$sign$prefix$spacer${_scaledTwoDecimals(abs, lakh * scale)} L';
      }
    } else {
      final million = BigInt.from(1000000);
      final thousand = BigInt.from(1000);
      if (whole >= million) {
        return '$sign$prefix$spacer${_scaledTwoDecimals(abs, million * scale)}M';
      }
      if (whole >= thousand * BigInt.from(10)) {
        return '$sign$prefix$spacer${_scaledTwoDecimals(abs, thousand * scale)}K';
      }
    }
    return format(minor, spec: spec);
  }

  static String _scaledTwoDecimals(BigInt numerator, BigInt divisor) {
    final scaled =
        (numerator * BigInt.from(100) + (divisor ~/ BigInt.two)) ~/ divisor;
    final whole = scaled ~/ BigInt.from(100);
    final rem = (scaled % BigInt.from(100)).toInt();
    if (rem == 0) return whole.toString();
    final frac = rem
        .toString()
        .padLeft(2, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '$whole.$frac';
  }

  static String _groupDigits(String digits, {required bool indianGrouping}) {
    if (digits.length <= 3) return digits;
    if (!indianGrouping) {
      final buf = StringBuffer();
      var count = 0;
      for (var i = digits.length - 1; i >= 0; i--) {
        if (count > 0 && count % 3 == 0) buf.write(',');
        buf.write(digits[i]);
        count++;
      }
      return buf.toString().split('').reversed.join();
    }
    final lastThree = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.add(rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      parts.add(rest);
    }
    return '${parts.reversed.join(',')},$lastThree';
  }

  /// Safe percentage integer (0..100+) in basis points (100.00% = 10000).
  static int ratioBasisPoints(BigInt numerator, BigInt denominator) {
    if (denominator <= BigInt.zero) return 0;
    final bps = (numerator * BigInt.from(10000)) ~/ denominator;
    return math.max(0, bps.toInt());
  }
}
