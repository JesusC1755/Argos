/// Un tema de videos que el Inicio ofrece como filtro, según lo que se ve y se busca.
enum VideoTopic {
  music('Música', 'música'),
  mixes('Mixes', 'mix música'),
  gaming('Videojuegos', 'videojuegos gameplay'),
  podcasts('Podcasts', 'podcast'),
  news('Noticias', 'noticias de hoy'),
  sports('Deportes', 'deportes resumen'),
  cooking('Cocina', 'recetas fáciles'),
  tech('Tecnología', 'tecnología novedades'),
  movies('Películas y series', 'tráiler películas series');

  /// Cómo se llama el filtro.
  final String label;

  /// Qué buscar para llenar el tema cuando no hay nada del usuario en que basarse.
  final String seedQuery;

  const VideoTopic(this.label, this.seedQuery);
}
