/* =============================================================================
   ISSEA Time Series Studio — Applicabilité des volets (sous-parcours)
   -----------------------------------------------------------------------------
   Le parcours a été bâti sur des données mensuelles. En fréquence annuelle, la
   saisonnalité n'est pas « indétectable » : elle n'existe pas, faute de cycle
   intra-annuel. Quatre volets se contentaient d'afficher un refus, chacun avec
   son propre idiome côté backend, et l'utilisateur devait cliquer « Continuer »
   comme s'il y avait quelque chose à lire.

   Ce hook lit la source UNIQUE de la règle (GET /api/journey/applicability) et
   les pages y filtrent leur liste de volets. Aucune page ne redérive de test de
   fréquence : ajouter une règle se fait dans `journey_applicability()` (R), pas
   ici.
   ========================================================================== */

import { useCallback, useEffect, useMemo, useState } from 'react'
import { api } from './api.js'
import { asArray } from './normalize.js'

// Référence stable : un tableau littéral en valeur par défaut se recréerait à
// chaque rendu et ferait tourner les useMemo qui en dépendent.
const EMPTY = []

/**
 * Applicabilité du jeu de données courant.
 * @returns {{ app: object|null, loading: boolean, naFor: (step: string) => Map<string,string> }}
 */
export function useApplicability(sid) {
  const [app, setApp] = useState(null)
  const [loading, setLoading] = useState(Boolean(sid))

  const load = useCallback(async () => {
    if (!sid) { setApp(null); setLoading(false); return }
    setLoading(true)
    try {
      setApp(await api.journey.applicability(sid))
    } catch {
      // Un refus ne doit pas casser la page : sans réponse, aucun volet n'est
      // masqué (le parcours complet reste accessible, comme avant).
      setApp(null)
    } finally {
      setLoading(false)
    }
  }, [sid])

  useEffect(() => { load() }, [load])

  const naFor = useCallback(
    (step) => {
      const m = new Map()
      for (const item of asArray(app?.na)) {
        if (item?.step === step && item?.volet) m.set(item.volet, item.reason_fr || '')
      }
      return m
    },
    [app]
  )

  return { app, loading, naFor, reload: load }
}

/**
 * Retire d'une liste de volets ceux qui sont sans objet pour ce jeu.
 * `stepsFactory(app)` reçoit l'applicabilité et renvoie [{ id, label, icon }] :
 * la page peut donc aussi adapter un LIBELLÉ (la Décomposition devient
 * « Tendance & cycle » quand il n'y a pas de saison à extraire) sans déclencher
 * un second appel réseau.
 * Renvoie aussi les volets retirés avec leur motif, si la page veut les dire
 * quelque part (le rapport, lui, les relit du backend).
 */
export function useVisibleSubSteps(stepsFactory, sid, step, keepIds = EMPTY) {
  const { app, loading, naFor } = useApplicability(sid)
  const na = useMemo(() => naFor(step), [naFor, step])

  const declared = useMemo(() => stepsFactory(app), [stepsFactory, app])
  // `keepIds` : un volet sans objet qui porte AUSSI autre chose ne peut pas être
  // retiré. Cas réel : à la Préparation, « Effets de calendrier » est le volet qui
  // porte la finalisation de l'étape ; le masquer interdirait de terminer. Il
  // reste donc affiché, à la page de n'en cacher que la section concernée.
  const removable = useMemo(
    () => new Set([...na.keys()].filter((id) => !keepIds.includes(id))),
    [na, keepIds]
  )
  const visible = useMemo(() => declared.filter((s) => !removable.has(s.id)), [declared, removable])
  const hidden = useMemo(
    () => declared.filter((s) => removable.has(s.id)).map((s) => ({ ...s, reason_fr: na.get(s.id) })),
    [declared, removable, na]
  )

  // Estampille du CONTENU auquel une progression enregistrée se rapporte. Le sid
  // survit d'un import à l'autre : sans elle, une progression prise sur un jeu
  // mensuel (six volets) s'appliquerait à une liste annuelle plus courte.
  const resetKey = useMemo(
    () => (app ? `${app.frequency ?? '?'}|${app.n_series ?? '?'}|${visible.map((s) => s.id).join(',')}` : undefined),
    [app, visible]
  )

  return { steps: visible, hidden, resetKey, loading, app, naReasons: na }
}
