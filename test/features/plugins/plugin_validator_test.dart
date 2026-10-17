import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/plugins/services/plugin_validator.dart';

void main() {
  final validator = PluginValidator();
  test('accepts a v1 manifest', () {
    final value = validator.parseManifest('{"id":"kyounime.sample","name":"Sample","version":"1.0.0","apiVersion":1,"entry":"index.js"}');
    expect(value.id, 'kyounime.sample');
  });
  test('rejects malformed JSON, unsafe entry paths and unsupported API', () {
    expect(() => validator.parseManifest('{broken'), throwsFormatException);
    expect(() => validator.parseManifest('{"id":"kyounime.sample","name":"Sample","version":"1.0.0","apiVersion":1,"entry":"../bad.js"}'), throwsFormatException);
    expect(() => validator.parseManifest('{"id":"kyounime.sample","name":"Sample","version":"1.0.0","apiVersion":2,"entry":"index.js"}'), throwsFormatException);
  });
  test('validates and parses structured catalog items', () {
    final items = validator.parseCatalog([{'id':'a','title':'Example','description':'Demo'}]);
    expect(items.single.title, 'Example');
  });
  test('rejects non-array and duplicate catalog IDs', () {
    expect(() => validator.parseCatalog({'id':'a'}), throwsFormatException);
    expect(() => validator.parseCatalog([{'id':'a','title':'One'},{'id':'a','title':'Two'}]), throwsFormatException);
  });
}
