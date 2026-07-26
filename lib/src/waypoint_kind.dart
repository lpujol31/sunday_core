import 'package:flutter/material.dart';

/// Nature d'un point de passage, et son vocabulaire visuel — partagé par l'app
/// mobile et le viewer live via le package `sunday_core`.
///
/// Trois cas seulement : un point posé volontairement (« mémoriser »), une pause
/// déclenchée au bouton, une pause détectée par le mode automatique. La règle de
/// lecture, valable sur la carte comme dans les listes :
///
///   • bleu               → point de passage (mémorisé ou pause au bouton)
///   • bleu + ÉTINCELLE   → pause détectée par l'app
///
/// Le bleu est la couleur historique des points de passage : elle ne bouge pas.
/// Seule l'étincelle s'ajoute, pour dire « posé par l'app » — elle se lit comme
/// une puce de badge et ne dépend pas de la perception des teintes.
///
/// La résolution depuis les données brutes vit hors d'ici : chaque projet lit un
/// `Map` de forme différente (clés `note`/`timestamp` côté mobile,
/// `comment`/`created_at` côté live), puis appelle [waypointKindFromFields] &
/// consorts avec les valeurs déjà extraites. Cette classe et sa logique restent
/// ainsi la source unique, sans dépendre de la forme du stockage.
enum WaypointKind {
  /// Point de passage posé volontairement pendant la sortie.
  memo,

  /// Pause déclenchée au bouton Pause du cockpit.
  pauseManual,

  /// Pause détectée par le mode automatique (immobilité prolongée).
  pauseAuto;

  bool get isPause => this != WaypointKind.memo;

  /// Couleur de la pastille, du trait de rappel et du point posé sur la trace :
  /// le même bleu pour tous les points de passage, quelle que soit leur nature.
  Color get color => const Color(0xFF2563EB); // bleu soutenu, contraste au blanc

  /// Posé par l'app, pas par le doigt de l'utilisateur → étincelle sur la
  /// pastille (cf. [waypointBadgeContent]).
  bool get isAuto => this == WaypointKind.pauseAuto;

  /// Étiquette courte pour les listes (null = rien à signaler).
  String? get badgeLabel => this == WaypointKind.pauseAuto ? 'auto' : null;

  /// Intitulé du point (titres de popup, lignes de timeline).
  String get label => switch (this) {
        WaypointKind.memo => 'Point mémorisé',
        WaypointKind.pauseManual => 'Pause',
        WaypointKind.pauseAuto => 'Pause automatique',
      };
}

/// Étincelle « posé par l'app », commune à toutes les pastilles.
const IconData kWaypointAutoIcon = Icons.auto_awesome;

/// Contenu d'une pastille de waypoint : [child] (numéro ou icône) centré, plus
/// l'étincelle en haut à droite quand le point a été posé par l'app.
///
/// [size] = diamètre INTÉRIEUR de la pastille (hors bordure) ; la taille de
/// l'étincelle et le décalage du numéro en sont déduits, pour que le rendu
/// tienne aussi bien à 22 px (timeline) qu'à 30 px (pin de carte). [color] est
/// la couleur du contenu, l'étincelle s'y aligne.
Widget waypointBadgeContent({
  required WaypointKind kind,
  required double size,
  required Color color,
  required Widget child,
}) {
  if (!kind.isAuto) return child;
  return SizedBox(
    width: size,
    height: size,
    child: Stack(
      children: [
        // Le numéro glisse vers le bas-gauche : l'angle haut-droit revient à
        // l'étincelle, et les deux ne se marchent pas dessus.
        Positioned.fill(
          child: Align(alignment: const Alignment(-0.35, 0.35), child: child),
        ),
        // Léger retrait : posée au coin du carré, l'étincelle déborderait du
        // disque (le carré inscrit ne fait que ~70 % du diamètre).
        Positioned(
          top: size * 0.08,
          right: size * 0.08,
          child: Icon(kWaypointAutoIcon, size: size * 0.44, color: color),
        ),
      ],
    ),
  );
}

/// Nature d'un waypoint, à partir des champs déjà extraits du stockage.
///
/// Source de vérité : le champ `kind`, écrit à la création du point. Les sorties
/// enregistrées avant son introduction (2026-07-21) ne l'ont pas : on retombe
/// alors sur le préfixe de la note (`'Pause auto 15:10'` / `'Pause 14:32'`),
/// qui restait jusqu'ici le seul marqueur. Ce repli est volontairement limité
/// aux vieilles données — la note est éditable, on ne s'y fie plus pour les
/// points créés désormais.
///
/// [kind] est la valeur brute du champ `kind` (`String?` en pratique) ; [note]
/// est la note/commentaire du point, quelle que soit sa clé de stockage.
WaypointKind waypointKindFromFields({Object? kind, String? note}) {
  switch (kind) {
    case 'pause_auto':
      return WaypointKind.pauseAuto;
    case 'pause':
      return WaypointKind.pauseManual;
  }
  final n = note ?? '';
  if (n.startsWith('Pause auto')) return WaypointKind.pauseAuto;
  if (n.startsWith('Pause')) return WaypointKind.pauseManual;
  return WaypointKind.memo;
}

/// Durée en-dessous de laquelle l'épingle d'une pause auto est masquée sur la
/// carte, pour la désencombrer. Masquage purement visuel : la pause reste
/// enregistrée (temps d'arrêt inchangé) et visible dans la liste des points.
const Duration kShortAutoPauseHideThreshold = Duration(seconds: 30);

/// Durée d'une pause auto, si déterminable : `resumedAt − début`. Les deux
/// horodatages sont dans le même fuseau (local, cf. convention waypoints), donc
/// la différence est correcte sans conversion. Null pour une pause sans heure de
/// reprise (pause en cours, ou vieille sortie d'avant le champ `resumedAt`).
///
/// [start] = horodatage de la pause (clé `timestamp` côté mobile, `created_at`
/// côté live), [end] = horodatage de reprise (`resumedAt` des deux côtés).
Duration? autoPauseDurationFromFields({String? start, String? end}) {
  final s = DateTime.tryParse(start ?? '');
  final e = DateTime.tryParse(end ?? '');
  if (s == null || e == null) return null;
  final d = e.difference(s);
  return d < Duration.zero ? null : d;
}

/// Vrai si les champs décrivent une pause auto assez brève pour être masquée sur
/// la carte. Repli sûr : durée indéterminable → on ne masque pas (rien ne
/// disparaît par erreur).
bool isShortAutoPauseFromFields({
  Object? kind,
  String? note,
  String? start,
  String? end,
  Duration threshold = kShortAutoPauseHideThreshold,
}) {
  if (waypointKindFromFields(kind: kind, note: note) != WaypointKind.pauseAuto) {
    return false;
  }
  final d = autoPauseDurationFromFields(start: start, end: end);
  return d != null && d < threshold;
}
