// @vitest-environment node
import { describe, expect, it, vi } from 'vitest'

import { createApp } from '../app.ts'
import { fakeQbt } from '../testing/fake-qbt.ts'
import type { HomeAssistant } from './client.ts'
import { createHomeAssistant, HomeUnavailableError } from './client.ts'
import type { Entity, Registry } from './model.ts'
import { toEnergy, toHome, withForecast } from './model.ts'

const e = (entity_id: string, state: string, attributes: Record<string, unknown> = {}): Entity => ({
  entity_id,
  state,
  attributes,
})

const states: Entity[] = [
  e('light.sala', 'on', {
    friendly_name: 'Luce sala',
    brightness: 128,
    supported_color_modes: ['color_temp', 'xy'],
    color_mode: 'color_temp',
    color_temp_kelvin: 2750,
  }),
  e('light.scala', 'off', { friendly_name: 'Scala', supported_color_modes: ['onoff'] }),
  e('switch.pc_presa', 'on', { friendly_name: 'PC Presa' }),
  e('sensor.pc_potenza', '81.6', { device_class: 'power', unit_of_measurement: 'W' }),
  e('sensor.pc_energia', '12', { device_class: 'energy', state_class: 'total_increasing' }),
  e('switch.base_lavaggio', 'off', { friendly_name: 'Lavaggio' }),
  e('switch.pc_led', 'on', { friendly_name: 'LED' }),
  e('vacuum.robot', 'docked', { friendly_name: 'Robot', battery_level: 90 }),
  e('media_player.tv', 'unavailable', { friendly_name: 'TV', device_class: 'tv' }),
  e('media_player.cassa', 'playing', {
    friendly_name: 'Cassa',
    media_title: 'Brano',
    media_artist: 'Artista',
    volume_level: 0.3,
    supported_features: 1 | 4 | 32,
  }),
  e('media_player.console', 'playing', { friendly_name: 'Console', media_title: 'Gioco' }),
  e('sensor.trofei_livello', '120'),
  e('sensor.trofei_progresso', '55'),
  e('sensor.platino', '1'),
  e('sensor.oro', '2'),
  e('sensor.argento', '3'),
  e('sensor.bronzo', '4'),
  e('scene.zeta', 'unknown', { friendly_name: 'Zeta', entity_id: [] }),
  e('scene.notte', 'unknown', { friendly_name: 'Notte', entity_id: ['light.sala', 'switch.pc_presa'] }),
  e('automation.sera', 'on', { friendly_name: 'Sera', last_triggered: '2026-12-27T17:00:00+00:00' }),
  e('weather.casa', 'rainy', { temperature: 7.6 }),
]
const registry: Registry = {
  areas: [{ area_id: 'sala', name: 'Sala' }],
  devices: [
    { id: 'd-pc', name: 'Smart plug', name_by_user: 'PC', area_id: 'sala' },
    { id: 'd-ps', name: 'Account', area_id: null },
  ],
  entities: [
    { ei: 'light.sala', ai: 'sala' },
    { ei: 'switch.pc_presa', di: 'd-pc', lb: ['conferma'] },
    { ei: 'sensor.pc_potenza', di: 'd-pc' },
    { ei: 'sensor.pc_energia', di: 'd-pc' },
    { ei: 'switch.pc_led', di: 'd-pc', ec: 0 },
    { ei: 'switch.base_lavaggio', pl: 'roborock' },
    { ei: 'media_player.console', pl: 'playstation_network', di: 'd-console' },
    { ei: 'binary_sensor.abbonamento', pl: 'playstation_network', di: 'd-ps', tk: 'ps_plus_status' },
    { ei: 'sensor.trofei_livello', pl: 'playstation_network', di: 'd-ps', tk: 'trophy_level' },
    { ei: 'sensor.trofei_progresso', pl: 'playstation_network', di: 'd-ps', tk: 'trophy_level_progress' },
    { ei: 'sensor.platino', pl: 'playstation_network', di: 'd-ps', tk: 'earned_trophies_platinum' },
    { ei: 'sensor.oro', pl: 'playstation_network', di: 'd-ps', tk: 'earned_trophies_gold' },
    { ei: 'sensor.argento', pl: 'playstation_network', di: 'd-ps', tk: 'earned_trophies_silver' },
    { ei: 'sensor.bronzo', pl: 'playstation_network', di: 'd-ps', tk: 'earned_trophies_bronze' },
  ],
}

