/// Resultado de importar canales: cuántos eran nuevos y cuántos ya estaban suscritos.
class SubscriptionImport {
  final int added;
  final int alreadyThere;

  const SubscriptionImport({required this.added, required this.alreadyThere});
}
