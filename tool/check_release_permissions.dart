// Comprueba que el manifiesto fusionado del release no declara más permisos que
// los de Google Play Billing (HU-014 R3; HU-006 y D-017: la única excepción a
// «cero permisos»).
//
// Uso:
//   flutter build appbundle --release
//   dart run tool/check_release_permissions.dart [ruta/AndroidManifest.xml]
import 'dart:io';

const String _defaultManifest =
    'build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml';

/// Permisos que el manifiesto pide o define.
List<String> declaredPermissions(String manifest) {
  return RegExp(r'<(?:uses-permission(?:-sdk-23)?|permission)\b[^>]*android:name="([^"]+)"')
      .allMatches(manifest)
      .map((match) => match.group(1)!)
      .toList();
}

/// El permiso de Google Play Billing (HU-006, D-017): lo añade `in_app_purchase`
/// para el pago único. No se le pide al usuario ni da acceso a nada del
/// teléfono.
const String billingPermission = 'com.android.vending.BILLING';

/// Los que la biblioteca de Google Play Billing añade además (medido el
/// 2026-12-02 en el manifiesto fusionado): son «normales», Android no los
/// pide al usuario. La app solo se conecta a Google Play para la compra; la
/// política de privacidad y la ficha lo dicen (HU-006 entrega 3).
const List<String> billingLibraryPermissions = [
  billingPermission,
  'android.permission.INTERNET',
  'android.permission.ACCESS_NETWORK_STATE',
];

/// Los permisos que no están permitidos. Se admiten los de Google Play Billing
/// y el permiso interno que añade AndroidX
/// (`<paquete>.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`): es de firma, lo
/// define la propia app y el usuario no lo ve ni lo concede.
List<String> forbiddenPermissions(String manifest) {
  final String? package = RegExp(r'<manifest\b[^>]*\bpackage="([^"]+)"').firstMatch(manifest)?.group(1);
  final Set<String> allowed = {'$package.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION', ...billingLibraryPermissions};
  return declaredPermissions(manifest).where((permission) => !allowed.contains(permission)).toSet().toList();
}

void main(List<String> args) {
  final String path = args.isEmpty ? _defaultManifest : args.first;
  final file = File(path);
  if (!file.existsSync()) {
    stderr.writeln('No existe $path. Compila primero: flutter build appbundle --release');
    exit(2);
  }

  final List<String> forbidden = forbiddenPermissions(file.readAsStringSync());
  if (forbidden.isEmpty) {
    stdout.writeln('OK: el release no declara más permisos que los de Google Play Billing.');
    return;
  }
  stderr.writeln('ERROR: el release declara permisos (HU-014 R3):');
  for (final permission in forbidden) {
    stderr.writeln('  - $permission');
  }
  exit(1);
}
