/// Set at build time from config/local.json or config/production.json.
/// Change the server address in those files, not here.
const apiUrl = String.fromEnvironment('API_URL',
    defaultValue: 'http://10.0.2.2:8000'); // the computer, seen from an emulator

Uri apiUri(String path, [Map<String, String>? query]) {
  final base = apiUrl.replaceAll(RegExp(r'/+$'), '');
  return Uri.parse('$base/api/$path').replace(queryParameters: query);
}
