/// Logique métier partagée entre l'app mobile `sunday_tracker` et le viewer web
/// `sunday_tracker_live` — deux projets Flutter distincts qui doivent afficher
/// des résultats identiques pour une même sortie (dénivelé, nature des points de
/// passage). Regroupée ici pour éliminer les copies à maintenir à la main.
library;

export 'elevation_stats.dart';
export 'waypoint_kind.dart';
