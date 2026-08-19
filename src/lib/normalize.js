/* =============================================================================
   ISSEA Time Series Studio — Normalisation défensive des réponses backend
   -----------------------------------------------------------------------------
   R + jsonlite (auto_unbox = TRUE) ne garantissent PAS la forme d'un champ :

     - un vecteur R de longueur 1  → scalaire JSON  (et non un tableau à 1 élément)
     - un vecteur R de longueur 0  → []
     - un NULL R                   → {}  (objet vide) selon le sérialiseur

   Conséquence vécue : une série qui ne se termine pas en décembre produisait UN
   seul avertissement de bordure ; `warnings.boundary` arrivait donc en chaîne,
   `boundary.join(' ')` levait un TypeError, et la page d'import se démontait.
   Le bug n'était visible que sur certains fichiers — les jeux de test l'évitaient
   par hasard.

   Règle du projet : ne JAMAIS présumer de la forme d'un champ backend.
   Tout champ censé être une liste passe par asArray() au point de consommation,
   même quand le backend a été corrigé pour renvoyer une liste — la défense des
   deux côtés est délibérée.
   ========================================================================== */

/** Ramène n'importe quelle forme reçue à un tableau exploitable. */
export function asArray(x) {
  if (Array.isArray(x)) return x
  if (x == null) return []
  if (typeof x === 'object' && Object.keys(x).length === 0) return []
  return [x]
}

/** Vrai si le champ contient au moins un élément, quelle que soit sa forme. */
export function hasItems(x) {
  return asArray(x).length > 0
}

/** Texte affichable, ou null.
 *
 *  Indispensable pour tout champ `*_fr` optionnel : un `NULL` R traverse le
 *  sérialiseur en `{}` (objet vide), qui est « truthy ». Le motif habituel
 *  `{msg && <Alert>{msg}</Alert>}` passe donc le test et transmet un OBJET
 *  comme enfant React, ce qui lève « Objects are not valid as a React child »
 *  et démonte la page entière. Le backend omet désormais ces clés, mais la
 *  garde reste posée ici : une page ne doit pas pouvoir tomber pour un champ
 *  optionnel absent.
 */
export function asText(x) {
  if (typeof x === 'string') return x.length > 0 ? x : null
  if (typeof x === 'number' && isFinite(x)) return String(x)
  return null
}