describe('modello della casa', () => {
  const home = toHome(states, registry)
  const device = (id: string) => home.devices.find((d) => d.id === id)

  it('mostra luci, prese, TV e robot, prima quelli con una stanza', () => {
    expect(home.devices.map((d) => [d.name, d.kind, d.room])).toEqual([
      ['Luce sala', 'light', 'Sala'],
      ['PC', 'plug', 'Sala'],
      ['Scala', 'light', null],
      ['TV', 'tv', null],
      ['Robot', 'robot', null],
    ])
  })

  it('luminosità, tinta, watt, conferma e TV che dorme', () => {
    expect(device('light.sala')).toMatchObject({ on: true, percent: 50, light: { tint: 'warm' } })
    expect(device('light.sala')?.light?.tints).toHaveLength(7)
    expect(device('light.scala')).toMatchObject({ on: false, percent: null, light: null })
    expect(device('switch.pc_presa')).toMatchObject({ watts: 82, confirm: true })
    expect(device('media_player.tv')).toMatchObject({ on: false, reachable: false, asleep: true })
    expect(device('vacuum.robot')).toMatchObject({ on: false, percent: 90 })
  })

  it('riconosce una tinta anche se la luce la arrotonda', () => {
    const viola = e('light.x', 'on', {
      supported_color_modes: ['rgb'],
      color_mode: 'rgb',
      rgb_color: [137, 82, 255],
    })
    expect(toHome([viola], { areas: [], devices: [], entities: [] }).devices[0].light?.tint).toBe('violet')
  })

  it('scene in primo piano, lettori, console, automazioni e meteo', () => {
    expect(home.scenes.map((s) => s.name)).toEqual(['Notte', 'Zeta'])
    expect(home.scenes[0].devices).toEqual(['Luce sala', 'PC'])
    expect(home.players).toEqual([
      {
        id: 'media_player.cassa',
        name: 'Cassa',
        title: 'Brano',
        subtitle: 'Artista',
        playing: true,
        volume: 30,
        can: { pause: true, next: true, previous: false, volume: true },
        remote: null,
        position: null,
      },
    ])
    expect(home.console).toMatchObject({
      name: 'Console',
      reachable: true,
      on: true,
      game: 'Gioco',
      level: 120,
      progress: 55,
      trophies: { platinum: 1, gold: 2, silver: 3, bronze: 4 },
    })
    expect(home.automations).toEqual([
      {
        id: 'automation.sera',
        name: 'Sera',
        active: true,
        reachable: true,
        lastRun: '2026-12-27T17:00:00+00:00',
      },
    ])
    expect(home.weather).toMatchObject({ condition: 'rainy', temperature: 8 })
  })

  it('previsioni: minima, massima e solo le ore che vengono', () => {
    const now = new Date('2026-12-28T10:30:00Z')
    const w = withForecast(
      home.weather,
      [
        { datetime: '2026-12-28T10:00:00Z', temperature: 7, condition: 'rainy' },
        { datetime: '2026-12-28T11:00:00Z', temperature: 7.6, condition: 'cloudy' },
      ],
      [{ datetime: '2026-12-28T11:00:00Z', temperature: 9.4, templow: 2.2 }],
      now,
    )
    expect(w).toMatchObject({ min: 2, max: 9 })
    expect(w?.hours).toEqual([{ at: '2026-12-28T11:00:00.000Z', condition: 'cloudy', temperature: 8 }])
  })

  it('consumi: oggi e le ultime ore; la riga di ieri non è oggi', () => {
    const now = new Date('2026-12-28T10:30:00Z')
    const h = (t: string) => Date.parse(t)
    const power = {
      a: Array.from({ length: 12 }, (_, i) => ({
        start: h('2026-12-28T09:00:00Z') + i * 300_000,
        mean: 1000,
      })),
      b: [{ start: h('2026-12-28T10:00:00Z'), mean: 0.12 }],
    }
    const factors = new Map([
      ['a', 1],
      ['b', 1000],
    ])
    const oggi = toEnergy({ x: [{ start: h('2026-12-27T23:00:00Z'), change: 1.2345 }] }, power, factors, now)
    expect(oggi.todayKwh).toBe(1.235)
    expect(oggi.hours.slice(-2)).toEqual([1, 0.01])
    expect(
      toEnergy({ x: [{ start: h('2026-12-26T23:00:00Z'), change: 5 }] }, {}, factors, now).todayKwh,
    ).toBe(0)
  })
})

