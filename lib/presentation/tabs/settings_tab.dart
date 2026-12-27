import 'package:flutter/material.dart';

import '../../domain/models/stream_option.dart';
import '../../domain/models/subscription_import.dart';
import '../../infrastructure/device_permissions.dart';
import '../app_services.dart';
import '../controllers/subscriptions_import_controller.dart';
import '../widgets/confirm_history_deletion.dart';
import '../widgets/updates_section.dart';

/// Preferencias y acciones de Argos agrupadas por sección.
class SettingsTab extends StatefulWidget {
  final AppServices services;

  const SettingsTab({super.key, required this.services});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> with WidgetsBindingObserver {
  static const _permissionOptions = {
    AppPermission.storage: ('Almacenamiento', 'Para guardar las descargas', Icons.storage_outlined),
    AppPermission.notifications: (
      'Notificaciones',
      'Muestra el progreso de las descargas',
      Icons.notifications_outlined,
    ),
    AppPermission.battery: (
      'Sin ahorro de batería',
      'Evita interrupciones en descargas largas',
      Icons.battery_charging_full_rounded,
    ),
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

  Future<void> _clearSearchHistory() async {
    final confirmed = await confirmHistoryDeletion(
      context,
      title: 'Borrar el historial de búsquedas',
      description: 'No se puede deshacer.',
    );
    if (confirmed) await _services.searchHistory.clear();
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
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          children: [
            _SettingsSection(
              title: 'Carpetas de descarga',
              children: [
                _folderTile('Video', StreamType.video, Icons.video_library_outlined),
                _folderTile('Audio', StreamType.audioOnly, Icons.audiotrack_outlined),
              ],
            ),
            if (_permissions.values.any((state) => state != PermissionState.notRequired))
              _SettingsSection(
                title: 'Permisos',
                children: [
                  for (final entry in _permissions.entries)
                    if (entry.value != PermissionState.notRequired) _permissionTile(entry.key, entry.value),
                ],
              ),
            _SettingsSection(
              title: 'Reproducción',
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.skip_next_rounded),
                  title: const Text('Reproducción automática'),
                  subtitle: const Text('Reproduce el siguiente video recomendado'),
                  value: _services.queue.autoplay,
                  onChanged: _services.queue.setAutoplay,
                ),
                _backgroundPlaybackTile(),
              ],
            ),
            _SettingsSection(
              title: 'Suscripciones',
              children: [
                ListTile(
                  leading: const Icon(Icons.playlist_add_rounded),
                  title: const Text('Importar suscripciones'),
                  subtitle: const Text('Desde el archivo CSV de Google Takeout'),
                  trailing: _services.subscriptionsImport.isImporting
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _services.subscriptionsImport.isImporting ? null : _import,
                ),
              ],
            ),
            _SettingsSection(
              title: 'Actualizaciones',
              children: [UpdatesSection(updates: _services.updates)],
            ),
            _SettingsSection(
              title: 'Historial',
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.history_rounded),
                  title: const Text('Pausar el historial de videos'),
                  subtitle: const Text('Se suspende el registro de los videos que veas'),
                  value: _services.watchHistory.paused,
                  onChanged: _services.watchHistory.setPaused,
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded),
                  iconColor: Theme.of(context).colorScheme.error,
                  textColor: Theme.of(context).colorScheme.error,
                  title: const Text('Borrar historial de búsquedas'),
                  onTap: _clearSearchHistory,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _folderTile(String title, StreamType type, IconData icon) {
    final folders = _services.folders;
    final String? path = folders.of(type)?.displayPath;
    final name = title.toLowerCase();
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: path == null
          ? null
          : Tooltip(
              message: path,
              excludeFromSemantics: true,
              child: Text(path, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
      onTap: folders.isLoaded ? () => folders.pick(type) : null,
      trailing: folders.isLoaded
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Abrir carpeta de $name',
                  icon: const Icon(Icons.folder_open_rounded),
                  onPressed: () => folders.open(type),
                ),
                if (!folders.isDefault(type))
                  IconButton(
                    tooltip: 'Restablecer carpeta de $name',
                    icon: const Icon(Icons.restore_rounded),
                    onPressed: () => folders.reset(type),
                  ),
              ],
            )
          : null,
    );
  }

  Widget _permissionTile(AppPermission permission, PermissionState state) {
    final (title, description, icon) = _permissionOptions[permission]!;
    final granted = state == PermissionState.granted;
    return LayoutBuilder(
      builder: (context, constraints) {
        final colors = Theme.of(context).colorScheme;
        final labelSize = MediaQuery.textScalerOf(context).scale(14);
        final compact = constraints.maxWidth < 24 * labelSize;
        final action = granted ? null : TextButton(onPressed: () => _request(permission), child: const Text('Permitir'));
        return ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(description),
              const SizedBox(height: 2),
              Text(
                granted ? 'Concedido' : 'Pendiente',
                style: TextStyle(color: granted ? colors.secondary : colors.onSurfaceVariant),
              ),
              if (compact && action != null) action,
            ],
          ),
          trailing: granted ? Icon(Icons.check_circle_rounded, color: colors.secondary) : (compact ? null : action),
        );
      },
    );
  }

  Widget _backgroundPlaybackTile() {
    return ListTile(
      leading: const Icon(Icons.picture_in_picture_alt_outlined),
      title: const Text('Al salir de la app con un video'),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final labelSize = MediaQuery.textScalerOf(context).scale(14);
            final stacked = constraints.maxWidth < 16 * labelSize;
            return SegmentedButton<bool>(
              direction: stacked ? Axis.vertical : Axis.horizontal,
              expandedInsets: stacked ? null : EdgeInsets.zero,
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Ventana flotante', textAlign: TextAlign.center)),
                ButtonSegment(value: false, label: Text('Solo audio', textAlign: TextAlign.center)),
              ],
              selected: {_services.pip.autoEnter},
              onSelectionChanged: (selection) => _services.pip.setAutoEnter(selection.first),
            );
          },
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(color: colors.secondary, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTileTheme.merge(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14),
            minVerticalPadding: 10,
            horizontalTitleGap: 12,
            minLeadingWidth: 24,
            iconColor: colors.onSurfaceVariant,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) const Divider(height: 1, indent: 14, endIndent: 14),
                  child,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
