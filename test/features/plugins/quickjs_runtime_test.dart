import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/features/plugins/services/quickjs_runtime.dart';

void main() {
  test('executes getCatalog and transfers JSON-compatible data', () async {
    final result = await QuickJSRuntime().getCatalog(pluginName: 'test.plugin', source: "globalThis.getCatalog = () => [{id:'one',title:'First'}];");
    expect(result, hasLength(1));
    expect((result.first as Map)['title'], 'First');
  });
  test('reports missing getCatalog and malformed scripts', () async {
    await expectLater(QuickJSRuntime().getCatalog(pluginName: 'missing.plugin', source: 'const x = 1;'), throwsFormatException);
    await expectLater(QuickJSRuntime().getCatalog(pluginName: 'broken.plugin', source: 'function {'), throwsFormatException);
  });
}