describe('rotte', () => {
  function appWith(overrides: Record<string, unknown> = {}) {
    const calls: { type: string; payload?: Record<string, unknown> }[] = []
    const answers: Record<string, unknown> = {
      get_states: states,
      'config/area_registry/list': registry.areas,
      'config/device_registry/list': registry.devices,
      'config/entity_registry/list_for_display': { entities: registry.entities },
      'recorder/statistics_during_period': {},
      call_service: { response: {} },
      ...overrides,
    }
    const ha: HomeAssistant = {
      call: (async (type: string, payload?: Record<string, unknown>) => {
        calls.push({ type, payload })
        if (answers[type] instanceof Error) throw answers[type]
        return answers[type]
      }) as HomeAssistant['call'],
    }
    const app = createApp({ qbt: fakeQbt({}, []), home: { ha } })
    const act = (body: unknown) =>
      app.request('/api/v1/home/actions', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(body),
      })
    const services = () =>
      calls.filter((c) => c.type === 'call_service' && c.payload?.domain !== 'weather').map((c) => c.payload)
    return { app, act, services }
  }

  it('dà la casa anche se consumi e previsioni non rispondono', async () => {
    const { app } = appWith({ 'recorder/statistics_during_period': new HomeUnavailableError('x') })
    const res = await app.request('/api/v1/home')
    expect(res.status).toBe(200)
    const body = (await res.json()) as { devices: unknown[]; energy: unknown }
    expect(body.devices).toHaveLength(5)
    expect(body.energy).toBeNull()
  })

  it.each([
    [{ action: 'switch', id: 'light.sala', on: false }, 'light', 'turn_off', undefined],
    [{ action: 'light', id: 'light.sala', percent: 40 }, 'light', 'turn_on', { brightness_pct: 40 }],
    [{ action: 'light', id: 'light.sala', tint: 'cool' }, 'light', 'turn_on', { color_temp_kelvin: 6500 }],
    [{ action: 'light', id: 'light.sala', tint: 'pink' }, 'light', 'turn_on', { rgb_color: [255, 70, 150] }],
    [{ action: 'robot', id: 'vacuum.robot', command: 'dock' }, 'vacuum', 'return_to_base', undefined],
    [
      { action: 'player', id: 'media_player.cassa', command: 'next' },
      'media_player',
      'media_next_track',
      undefined,
    ],
    [
      { action: 'player', id: 'media_player.cassa', command: 'volume', volume: 35 },
      'media_player',
      'volume_set',
      { volume_level: 0.35 },
    ],
    [{ action: 'scene', id: 'scene.notte' }, 'scene', 'turn_on', undefined],
    [{ action: 'automation', id: 'automation.sera', active: false }, 'automation', 'turn_off', undefined],
  ])('%o', async (action, domain, service, data) => {
    const { act, services } = appWith()
    expect((await act(action)).status).toBe(204)
    expect(services()).toEqual([
      { domain, service, ...(data && { service_data: data }), target: { entity_id: action.id } },
    ])
  })

  it('comanda solo quello che si vede', async () => {
    const { act, services } = appWith()
    for (const action of [
      { action: 'switch', id: 'switch.base_lavaggio', on: true },
      { action: 'switch', id: 'switch.pc_led', on: false },
      { action: 'switch', id: 'vacuum.robot', on: true },
      { action: 'switch', id: 'lock.porta', on: true },
      { action: 'light', id: 'light.scala', percent: 10 },
      { action: 'scene', id: 'scene.altra' },
    ]) {
      expect((await act(action)).status, JSON.stringify(action)).toBe(404)
    }
    for (const action of [null, { action: 'altro' }, { action: 'switch', id: 'a b', on: true }]) {
      expect((await act(action)).status).toBe(400)
    }
    expect(services()).toEqual([])
  })

  it('503 senza token, 502 se Home Assistant non risponde', async () => {
    const senza = await createApp({ qbt: fakeQbt({}, []) }).request('/api/v1/home')
    expect([senza.status, ((await senza.json()) as { error: string }).error]).toEqual([503, 'home_disabled'])
    vi.spyOn(console, 'warn').mockImplementation(() => {})
    const giu = await appWith({ get_states: new HomeUnavailableError('giù') }).app.request('/api/v1/home')
    expect(giu.status).toBe(502)
  })
})

