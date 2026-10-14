/// Originally based on:
/// https://github.com/thitlwincoder/js_packer/blob/master/lib/js_packer.dart
///
/// Copyright (c) 2025 Thit Lwin
/// Licensed under the MIT License.
/// Modifications Copyright (c) 2026 Arsa
library;

/// js_packer.dart
///
/// This library provides functionality to detect and unpack JavaScript code
/// that has been packed using the popular 'p.a.c.k.e.r' obfuscation technique.
///
/// The main class, [JSPacker], allows you to:
///   - Detect if a given JavaScript string is packed using the
///  'eval(function(p,a,c,k,e,r|d)' pattern.
///   - Unpack the obfuscated JavaScript code back to its original form.
///
/// The [UnBase] class is a utility for decoding base-encoded strings used in
/// the packing process, supporting various radices and custom alphabets.
///
/// Example usage:
/// ```dart
/// final packer = JSPacker(packedJS);
/// if (packer.detect()) {
///   final unpacked = packer.unpack();
///   print(unpacked);
/// }
/// ```
class JSPacker {
  /// Creates a packer instance from the supplied JavaScript source.
  JSPacker(this.packedJS);

  /// The original JavaScript source to inspect and unpack.
  final String packedJS;

  /// Matches the function signature commonly used by Dean Edwards Packer.
  static final _detectPattern = RegExp(
    r'eval\s*\(\s*function\s*\(\s*p\s*,\s*a\s*,\s*c\s*,\s*k\s*,\s*e\s*,\s*(?:r|d)\b',
  );

  /// Extracts the payload, radix, symbol count, and symbol table.
  static final _packerPattern = RegExp(
    r"""}\s*\(\s*'((?:\\.|[^'\\])*)'\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*'((?:\\.|[^'\\])*)'\.split\('\|'\)""",
    dotAll: true,
  );

  /// Matches word-like tokens that may represent encoded symbol indexes.
  static final _tokenPattern = RegExp(r'\b\w+\b');

  /// Returns whether the source contains a recognizable Packer signature.
  ///
  /// This checks the wrapper pattern only; it does not guarantee that
  /// the source can be successfully unpacked.
  bool detect() => _detectPattern.hasMatch(packedJS);

  /// Attempts to unpack the JavaScript source.
  ///
  /// Returns the decoded payload on success, or `null` if the expected
  /// structure cannot be found or its encoding parameters are invalid.
  ///
  /// This method parses the packed source as text and does not execute it.
  String? unpack() {
    final match = _packerPattern.firstMatch(packedJS);
    if (match == null) return null;

    try {
      final payload = match.group(1)!;
      final radix = int.parse(match.group(2)!);
      final count = int.parse(match.group(3)!);
      final symbols = match.group(4)!.split('|');

      // Reject unsupported radices and inconsistent symbol tables.
      if (radix < 2 || radix > 95 || symbols.length != count) {
        return null;
      }

      final decoder = UnBase(radix);
      final output = StringBuffer();
      var offset = 0;

      // Replace encoded tokens while preserving the text between them.
      // StringBuffer avoids repeatedly rebuilding the entire payload.
      for (final match in _tokenPattern.allMatches(payload)) {
        output.write(payload.substring(offset, match.start));

        final token = match.group(0)!;
        final index = decoder.unBase(token);

        // Keep tokens that do not reference an available symbol.
        output.write(index < symbols.length ? symbols[index] : token);
        offset = match.end;
      }

      // Append any remaining text after the final token.
      output.write(payload.substring(offset));
      return output.toString();
    } on FormatException {
      // Invalid numeric values or encoded tokens cannot be decoded.
      return null;
    } on RangeError {
      // Return null if an unexpected range error occurs during parsing.
      return null;
    }
  }
}

/// Decodes integer indexes represented in a specified numeric base.
class UnBase {
  /// Creates a decoder for the specified radix.
  ///
  /// Supported radices range from 2 to 95.
  /// Radices above 36 use the custom alphabets defined below.
  UnBase(this.radix) {
    if (radix < 2 || radix > 95) {
      throw ArgumentError.value(radix, 'radix', 'Must be between 2 and 95');
    }

    if (radix > 36) {
      // Select the alphabet that provides enough digits for this radix.
      final source = radix <= 62 ? _alpha62 : _alpha95;
      alphabet = source.substring(0, radix);

      // Map each digit character to its numeric value.
      for (var i = 0; i < alphabet.length; i++) {
        dictionary[alphabet[i]] = i;
      }
    }
  }

  /// The numeric base used to decode tokens.
  final int radix;

  /// Digits used by the custom base-62 encoding.
  static const _alpha62 =
      '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

  /// Printable ASCII characters used by the custom base-95 encoding.
  static const _alpha95 =
      r''' !"#$%&\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~''';

  /// The custom alphabet used when the radix exceeds 36.
  ///
  /// An empty alphabet indicates that Dart's built-in integer parser
  /// can handle the selected radix.
  String alphabet = '';

  /// Maps custom alphabet characters to their numeric digit values.
  final Map<String, int> dictionary = {};

  /// Converts an encoded token into its numeric index.
  ///
  /// For radices up to 36, uses Dart's built-in integer parser.
  /// For larger radices, decodes each character using the custom alphabet.
  ///
  /// Throws [FormatException] if a token contains an invalid digit.
  int unBase(String str) {
    if (alphabet.isEmpty) {
      return int.parse(str, radix: radix);
    }

    var result = 0;

    // Accumulate digits from left to right using positional notation.
    for (final char in str.split('')) {
      final digit = dictionary[char];
      if (digit == null) {
        throw FormatException('Invalid digit: $char');
      }

      result = result * radix + digit;
    }

    return result;
  }
}
