// @vitest-environment node
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest'

import { testDb } from '../testing/db.ts'
import { nutritionApp, resetNutrition, seedFood, seedMeal } from '../testing/nutrition.ts'

let db: Awaited<ReturnType<typeof testDb>>
beforeAll(async () => {
  db = await testDb()
})
afterAll(() => db.drop())
beforeEach(() => resetNutrition(db))

// Mercoledì 21 ottobre 2026, le 12:30 a Roma.
const now = () => new Date('2026-10-21T10:30:00Z')
const azione = (title: string, daysBefore: number, time = '21:00', enabled = true) => ({
  id: title,
  title,
  daysBefore,
  time,
  enabled,
})

async function setup() {
  const pesce = await seedFood(db, { name: 'Merluzzo', kcal: 80 })
  const api = nutritionApp(db, { now })
  const ricetta = async (name: string, extra: object = {}) =>
    (await api.post('/recipes', { name, items: [{ foodId: pesce, grams: 200 }], ...extra })).body.id as string
  const piano = (date: string, slot: string, recipeId: string) =>
    api.put('/plans', { date, slot, items: [{ recipeId }] })
  return { api, pesce, ricetta, piano }
}

describe('i pasti per il pannello di casa (NUT-038)', () => {
  it('senza niente in programma è vuoto', async () => {
    const { api } = await setup()
    expect(await api.get('/panel')).toEqual({
      status: 200,
      body: { date: '2026-10-21', meals: [], tasks: [] },
    })
  })

  it('dà i piatti di oggi in ordine, con foto, alimenti e procedimento', async () => {
    const { api, pesce, ricetta, piano } = await setup()
    const forno = await ricetta('Merluzzo al forno', { steps: ['Scalda il forno.', 'Inforna.'] })
    await db.query('update recipes set image_url = $2 where id = $1', [forno, 'https://esempio.it/a.jpg'])
    await piano('2026-10-21', 'dinner', forno)
    await seedMeal(db, '2026-10-21', 'breakfast', [{ foodId: pesce, name: 'Yogurt', grams: 150.4, kcal: 90 }])
    const { body } = await api.get('/panel')
    expect(body.meals).toEqual([
      {
        slot: 'breakfast',
        time: '07:30',
        state: 'eaten',
        name: 'Yogurt',
        kcal: 90,
        recipeId: null,
        imageUrl: null,
        items: [{ name: 'Yogurt', grams: 150 }],
        steps: [],
      },
      {
        slot: 'dinner',
        time: '20:00',
        state: 'planned',
        name: 'Merluzzo al forno',
        kcal: 160,
        recipeId: forno,
        imageUrl: 'https://esempio.it/a.jpg',
        items: [{ name: 'Merluzzo', grams: 200 }],
        steps: ['Scalda il forno.', 'Inforna.'],
      },
    ])
  })

  it('avvisa di cosa preparare oggi, o prima se il pasto deve ancora arrivare', async () => {
    const { api, ricetta, piano } = await setup()
    const forno = await ricetta('Merluzzo al forno', {
      actions: [azione('Scongela il pesce', 1), azione('Spento', 1, '21:00', false)],
    })
    const ceci = await ricetta('Ceci', { actions: [azione('Metti a bagno i ceci', 2, '09:00')] })
    await piano('2026-10-21', 'dinner', forno)
    await piano('2026-10-22', 'lunch', forno)
    await piano('2026-10-23', 'lunch', ceci)
    // Troppo presto: si prepara domani.
    await piano('2026-10-23', 'dinner', forno)
    const { body } = await api.get('/panel')
    const breve = (t: {
      title: string
      dueDate: string
      dueTime: string
      meal: { date: string; name: string }
    }) => [t.dueDate, t.dueTime, t.title, t.meal.date, t.meal.name]
    expect(body.tasks.map(breve)).toEqual([
      ['2026-10-20', '21:00', 'Scongela il pesce', '2026-10-21', 'Merluzzo al forno'],
      ['2026-10-21', '09:00', 'Metti a bagno i ceci', '2026-10-23', 'Ceci'],
      ['2026-10-21', '21:00', 'Scongela il pesce', '2026-10-22', 'Merluzzo al forno'],
    ])
  })

  it('un pasto mangiato o saltato non ha più niente da preparare', async () => {
    const { api, pesce, ricetta, piano } = await setup()
    const forno = await ricetta('Merluzzo al forno', { actions: [azione('Scongela il pesce', 1)] })
    await piano('2026-10-21', 'lunch', forno)
    await seedMeal(db, '2026-10-21', 'lunch', [{ foodId: pesce, name: 'Panino', grams: 100, kcal: 250 }])
    const saltato = await piano('2026-10-21', 'dinner', forno)
    const cena = saltato.body.slots.find((s: { slot: string }) => s.slot === 'dinner')
    await api.put(`/plans/${cena.planned.id}/status`, { status: 'skipped' })
    const { body } = await api.get('/panel')
    expect(body.tasks).toEqual([])
    expect(body.meals.map((m: { state: string }) => m.state)).toEqual(['eaten', 'skipped'])
  })

  it('una ricetta composta porta foto, passi e avvisi delle sue parti (NUT-037)', async () => {
    const { api, ricetta, piano } = await setup()
    const portata = await ricetta('Merluzzo', {
      steps: ['Inforna.'],
      actions: [azione('Scongela il pesce', 1)],
    })
    const contorno = await ricetta('Insalata', { steps: ['Condisci.'] })
    await db.query('update recipes set image_url = $2 where id = $1', [portata, 'https://esempio.it/b.jpg'])
    const { body: piatto } = await api.post('/recipes', {
      name: 'Cena di pesce',
      parts: [
        { role: 'course', recipeId: portata },
        { role: 'side', recipeId: contorno },
      ],
    })
    await piano('2026-10-21', 'dinner', piatto.id)
    const { body } = await api.get('/panel')
    expect(body.meals[0]).toMatchObject({
      name: 'Cena di pesce',
      imageUrl: 'https://esempio.it/b.jpg',
      steps: ['Inforna.', 'Condisci.'],
    })
    expect(body.tasks.map((t: { title: string }) => t.title)).toEqual(['Scongela il pesce'])
  })
})
