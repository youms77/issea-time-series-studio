/* =============================================================================
   ISSEA Time Series Studio — Sélecteur de langue pour les textes ⓘ (T6)
   -----------------------------------------------------------------------------
   Ces dictionnaires ne passent PAS par i18next : ce sont des paragraphes de
   prose méthodologique, pas des clés d'interface, et react-i18next n'apporte
   rien à un contenu qui ne s'interpole pas (pas de {{variable}}, pas de
   pluriels). Chaque module garde donc son fichier `fr/<nom>.js` (texte
   d'origine, inchangé) et `en/<nom>.js` (traduction), choisis ici.

   MÊME PIÈGE que les tableaux mémoïsés du frontend (JOURNEY_STEPS, verdicts.js,
   T1) : ces dictionnaires sont importés une seule fois au chargement du module,
   donc une valeur littérale figerait la langue. La solution est identique : un
   ACCESSEUR par clé (`Object.defineProperty` + `get`), qui relit `i18n.language`
   à CHAQUE accès plutôt qu'une fois pour toutes. Comme `entry` est lu au moment
   du rendu (`<InfoPopover entry={exploreInfo.buys_ballot} />`), et que tous les
   composants qui consomment ces dictionnaires appellent déjà `useTranslation()`
   pour leur propre texte d'interface (donc se re-rendent au changement de
   langue), aucun appelant n'a besoin d'être modifié.
   ========================================================================== */

import i18n from '../i18n/index.js'

export function localizeContent(frContent, enContent) {
  const out = {}
  for (const key of Object.keys(frContent)) {
    Object.defineProperty(out, key, {
      enumerable: true,
      get() {
        const entry = i18n.language === 'en' ? enContent[key] : null
        return entry ?? frContent[key]
      },
    })
  }
  return out
}
