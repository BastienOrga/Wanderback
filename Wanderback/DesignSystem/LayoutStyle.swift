import SwiftUI
import Observation
#if os(iOS)
import UIKit
#endif

// MARK: - Style de mise en page

/// Mise en page choisie d'après la largeur de la fenêtre, et non d'après le modèle
/// d'appareil : un iPad en Split View 1/3, l'écran extérieur d'un iPhone pliable ou un
/// iPhone ont la même contrainte de largeur, et le même iPhone pliable ouvert n'a plus
/// celle d'un téléphone.
///
/// - `compact` : reprend exactement l'ancienne branche « iPhone » des vues.
/// - `large` : reprend l'ancienne branche « iPad, Mac, Apple TV ».
///
/// Seul iOS mesure la fenêtre ; macOS et tvOS restent toujours en `large`.
enum LayoutStyle: Equatable, Sendable {
    case compact
    case large

    /// Largeur de fenêtre (pt) sous laquelle on passe en compact. Tous les iPhone en
    /// portrait (375 à 440 pt) sont en dessous, un iPad plein écran au-dessus.
    static let compactWidthThreshold: CGFloat = 560

    /// Style d'une fenêtre (ou d'une feuille) de cette largeur, en points.
    static func forWidth(_ width: CGFloat) -> LayoutStyle {
        width < compactWidthThreshold ? .compact : .large
    }

    var isCompact: Bool { self == .compact }
}

extension EnvironmentValues {
    /// Style de mise en page de la fenêtre, posé à la racine (`WanderbackApp`).
    /// Valeur par défaut `large` : macOS, tvOS, et les aperçus Xcode hors racine.
    @Entry var layoutStyle: LayoutStyle = .large
}

// MARK: - Largeur de départ

/// Largeur de la fenêtre avant sa première mesure par SwiftUI.
///
/// `onGeometryChange` rappelle lors d'un passage de mise en page, sans garantie que ce
/// soit avant la première image. Pour que cette image ait déjà le bon style et la
/// bonne échelle, on part de la largeur de la scène de fenêtre UIKit, connue dès sa
/// connexion.
enum InitialWindowWidth {
    /// Largeur de départ d'après les largeurs des scènes connectées, ou `nil` si on ne
    /// peut pas savoir quelle est la nôtre : aucune scène mesurée, ou plusieurs fenêtres
    /// de largeurs différentes (iPad, Stage Manager). Fonction pure, testée partout.
    static func estimate(sceneWidths: [CGFloat]) -> CGFloat? {
        let widths = sceneWidths.filter { $0 > 0 }
        guard let first = widths.first else { return nil }
        // Toutes les scènes ont la même largeur (cas d'un iPhone, d'un iPad plein
        // écran) : c'est forcément la nôtre.
        return widths.allSatisfy({ abs($0 - first) < 0.5 }) ? first : nil
    }

    #if os(iOS)
    /// Largeur de départ lue dans les scènes UIKit connectées.
    static func current() -> CGFloat? {
        let widths = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .map { $0.coordinateSpace.bounds.width }
        return estimate(sceneWidths: widths)
    }
    #endif
}

// MARK: - Mesures de la fenêtre

/// Mesures de la fenêtre, partagées hors de l'environnement SwiftUI.
///
/// `CGFloat.scaled` et `Int.scaled` (Theme.swift) sont des extensions de nombres,
/// appelées partout sans accès à l'environnement. Elles lisent donc `scale` ici. Comme
/// l'objet est `@Observable`, toute vue dont le `body` a lu `.scaled` est recalculée
/// quand l'échelle change (redimensionnement, Split View, pliage).
///
/// Pourquoi pas l'environnement : il faudrait remplacer les quelque 200 appels
/// `.scaled` (valeurs de design en dur dans toutes les vues, styles de bouton,
/// modificateurs) par une lecture d'environnement dans chaque vue. Gros chantier, pour
/// un seul gain : deux fenêtres de largeurs différentes.
///
/// Limite connue (multi-fenêtres) : un seul jeu de mesures pour toute l'app. Avec deux
/// fenêtres Wanderback de largeurs différentes sur iPad (Split View, Stage Manager),
/// l'échelle suit la dernière fenêtre mesurée, alors que le `LayoutStyle` reste propre
/// à chaque fenêtre : l'autre fenêtre peut avoir un style compact avec une échelle
/// d'iPad, ou l'inverse, jusqu'à sa prochaine mesure. Les feuilles, elles, ne mesurent
/// rien : elles gardent le style et l'échelle de leur fenêtre (`sheetLayout`).
/// Voir docs/technique-et-setup.md, § 7.
@Observable
final class LayoutMetrics {
    static let shared = LayoutMetrics()

