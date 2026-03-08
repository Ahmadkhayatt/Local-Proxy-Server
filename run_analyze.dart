import 'dart:convert';
import 'dart:io';

void main() async {
  var result = await Process.run('dart', ['analyze', '--format=json']);
  try {
    var rawOutput = result.stdout as String;
    var lines = rawOutput.split('\n');
    String jsonStr = '';
    for (var line in lines) {
      if (line.trim().startsWith('{')) {
        jsonStr = line.trim();
        break;
      }
    }

    var data = jsonDecode(jsonStr);
    var diagnostics = data['diagnostics'] as List;

    var outText = StringBuffer();
    for (var d in diagnostics) {
      if (d['severity'] == 'ERROR') {
        outText.writeln(
          '${d['severity']} - ${d['location']['file']}:${d['location']['range']['start']['line']} - ${d['problemMessage']}',
        );
      }
    }
    outText.writeln(
      'Found ${diagnostics.where((d) => d['severity'] == 'ERROR').length} errors in total.',
    );

    File('errors.txt').writeAsStringSync(outText.toString());
  } catch (e) {
    File('errors.txt').writeAsStringSync('Failed to parse: $e');
  }
}
