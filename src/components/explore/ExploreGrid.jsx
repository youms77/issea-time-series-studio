/* =============================================================================
   ISSEA Time Series Studio — ExploreGrid (grille dynamique de graphiques)
   -----------------------------------------------------------------------------
   Règle EXACTE (décision figée TS-030) :
     - 1 série  → 1 graphique pleine largeur ;
     - 2 séries → 2 colonnes sur une ligne ;
     - n séries → lignes de 2 colonnes ; si n est IMPAIR, la dernière série
       occupe seule la pleine largeur en bas.
   Sur mobile → toujours 1 colonne.

   renderItem(id, { widthIn, isFull }) reçoit la dimension à transmettre au
   backend (width_in en pouces) selon la colonne occupée.
   ========================================================================== */

const FULL_WIDTH_IN = 8
const HALF_WIDTH_IN = 4.9

export default function ExploreGrid({ items, renderItem }) {
  const n = items.length
  if (n === 0) return null

  return (
    <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
      {items.map((id, i) => {
        const isFull = n === 1 || (n % 2 === 1 && i === n - 1)
        const widthIn = isFull ? FULL_WIDTH_IN : HALF_WIDTH_IN
        return (
          <div key={id} className={isFull ? 'md:col-span-2' : ''}>
            {renderItem(id, { widthIn, isFull })}
          </div>
        )
      })}
    </div>
  )
}
