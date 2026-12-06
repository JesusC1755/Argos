import 'package:flutter/material.dart';

import '../../domain/models/download_destination.dart';
import '../../domain/models/stream_option.dart';
import '../../domain/models/subscription_import.dart';
import '../../infrastructure/device_permissions.dart';
import '../app_services.dart';
import '../controllers/subscriptions_import_controller.dart';
import '../widgets/updates_section.dart';

/// Ajustes: carpetas de descarga, permisos y borrado de historiales.
class SettingsTab extends StatefulWidget {
  final AppServices services;

  const SettingsTab({super.key, required this.services});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> with WidgetsBindingObserver {
  static const Map<AppPermission, (String, String)> _permissionTexts = {
    AppPermission.storage: ('Almacenamiento', 'Para guardar las descargas'),
    AppPermission.notifications: ('Notificaciones', 'Progreso de las descargas'),
    AppPermission.battery: ('Sin ahorro de batería', 'Evita que el sistema corte descargas largas'),
  };

  Map<AppPermission, PermissionState> _permissions = const {};

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver de los ajustes del sistema los permisos pueden haber cambiado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    final status = await DevicePermissions.status();
    if (mounted) setState(() => _permissions = status);
  }

  Future<void> _request(AppPermission permission) async {
    await DevicePermissions.request(permission, openSettings: true);
    await _loadPermissions();
  }

  Future<void> _confirmClear(String what, Future<void> Function() clear) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Borrar $what'),
        content: const Text('No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed == true) await clear();
  }

  /// Explica cómo sacar el archivo de Google y, si se quiere seguir, deja elegirlo e importa.
  Future<void> _import() async {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Importar suscripciones'),
        content: const Text(
          'Argos no inicia sesión en Google. Para traer tus suscripciones:\n\n'
          '1. Entra a takeout.google.com e inicia sesión.\n'
          '2. Elige solo YouTube y YouTube Music, y en «Todos los datos de YouTube incluidos» deja solo «suscripciones».\n'
          '3. Descarga el archivo y descomprímelo: dentro está suscripciones.csv.\n'
          '4. Elige ese archivo aquí.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Elegir archivo')),
        ],
      ),
    );
    if (proceed != true) return;
    final result = await _services.subscriptionsImport.run();
    if (!mounted) return;
    final message = switch (result.status) {
      ImportStatus.cancelled => null,
      ImportStatus.notTakeout => 'Ese archivo no es el de suscripciones de Google Takeout',
      ImportStatus.unreadable => 'No se pudo leer el archivo',
      ImportStatus.done => _importSummary(result.counts!),
    };
    if (message != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _importSummary(SubscriptionImport counts) {
    final added = counts.added == 1 ? '1 añadido' : '${counts.added} añadidos';
    final existing = counts.alreadyThere == 1 ? '1 ya estaba' : '${counts.alreadyThere} ya estaban';
    return '$added, $existing';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          _services.folders,
          _services.watchHistory,
          _services.pip,
          _services.queue,
          _services.updates,
          _services.subscriptionsImport,
        ]),
        builder: (context, _) => ListView(
          children: [
            const _SectionTitle('Carpetas de descarga'),
            if (_services.folders.isLoaded) ...[
              _folderTile('Video', StreamType.video),
              _folderTile('Audio', StreamType.audioOnly),
            ],
            const _SectionTitle('Permisos'),
            for (final entry in _permissions.entries)
              if (entry.value != PermissionState.notRequired) _permissionTile(entry.key, entry.value),
            const _SectionTitle('Reproducción'),
            SwitchListTile(
              title: const Text('Reproducir el siguiente automáticamente'),
              subtitle: const Text('Al terminar un video pasa al siguiente recomendado'),
              value: _services.queue.autoplay,
              onChanged: _services.queue.setAutoplay,
            ),
            ListTile(
              title: const Text('Al salir de la app con un video'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Ventana flotante')),
                    ButtonSegment(value: false, label: Text('Solo audio')),
                  ],
                  selected: {_services.pip.autoEnter},
                  onSelectionChanged: (selection) => _services.pip.setAutoEnter(selection.first),
                ),
              ),
            ),
            const _SectionTitle('Suscripciones'),
            ListTile(
              title: const Text('Importar suscripciones'),
              subtitle: const Text('Desde el archivo CSV de Google Takeout'),
              trailing: _services.subscriptionsImport.isImporting
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
              onTap: _services.subscriptionsImport.isImporting ? null : _import,
            ),
            const _SectionTitle('Actualizaciones'),
            UpdatesSection(updates: _services.updates),
            const _SectionTitle('Historial'),
            SwitchListTile(
              title: const Text('Pausar el historial de videos'),
              subtitle: const Text('No se guardan los videos que veas'),
              value: _services.watchHistory.paused,
              onChanged: _services.watchHistory.setPaused,
            ),
            ListTile(
              title: const Text('Borrar historial de videos'),
              onTap: () => _confirmClear('el historial de videos', _services.watchHistory.clear),
            ),
            ListTile(
              title: const Text('Borrar historial de búsquedas'),
              onTap: () => _confirmClear('el historial de búsquedas', _services.searchHistory.clear),
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderTile(String title, StreamType type) {
    final folders = _services.folders;
    final DownloadDestination? destination = folders.of(type);
    return ListTile(
      title: Text(title),
      subtitle: Text(destination?.displayPath ?? ''),
      onTap: () => folders.pick(type),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(tooltip: 'Abrir carpeta', icon: const Icon(Icons.folder_open_rounded), onPressed: () => folders.open(type)),
          if (!folders.isDefault(type))
            IconButton(tooltip: 'Restablecer', icon: const Icon(Icons.restore_rounded), onPressed: () => folders.reset(type)),
        ],
      ),
    );
  }

  Widget _permissionTile(AppPermission permission, PermissionState state) {
    final (title, description) = _permissionTexts[permission]!;
    final granted = state == PermissionState.granted;
    return ListTile(
      title: Text(title),
      subtitle: Text(description),
      trailing: granted
          ? Icon(Icons.check_circle_rounded, color: Theme.of(context).colorScheme.secondary)
          : TextButton(onPressed: () => _request(permission), child: const Text('Permitir')),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: Theme.of(context).colorScheme.secondary),
      ),
    );
  }
}
