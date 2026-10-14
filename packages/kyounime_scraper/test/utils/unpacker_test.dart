import 'package:test/test.dart';
import 'package:kyounime_scraper/utils/unpacker.dart';

const packed = r'''
eval(function(p,a,c,k,e,r){e=String;if(!''.replace(/^/,String)){while(c--)r[c]=k[c]||c;k=[function(e){return r[e]}];e=function(){return'\\w+'};c=1};while(c--)if(k[c])p=p.replace(new RegExp('\\b'+e(c)+'\\b','g'),k[c]);return p}('1 0="0 2";3.4(0);',5,5,'hello|let|world|console|log'.split('|'),0,{}))
''';

void main() {
  group('JSPacker.detect', () {
    test('detects a valid Packer signature', () {
      expect(JSPacker(packed).detect(), isTrue);
    });

    test('returns false for ordinary JavaScript', () {
      const js = 'const message = "hello";';
      expect(JSPacker(js).detect(), isFalse);
    });

    test('detects signatures containing whitespace', () {
      const js = 'eval ( function ( p, a, c, k, e, r ) {} )';
      expect(JSPacker(js).detect(), isTrue);
    });
  });

  group('JSPacker.unpack', () {
    test('unpacks the sample payload', () {
      final result = JSPacker(packed).unpack();

      expect(result, isNotNull);
      expect(result!.trim(), 'let hello="hello world";console.log(hello);');
    });

    test('returns null when the Packer structure is missing', () {
      expect(JSPacker('const x = 1;').unpack(), isNull);
    });

    test('returns null when the symbol count does not match', () {
      const invalid = r'''
eval(function(p,a,c,k,e,r){return p}('1 0',5,3,'hello|let'.split('|'),0,{}))
''';

      expect(JSPacker(invalid).unpack(), isNull);
    });

    test('does not modify the original source', () {
      final packer = JSPacker(packed);
      final original = packer.packedJS;

      packer.unpack();

      expect(packer.packedJS, original);
    });
  });

  group('UnBase', () {
    test('decodes decimal tokens', () {
      final decoder = UnBase(10);

      expect(decoder.unBase('0'), 0);
      expect(decoder.unBase('9'), 9);
      expect(decoder.unBase('12'), 12);
    });

    test('decodes base-36 tokens', () {
      final decoder = UnBase(36);

      expect(decoder.unBase('10'), 36);
      expect(decoder.unBase('z'), 35);
    });

    test('decodes base-62 tokens', () {
      final decoder = UnBase(62);

      expect(decoder.unBase('10'), 62);
      expect(decoder.unBase('a'), 10);
      expect(decoder.unBase('z'), 35);
      expect(decoder.unBase('A'), 36);
      expect(decoder.unBase('Z'), 61);
    });

    test('rejects radices outside the supported range', () {
      expect(() => UnBase(1), throwsArgumentError);
      expect(() => UnBase(96), throwsArgumentError);
    });

    test('throws FormatException for invalid decimal tokens', () {
      final decoder = UnBase(10);

      expect(() => decoder.unBase('abc'), throwsFormatException);
    });
  });
}