describe('collegamento', () => {
  class FakeSocket {
    static opened: FakeSocket[] = []
    sent: Record<string, unknown>[] = []
    onmessage?: (m: { data: string }) => void
    onclose?: () => void
    onerror?: () => void
    url: string
    constructor(url: string) {
      this.url = url
      FakeSocket.opened.push(this)
      queueMicrotask(() => this.receive({ type: 'auth_required' }))
    }
    receive(msg: unknown) {
      this.onmessage?.({ data: JSON.stringify(msg) })
    }
    send(text: string) {
      const msg = JSON.parse(text) as Record<string, unknown>
      this.sent.push(msg)
      if (msg.type === 'auth')
        this.receive({ type: msg.access_token === 'buono' ? 'auth_ok' : 'auth_invalid' })
      if (msg.type === 'ping') this.receive({ id: msg.id, type: 'result', success: true, result: 'pong' })
      if (msg.type === 'no')
        this.receive({ id: msg.id, type: 'result', success: false, error: { message: 'vietato' } })
    }
    close() {}
  }
  const create = (token: string) => {
    FakeSocket.opened = []
    return createHomeAssistant({
      url: 'http://ha:8123',
      token,
      timeoutMs: 50,
      connect: (u) => new FakeSocket(u) as unknown as WebSocket,
    })
  }

  it('entra una volta, riusa il collegamento e lo riapre quando cade', async () => {
    const ha = create('buono')
    expect(await Promise.all([ha.call('ping'), ha.call('ping')])).toEqual(['pong', 'pong'])
    expect(FakeSocket.opened).toHaveLength(1)
    expect(FakeSocket.opened[0].url).toBe('ws://ha:8123/api/websocket')
    const attesa = ha.call('lento')
    await Promise.resolve()
    await Promise.resolve()
    FakeSocket.opened[0].onclose?.()
    await expect(attesa).rejects.toBeInstanceOf(HomeUnavailableError)
    expect(await ha.call('ping')).toBe('pong')
    expect(FakeSocket.opened).toHaveLength(2)
  })

  it('token sbagliato, rifiuto e silenzio sono errori', async () => {
    await expect(create('no').call('ping')).rejects.toThrow('token rifiutato')
    await expect(create('buono').call('no')).rejects.toThrow('vietato')
    await expect(create('buono').call('lento')).rejects.toThrow('nessuna risposta')
  })
})
