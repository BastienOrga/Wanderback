# Guide de revue Claude : Wanderback

Lu par le workflow `claude-review.yml` avant chaque revue. Il précise ce que ce projet attend d'une revue.
Sur ce dépôt, un point bloquant empêche le merge (check « claude-review » exigé sur `main`).

## Le projet

Jeu SwiftUI pour Apple TV (tvOS), Mac et iPhone / iPad : deviner où ont été prises ses propres photos de voyage.
100 % local : aucune donnée ne quitte l'appareil. Spécifications : `docs/specs.md` ;
technique : `docs/technique-et-setup.md`. Code, commentaires et messages en français.

## Points bloquants propres au projet

- **Confidentialité** : toute photo, position ou donnée de la bibliothèque qui quitterait l'appareil (réseau,
  analytics, journaux), ou tout nouvel accès réseau non justifié. Les descriptions d'usage (Info.plist) et le
  manifeste de confidentialité doivent rester cohérents avec ce qui est réellement fait.
- **Identité de l'app** : ne pas modifier `PRODUCT_NAME`, l'identifiant de bundle ni l'équipe de signature.
- **Achats intégrés** (StoreKit 2, pourboires « offre-moi un café ») : transaction non terminée (`finish`) ou non
  vérifiée, achat qui débloquerait une fonctionnalité, prix écrit en dur au lieu de celui du produit.
- **Plateformes** : une modification qui casse la compilation ou le comportement d'une des cibles (tvOS, macOS, iOS) ;
  vérifier les `#if os(...)` et les API indisponibles sur une plateforme.
- **Plantages** : déballage forcé sur des données PhotoKit ou de géocodage qui peuvent manquer, mise à jour de
  l'interface hors du fil principal.

## À vérifier aussi

- Logique modifiée sans test (`WanderbackTests`) : avertissement.
- Performances sur une grande bibliothèque (indexation, géocodage) : avertissement.
