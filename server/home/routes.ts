// Rotte della casa sotto /api/v1/home (HOME-001, HOME-002).
import { Hono } from 'hono'
import { z } from 'zod'

import { check, readJson } from '../nutrition/http.ts'
import type { HomeAssistant } from './client.ts'
import { HomeNotConfiguredError } from './client.ts'
import type { Entity, Forecast, HomeState, Registry, Statistic } from './model.ts'
import { ENERGY_HOURS, meters, tintData, TINTS, toEnergy, toHome, weatherId, withForecast } from './model.ts'

// Un dispositivo che la casa non mostra non si comanda.
export class HomeTargetError extends Error {}

const id = z.string().regex(/^[a-z_]+\.[a-z0-9_]+$/)
export const HomeAction = z.discriminatedUnion('action', [
  z.object({ action: z.literal('switch'), id, on: z.boolean() }),
  z.object({
    action: z.literal('light'),
    id,
    percent: z.number().int().min(1).max(100).optional(),
    tint: z.enum(TINTS).optional(),
  }),
  z.object({ action: z.literal('robot'), id, command: z.enum(['start', 'pause', 'dock']) }),
  z.object({
    action: z.literal('player'),
    id,
    command: z.enum(['play', 'pause', 'next', 'previous', 'volume']),
    volume: z.number().int().min(0).max(100).optional(),
  }),
  z.object({ action: z.literal('scene'), id }),
  z.object({ action: z.literal('automation'), id, active: z.boolean() }),
])
export type HomeAction = z.infer<typeof HomeAction>

const ROBOT = { start: 'start', pause: 'pause', dock: 'return_to_base' } as const
const PLAYER = {
  play: 'media_play',
  pause: 'media_pause',
  next: 'media_next_track',
  previous: 'media_previous_track',
  volume: 'volume_set',
} as const
const SWITCHABLE = ['light', 'plug', 'tv']

type Service = { domain: string; service: string; data?: Record<string, unknown> }

export function toService(
  a: HomeAction,
  home: Pick<HomeState, 'devices' | 'players' | 'scenes' | 'automations'>,
  states: Entity[],
): Service {
  const device = home.devices.find((d) => d.id === a.id)
  const domain = a.id.split('.')[0]
  const known = (ok: boolean) => {
    if (!ok) throw new HomeTargetError('Dispositivo sconosciuto')
  }
  switch (a.action) {
    case 'switch':
      known(device !== undefined && SWITCHABLE.includes(device.kind))
      return { domain, service: a.on ? 'turn_on' : 'turn_off' }
    case 'light': {
      known(device?.light != null && (a.tint === undefined || device.light.tints.includes(a.tint)))
      const entity = states.find((s) => s.entity_id === a.id)!
      return {
        domain,
        service: 'turn_on',
        data: {
          ...(a.percent !== undefined && { brightness_pct: a.percent }),
          ...(a.tint && tintData(entity, a.tint)),
        },
      }
    }
    case 'robot':
      known(device?.kind === 'robot')
      return { domain, service: ROBOT[a.command] }
    case 'player':
      known(home.players.some((p) => p.id === a.id))
      if (a.command === 'volume') {
        known(a.volume !== undefined)
        return { domain, service: PLAYER.volume, data: { volume_level: a.volume! / 100 } }
      }
      return { domain, service: PLAYER[a.command] }
    case 'scene':
      known(home.scenes.some((s) => s.id === a.id))
      return { domain, service: 'turn_on' }
    case 'automation':
      known(home.automations.some((x) => x.id === a.id))
      return { domain, service: a.active ? 'turn_on' : 'turn_off' }
  }
}

type Deps = { ha?: HomeAssistant; now?: () => Date }

export function homeRoutes({ ha, now = () => new Date() }: Deps) {
  const app = new Hono()

  // Stanze e nomi cambiano di rado, previsioni e consumi piano: si rileggono
  // ogni tanto, gli stati sempre.
  function cached<T>(ms: number, read: () => Promise<T>) {
    let last: { at: number; value: Promise<T> } | null = null
    return () => {
      if (!last || now().getTime() - last.at >= ms) {
        const value = read()
        const mine = { at: now().getTime(), value }
        last = mine
        value.catch(() => {
          if (last === mine) last = null
        })
      }
      return last.value
    }
  }

  const client = () => {
    if (!ha) throw new HomeNotConfiguredError()
    return ha
  }
  const states = () => client().call<Entity[]>('get_states')
  const registry = cached(60_000, async (): Promise<Registry> => {
    const [areas, devices, display] = await Promise.all([
      client().call<Registry['areas']>('config/area_registry/list'),
      client().call<Registry['devices']>('config/device_registry/list'),
      client().call<{ entities: Registry['entities'] }>('config/entity_registry/list_for_display'),
    ])
    return { areas, devices, entities: display.entities }
  })
  const forecast = cached(15 * 60_000, async () => {
    const target = weatherId(await states(), await registry())
    if (!target) return { hourly: [], daily: [] }
    const read = async (type: 'hourly' | 'daily') => {
      const res = await client().call<{ response?: Record<string, { forecast?: Forecast[] }> }>(
        'call_service',
        {
          domain: 'weather',
          service: 'get_forecasts',
          service_data: { type },
          target: { entity_id: target },
          return_response: true,
        },
      )
      return res.response?.[target]?.forecast ?? []
    }
    const [hourly, daily] = await Promise.all([read('hourly'), read('daily')])
    return { hourly, daily }
  })
  const energy = cached(5 * 60_000, async () => {
    const { power, energy } = meters(await states(), await registry())
    if (!power.length && !energy.length) return null
    const at = now()
    const read = (period: string, start: Date, ids: string[], types: string[]) =>
      ids.length
        ? client().call<Record<string, Statistic[]>>('recorder/statistics_during_period', {
            start_time: start.toISOString(),
            period,
            statistic_ids: ids,
            types,
          })
        : Promise.resolve({})
    // La giornata comincia a mezzanotte nel fuso di Home Assistant: l'ultima
    // riga di quelle giornaliere è oggi.
    const [daily, fine] = await Promise.all([
      read('day', new Date(at.getTime() - 86_400_000), energy, ['change']),
      read(
        '5minute',
        new Date(at.getTime() - ENERGY_HOURS * 3_600_000),
        power.map((p) => p.id),
        ['mean'],
      ),
    ])
    return toEnergy(daily, fine, new Map(power.map((p) => [p.id, p.factor])), at)
  })

  app.get('/', async (c) => {
    const [entities, names] = await Promise.all([states(), registry()])
    const home = toHome(entities, names)
    // Senza previsioni o consumi il resto della casa si vede lo stesso.
    const [weather, used] = await Promise.all([
      forecast().catch(() => ({ hourly: [], daily: [] })),
      energy().catch(() => null),
    ])
    return c.json({
      ...home,
      weather: withForecast(home.weather, weather.hourly, weather.daily, now()),
      energy: used,
    } satisfies HomeState)
  })

  app.post('/actions', async (c) => {
    const action = check(HomeAction, await readJson(c, z.unknown()))
    const [entities, names] = await Promise.all([states(), registry()])
    const { domain, service, data } = toService(action, toHome(entities, names), entities)
    await client().call('call_service', {
      domain,
      service,
      ...(data && { service_data: data }),
      target: { entity_id: action.id },
    })
    return c.body(null, 204)
  })

  return app
}