    /// Facteur d'échelle courant (voir `Theme.scale`).
    private(set) var scale: CGFloat

    /// Sur iOS, `initialWindowWidth` donne l'échelle de la première image ; par défaut,
    /// la largeur de départ de la scène (`InitialWindowWidth`), sinon valeur téléphone.
    init(initialWindowWidth: CGFloat? = nil) {
        #if os(macOS)
        scale = 0.62
        #elseif os(iOS)
        let width = initialWindowWidth ?? InitialWindowWidth.current() ?? 0
        scale = Theme.scale(forWindowWidth: width)
        #else
        scale = 1.0
        #endif
    }

    /// Appelé par la racine à chaque changement de largeur de la fenêtre (iOS).
    func update(windowWidth width: CGFloat) {
        #if os(iOS)
        let newScale = Theme.scale(forWindowWidth: width)
        // N'invalide les vues que si l'échelle change vraiment (toutes les largeurs
        // d'iPhone donnent 0,58).
        if newScale != scale { scale = newScale }
        #endif
    }
}

// MARK: - Lecture de la largeur

extension View {
    /// À la racine de la fenêtre : mesure sa largeur, met à jour `LayoutMetrics` et
    /// pose le `LayoutStyle` dans l'environnement. Sans effet hors iOS.
    func windowLayout() -> some View {
        modifier(WindowLayoutModifier())
    }

    /// Contenu d'une feuille : garde le style de la fenêtre qui la présente, passé
    /// explicitement.
    ///
    /// La feuille ne mesure pas sa propre largeur : l'échelle (`LayoutMetrics`) est
    /// celle de la fenêtre, et les valeurs `compact` sont pensées pour l'échelle
    /// téléphone (0,58). Une feuille d'iPad de moins de 560 pt en `compact` avec
    /// l'échelle 0,7 donnerait un mélange jamais dessiné. Rendu identique à celui
    /// d'avant la mise en page par largeur (feuille d'iPad en style iPad).
    func sheetLayout(_ windowStyle: LayoutStyle) -> some View {
        environment(\.layoutStyle, windowStyle)
    }
}

private struct WindowLayoutModifier: ViewModifier {
    #if os(iOS)
    /// Style issu de la dernière mesure ; `nil` tant que `onGeometryChange` n'a pas
    /// encore rappelé.
    @State private var measuredStyle: LayoutStyle?

    func body(content: Content) -> some View {
        // Avant la première mesure : style déduit de la largeur de la scène, la même
        // que celle qui a fixé l'échelle de départ de `LayoutMetrics`. Si cette largeur
        // est inconnue (plusieurs fenêtres de largeurs différentes), le contenu reste
        // masqué jusqu'à la mesure plutôt que d'afficher un style faux.
        let initialStyle = measuredStyle == nil
            ? InitialWindowWidth.current().map(LayoutStyle.forWidth)
            : nil
        let style = measuredStyle ?? initialStyle

        content
            .environment(\.layoutStyle, style ?? .large)
            .opacity(style == nil ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { proxy in
                // Largeur totale, marges de sécurité latérales comprises : c'est la
                // fenêtre qu'on classe, pas la zone sûre.
                proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing
            } action: { width in
                let apply = {
                    LayoutMetrics.shared.update(windowWidth: width)
                    let newStyle = LayoutStyle.forWidth(width)
                    if newStyle != measuredStyle { measuredStyle = newStyle }
                }
                if measuredStyle == nil {
                    // Première mesure : simple correction de l'état de départ, sans
                    // animation (pas de bascule visible au lancement).
                    var transaction = Transaction()
                    transaction.disablesAnimations = true
                    withTransaction(transaction, apply)
                } else {
                    apply()
                }
            }
    }
    #else
    func body(content: Content) -> some View { content }
    #endif
}
