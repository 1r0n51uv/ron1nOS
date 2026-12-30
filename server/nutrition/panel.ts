// I pasti per il pannello di casa (NUT-038): i piatti di oggi con foto,
// alimenti e procedimento, più quello che va preparato oggi per i pasti dei
// prossimi giorni. Una risposta sola e piccola: la legge Home Assistant, che
// la passa al tablet all'ingresso.
import type { Queryable } from '../db.ts'
import { getPreferences } from '../preferences/store.ts'
import { addDays } from './dates.ts'
import type { SlotDay } from './day.ts'
import { getDay } from './day.ts'
import type { Recipe, RecipeAction } from './recipes.ts'
import { recipesById } from './recipes.ts'
import type { Slot } from './schemas.ts'

export type PanelMeal = {
  slot: Slot
  // L'orario del pasto, dai promemoria delle preferenze.
  time: string
  state: 'planned' | 'eaten' | 'skipped'
  name: string
  kcal: number
  recipeId: string | null
  imageUrl: string | null
  items: { name: string; grams: number }[]
  steps: string[]
}

export type PanelTask = {
  id: string
  title: string
  // Quando andava fatto: oggi, o prima se il pasto deve ancora arrivare.
  dueDate: string
  dueTime: string
  meal: { date: string; slot: Slot; name: string }
}

export type Panel = { date: string; meals: PanelMeal[]; tasks: PanelTask[] }

// Il massimo di `daysBefore` di un'azione (NUT-035).
const AHEAD = 14

const nameOf = (s: SlotDay) =>
  s.planned?.recipeName ??
  (s.meal ?? s.planned)?.items
    .map((i) => i.name)
    .slice(0, 3)
    .join(', ') ??
  ''

// Le azioni attive di una ricetta e di quelle che la compongono (NUT-037).
function actionsOf(recipe: Recipe | undefined, all: Map<string, Recipe>): RecipeAction[] {
  if (!recipe) return []
  const parts = recipe.parts.flatMap((p) => all.get(p.recipeId)?.actions ?? [])
  return [...recipe.actions, ...parts].filter((a) => a.enabled)
}

export async function getPanel(db: Queryable, today: string): Promise<Panel> {
  const { rows: ahead } = await db.query<{ id: string; day: string; slot: Slot; recipeId: string }>(
    `select id, to_char(day, 'YYYY-MM-DD') as day, slot, recipe_id as "recipeId" from planned_meals
      where day between $1 and $2 and status = 'planned' and recipe_id is not null`,
    [today, addDays(today, AHEAD)],
  )
  const [day, { reminders }] = await Promise.all([getDay(db, today), getPreferences(db)])

  const ids = [
    ...ahead.map((p) => p.recipeId),
    ...day.slots.flatMap((s) => (s.planned?.recipeId ? [s.planned.recipeId] : [])),
  ]
  const recipes = new Map((await recipesById(db, ids)).map((r) => [r.id, r]))
  const partIds = [...recipes.values()].flatMap((r) => r.parts.map((p) => p.recipeId))
  for (const r of await recipesById(
    db,
    partIds.filter((id) => !recipes.has(id)),
  ))
    recipes.set(r.id, r)

  const meals = day.slots.flatMap((s): PanelMeal[] => {
    if (s.state === 'empty') return []
    const recipe = s.planned?.recipeId ? recipes.get(s.planned.recipeId) : undefined
    const what = s.meal ?? s.planned
    return [
      {
        slot: s.slot,
        time: reminders.meals[s.slot],
        state: s.state,
        name: nameOf(s),
        kcal: what?.kcal ?? 0,
        recipeId: recipe?.id ?? null,
        // Una composta senza foto sua mostra quella della portata.
        imageUrl: recipe?.imageUrl ?? recipe?.parts.find((p) => p.imageUrl)?.imageUrl ?? null,
        items: (what?.items ?? []).map((i) => ({ name: i.name, grams: Math.round(i.grams) })),
        steps: recipe
          ? recipe.steps.length
            ? recipe.steps
            : recipe.parts.flatMap((p) => recipes.get(p.recipeId)?.steps ?? [])
          : [],
      },
    ]
  })

  // Un pasto di oggi già mangiato non ha più niente da preparare, anche se
  // il suo piano è rimasto da spuntare.
  const eaten = new Set(day.slots.filter((s) => s.state === 'eaten').map((s) => s.slot))
  const tasks = ahead
    .filter((p) => p.day !== today || !eaten.has(p.slot))
    .flatMap((p) => {
      const recipe = recipes.get(p.recipeId)
      return actionsOf(recipe, recipes).map((a): PanelTask => ({
        id: `${p.id}/${a.id}`,
        title: a.title,
        dueDate: addDays(p.day, -a.daysBefore),
        dueTime: a.time,
        meal: { date: p.day, slot: p.slot, name: recipe?.name ?? '' },
      }))
    })
    .filter((t) => t.dueDate <= today)
    .sort((a, b) => `${a.dueDate} ${a.dueTime}`.localeCompare(`${b.dueDate} ${b.dueTime}`))

  return { date: today, meals, tasks }
}
