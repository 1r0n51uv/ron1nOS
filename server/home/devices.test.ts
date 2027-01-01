// @vitest-environment node
// Robot, TV, PlayStation e PC (HOME-003, HOME-004), con i casi dell'app del tablet.
import { describe, expect, it } from 'vitest'

import { createApp } from '../app.ts'
import { fakeQbt } from '../testing/fake-qbt.ts'
import type { HomeAssistant } from './client.ts'
import type { Entity, Registry, RegistryEntry } from './model.ts'
import { meters, toHome } from './model.ts'

const e = (
  entity_id: string,
  state: string,
  attributes: Record<string, unknown> = {},
  last_changed?: string,
): Entity => ({ entity_id, state, attributes, last_changed })

const robot: Entity[] = [
  e('vacuum.r', 'docked', {
    friendly_name: 'Robot',
    fan_speed_list: ['quiet', 'max'],
    fan_speed: 'quiet',
    supported_features: 13116,
  }),
  e('sensor.r_batteria', '87', { device_class: 'battery' }),
  e('button.r_studio_lav', 'unknown', { friendly_name: 'Robot Studio lav' }),
  e('button.r_studio_asp', 'unknown', { friendly_name: 'Robot Studio asp' }),
  e('button.r_tutto', 'unavailable', { friendly_name: 'Robot Tutto' }),
  e('button.r_filtro', 'unknown', { friendly_name: 'Robot Azzera filtro' }),
  e('select.r_mocio', 'medium', { options: ['off', 'medium', 'super_deep'] }),
  e('select.base_vuota', 'unavailable', { options: ['light', 'smart_mode'] }),
  e('switch.base_polvere', 'off'),
  e('switch.base_asciuga', 'on'),
  e('switch.r_silenzio', 'unavailable'),
  e('switch.r_blocco', 'off'),
  e('number.r_volume', '60.0'),
  e('sensor.base_errore', 'water_empty'),
  e('binary_sensor.base_pulita', 'on'),
]
const r = (ei: string, di: string, tk?: string, more: Partial<RegistryEntry> = {}): RegistryEntry => ({
  ei,
  di,
  tk,
  pl: 'roborock',
  ...more,
})
const robotEntries: RegistryEntry[] = [
  r('vacuum.r', 'd', 'roborock'),
  r('sensor.r_batteria', 'd', undefined, { ec: 1 }),
  r('button.r_studio_lav', 'd', undefined, { en: 'Studio lav' }),
  r('button.r_studio_asp', 'd'),
  r('button.r_tutto', 'd', undefined, { en: 'Tutto' }),
  r('button.r_filtro', 'd', 'reset_air_filter_consumable', { ec: 0 }),
  r('select.r_mocio', 'd', 'mop_intensity', { ec: 0 }),
  r('select.base_vuota', 'b', 'dust_collection_mode', { ec: 0 }),
  r('switch.base_polvere', 'b', 'dust_emptying'),
  r('switch.base_asciuga', 'b', 'mop_drying'),
  r('switch.r_silenzio', 'd', 'dnd_switch', { ec: 0 }),
  r('switch.r_blocco', 'd', 'child_lock', { ec: 0 }),
  r('number.r_volume', 'd', 'volume', { ec: 0 }),
  r('sensor.base_errore', 'b', 'dock_error', { ec: 1 }),
  r('binary_sensor.base_pulita', 'b', 'clean_box_empty', { ec: 1 }),
]

const ps5: Entity[] = [
  e('binary_sensor.ps5_ps5_exporter', 'on'),
  e('sensor.ps5_game', 'unknown'),
  e('sensor.ps5_game_title_id', 'unknown', {}, '2027-01-01T10:00:00+00:00'),
  e('sensor.ps5_temperature', '58'),
  e('sensor.ps5_power', '74.4', { device_class: 'power' }),
  e('sensor.ps5_fan', '32'),
  e('sensor.ps5_frame_rate', '60'),
  e('sensor.ps5_free_space', '412.3'),
  e('event.ps5_trophy', '2026-12-30T10:00:00+00:00', { event_type: 'silver', trophy: 'Primo passo' }),
  e('select.ps5_game_to_start', 'unknown', { options: ['Zeta (PPSA00002)', 'Alfa (Remake) (PPSA00001)'] }),
  e('button.ps5_start_game', 'unknown'),
  e('button.ps5_rest_mode', 'unknown'),
  e('button.stanza_ps5_power_off', 'unknown'),
  e('select.ps5_light_colour', 'Blue', { options: ['System', 'Blue', 'Verde'] }),
  e('script.accendi_ps5', 'off'),
]
const pc: Entity[] = [
  e('sensor.console_pc', 'spenta', {
    minuti_totali: 7300,
    giochi: [{ titolo: 'Gioco PC', minuti: 7200, ultima: '2026-12-28T20:00:00Z' }, { minuti: 3 }],
  }),
  e('script.accendi_pc', 'off'),
  e('input_button.c0n50le_spegni_pc', 'unknown'),
]
const tv: Entity[] = [
  e('media_player.sala', 'idle', {
    friendly_name: 'TV',
    device_class: 'tv',
    source: 'it.ron1n.tvos',
    supported_features: 1,
  }),
  e('remote.sala', 'on'),
  e('script.accendi_tv', 'off'),
  e('sensor.tv_in_onda', 'riproduzione', {
    visto: 1000,
    titolo: 'Serie',
    sotto: 'S1 E2',
    posizione: 60,
    durata: 3000,
  }),
]
const tvEntries: RegistryEntry[] = [
  { ei: 'media_player.sala', di: 't' },
  { ei: 'remote.sala', di: 't' },
]

const reg = (entities: RegistryEntry[] = []): Registry => ({ areas: [], devices: [], entities })
// Gli stati con qualcuno cambiato, o tolto con null.
const change = (states: Entity[], changes: Record<string, string | Partial<Entity> | null>) =>
  states.flatMap((s) => {
    const c = changes[s.entity_id]
    if (c === undefined) return [s]
    return c === null ? [] : [{ ...s, ...(typeof c === 'string' ? { state: c } : c) }]
  })

describe('robot', () => {
  const home = toHome(robot, reg(robotEntries))
  const mine = home.robots[0]

  it('le routine hanno il nome di chi le ha fatte, la stanza e il lavoro', () => {
    expect(mine.routines.map((x) => [x.name, x.room, x.job, x.ready])).toEqual([
      ['Studio asp', 'Studio', 'Aspira', true],
      ['Studio lav', 'Studio', 'Lava', true],
      ['Tutto', null, null, false],
    ])
  })

  it('le regolazioni sono quelle che ha, con nomi leggibili', () => {
    expect(mine.settings.map((s) => [s.name, s.value])).toEqual([
      ['Aspirazione', 'quiet'],
      ['Acqua', 'medium'],
      ['Svuotamento', null],
    ])
    expect(mine.settings[1].options.map((o) => o.name)).toEqual(['Niente', 'Media', 'Super deep'])
    expect(mine.settings[2].options.map((o) => o.name)).toEqual(['Leggero', 'Smart'])
  })

  it('base, avvisi, opzioni, volume e carica', () => {
    expect(mine.base.map((b) => [b.name, b.running, b.ready])).toEqual([
      ['Svuota', false, true],
      ['Asciuga', true, true],
    ])
    expect(mine.alerts).toEqual(['Acqua finita'])
    expect(mine.switches.map((s) => [s.name, s.on])).toEqual([
      ['Non disturbare', null],
      ['Blocco bambini', false],
    ])
    expect(mine.volume).toEqual({ id: 'number.r_volume', value: 60 })
    expect(mine.locate).toBe(true)
    expect(home.devices).toMatchObject([{ id: 'vacuum.r', percent: 87 }])
  })

  it('lontano dalla base si può solo fermare quello che è in corso', () => {
    const away = toHome(change(robot, { 'vacuum.r': 'cleaning' }), reg(robotEntries)).robots[0]
    expect(away.base.map((b) => b.ready)).toEqual([false, true])
  })

  it('con due robot ognuno ha i suoi; un’altra marca ha solo la potenza', () => {
    const due = toHome([...robot, e('vacuum.s', 'docked')], reg([...robotEntries, r('vacuum.s', 'x')]))
    expect(due.robots.map((x) => x.routines.length)).toEqual([3, 0])
    expect(toHome(robot, reg()).robots[0].settings.map((s) => s.name)).toEqual(['Aspirazione'])
  })
})

describe('TV', () => {
  const players = (states: Entity[]) => toHome(states, reg(tvEntries)).players

  it('titolo e tempo li dice ron1n tvOS', () => {
    expect(players(tv)).toMatchObject([
      {
        title: 'Serie',
        subtitle: 'S1 E2',
        playing: true,
        remote: 'remote.sala',
        position: { seconds: 60, duration: 3000, at: '1970-01-01T00:16:40.000Z' },
      },
    ])
    expect(players(change(tv, { 'sensor.tv_in_onda': 'pausa' }))[0].playing).toBe(false)
    expect(players(change(tv, { 'media_player.sala': 'off' }))).toEqual([])
    expect(players(change(tv, { 'sensor.tv_in_onda': 'ferma' }))).toEqual([])
  })

  it('di un’altra app si vede il nome', () => {
    const app = { state: 'paused', attributes: { device_class: 'tv', source: 'Netflix' } }
    expect(players(change(tv, { 'sensor.tv_in_onda': 'ferma', 'media_player.sala': app }))).toMatchObject([
      { title: 'Netflix', subtitle: 'In pausa', playing: false },
    ])
  })

  it('con due TV non si indovina di quale si parla', () => {
    const due = [...tv, e('media_player.due', 'off', { device_class: 'tv' })]
    const home = toHome(due, reg(tvEntries))
    expect(home.players).toEqual([])
    expect(home.devices.map((d) => d.wake)).toEqual([null, null])
  })
})

describe('PlayStation e PC', () => {
  const console = (states: Entity[]) => toHome(states, reg()).console

  it('misure e comandi della console accesa', () => {
    expect(console(ps5)).toEqual({
      name: 'PlayStation 5',
      reachable: true,
      on: true,
      game: null,
      level: null,
      progress: null,
      trophies: null,
      since: null,
      stats: { temperature: 58, watts: 74, fps: null, fan: 32, freeGb: 412 },
      trophy: { name: 'Primo passo', grade: 'argento' },
      games: {
        id: 'select.ps5_game_to_start',
        ready: true,
        options: [
          { value: 'Alfa (Remake) (PPSA00001)', name: 'Alfa (Remake)' },
          { value: 'Zeta (PPSA00002)', name: 'Zeta' },
        ],
      },
      light: {
        id: 'select.ps5_light_colour',
        name: 'Luce',
        options: [
          { value: 'System', name: 'Automatica' },
          { value: 'Blue', name: 'Blu' },
        ],
        value: 'Blue',
      },
      wake: null,
      rest: 'button.ps5_rest_mode',
      off: 'button.stanza_ps5_power_off',
    })
  })

  it('con un gioco in corso non se ne avvia un altro, e il codice non si mostra', () => {
    const playing = (title: string, code = 'PPSA00002') =>
      console(change(ps5, { 'sensor.ps5_game': title, 'sensor.ps5_game_title_id': code }))
    expect(playing('Zeta')).toMatchObject({
      game: 'Zeta',
      since: '2027-01-01T10:00:00+00:00',
      stats: { fps: 60 },
      games: { ready: false },
    })
    expect(playing('PPSA00002')?.game).toBe('Zeta')
    expect(playing('PPSA00009', 'PPSA00009')?.game).toBe('Gioco senza nome')
  })

  it('a riposo resta solo accendi; quello che manca non si propone', () => {
    expect(console(change(ps5, { 'binary_sensor.ps5_ps5_exporter': 'unavailable' }))).toMatchObject({
      on: false,
      game: null,
      stats: null,
      games: null,
      light: null,
      wake: 'script.accendi_ps5',
      rest: null,
      off: null,
    })
    const meno = change(ps5, {
      'button.ps5_rest_mode': null,
      'button.ps5_start_game': 'unavailable',
      'select.ps5_light_colour': 'unavailable',
    })
    expect(console(meno)).toMatchObject({ rest: null, games: null, light: null })
  })

  it('il gioco di prima, detto dalla rete a console muta, non è in corso', () => {
    const rete: RegistryEntry[] = [
      { ei: 'media_player.ps', pl: 'playstation_network', di: 'c' },
      { ei: 'binary_sensor.plus', pl: 'playstation_network', di: 'a', tk: 'ps_plus_status' },
      { ei: 'sensor.ora', pl: 'playstation_network', di: 'a', tk: 'now_playing' },
    ]
    const states = (state: string) => [
      e('binary_sensor.ps5_ps5_exporter', 'unavailable'),
      e('media_player.ps', state, { friendly_name: 'PS5', media_title: 'Gioco' }),
      e('sensor.ora', 'Gioco'),
    ]
    expect(toHome(states('off'), reg(rete)).console).toMatchObject({ name: 'PS5', on: false, game: null })
    expect(toHome(states('playing'), reg(rete)).console).toMatchObject({ on: true, game: 'Gioco' })
  })

  it('i watt della PlayStation non sono di una presa', () => {
    const entries = [{ ei: 'sensor.ps5_power', di: 'ps5', pl: 'mqtt' }]
    expect(meters(ps5, reg(entries)).power).toEqual([])
  })

  it('il PC: giochi, accendi da spento e spegni da acceso', () => {
    expect(toHome(pc, reg()).pc).toEqual({
      state: 'off',
      minutes: 7300,
      games: [{ title: 'Gioco PC', minutes: 7200, last: '2026-12-28T20:00:00Z' }],
      wake: 'script.accendi_pc',
      off: null,
    })
    expect(toHome(change(pc, { 'sensor.console_pc': 'in_gioco' }), reg()).pc).toMatchObject({
      state: 'playing',
      wake: null,
      off: 'input_button.c0n50le_spegni_pc',
    })
    expect(toHome([], reg()).pc).toBeNull()
  })
})

describe('comandi', () => {
  async function act(action: Record<string, unknown>, changes: Parameters<typeof change>[1] = {}) {
    const calls: unknown[] = []
    const answers: Record<string, unknown> = {
      get_states: change([...robot, ...ps5, ...pc, ...tv], changes),
      'config/area_registry/list': [],
      'config/device_registry/list': [],
      'config/entity_registry/list_for_display': { entities: [...robotEntries, ...tvEntries] },
    }
    const ha: HomeAssistant = {
      call: (async (type: string, payload?: Record<string, unknown>) => {
        if (type !== 'call_service') return answers[type]
        const target = (payload!.target as { entity_id: string }).entity_id
        calls.push([payload!.domain, payload!.service, target, payload!.service_data])
      }) as HomeAssistant['call'],
    }
    const res = await createApp({ qbt: fakeQbt({}, []), home: { ha } }).request('/api/v1/home/actions', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(action),
    })
    return [res.status, calls]
  }
  const one = (domain: string, service: string, id: string, data?: unknown) => [
    204,
    [[domain, service, id, data]],
  ]

  it('robot', async () => {
    const id = 'vacuum.r'
    expect(await act({ action: 'robot', id, command: 'locate' })).toEqual(one('vacuum', 'locate', id))
    expect(await act({ action: 'robot', id, command: 'volume', volume: 70 })).toEqual(
      one('number', 'set_value', 'number.r_volume', { value: 70 }),
    )
    expect(await act({ action: 'press', id: 'button.r_studio_asp' })).toEqual(
      one('button', 'press', 'button.r_studio_asp'),
    )
    expect(await act({ action: 'select', id, value: 'max' })).toEqual(
      one('vacuum', 'set_fan_speed', id, { fan_speed: 'max' }),
    )
    expect(await act({ action: 'select', id: 'select.r_mocio', value: 'off' })).toEqual(
      one('select', 'select_option', 'select.r_mocio', { option: 'off' }),
    )
    expect(await act({ action: 'switch', id: 'switch.base_polvere', on: true })).toEqual(
      one('switch', 'turn_on', 'switch.base_polvere'),
    )
    expect(await act({ action: 'switch', id: 'switch.r_blocco', on: true })).toEqual(
      one('switch', 'turn_on', 'switch.r_blocco'),
    )
  })

  it('TV: telecomando e risveglio', async () => {
    const id = 'media_player.sala'
    expect(await act({ action: 'player', id, command: 'forward' })).toEqual(
      one('remote', 'send_command', 'remote.sala', { command: 'FAST_FORWARD' }),
    )
    expect(await act({ action: 'switch', id, on: true }, { [id]: 'unavailable' })).toEqual(
      one('script', 'turn_on', 'script.accendi_tv'),
    )
  })

  it('PlayStation e PC', async () => {
    expect(await act({ action: 'game', id: 'select.ps5_game_to_start', value: 'Zeta (PPSA00002)' })).toEqual([
      204,
      [
        ['select', 'select_option', 'select.ps5_game_to_start', { option: 'Zeta (PPSA00002)' }],
        ['button', 'press', 'button.ps5_start_game', undefined],
      ],
    ])
    expect(await act({ action: 'select', id: 'select.ps5_light_colour', value: 'System' })).toEqual(
      one('select', 'select_option', 'select.ps5_light_colour', { option: 'System' }),
    )
    expect(await act({ action: 'press', id: 'button.ps5_rest_mode' })).toEqual(
      one('button', 'press', 'button.ps5_rest_mode'),
    )
    expect(await act({ action: 'press', id: 'script.accendi_pc' })).toEqual(
      one('script', 'turn_on', 'script.accendi_pc'),
    )
    expect(
      await act({ action: 'press', id: 'input_button.c0n50le_spegni_pc' }, { 'sensor.console_pc': 'aperta' }),
    ).toEqual(one('input_button', 'press', 'input_button.c0n50le_spegni_pc'))
  })

  it('quello che ora non si può dare è rifiutato', async () => {
    const no = [404, []]
    // Una routine senza cloud, il filtro, lo script di una console accesa, il PC già spento.
    for (const id of [
      'button.r_tutto',
      'button.r_filtro',
      'script.accendi_ps5',
      'input_button.c0n50le_spegni_pc',
      'script.altro',
    ])
      expect(await act({ action: 'press', id }), id).toEqual(no)
    expect(await act({ action: 'select', id: 'select.r_mocio', value: 'boh' })).toEqual(no)
    expect(await act({ action: 'select', id: 'select.ps5_game_to_start', value: 'x' })).toEqual(no)
    expect(await act({ action: 'switch', id: 'switch.r_silenzio', on: true })).toEqual(no)
    expect(
      await act({ action: 'switch', id: 'switch.base_polvere', on: true }, { 'vacuum.r': 'cleaning' }),
    ).toEqual(no)
    expect(
      await act(
        { action: 'game', id: 'select.ps5_game_to_start', value: 'Zeta (PPSA00002)' },
        { 'sensor.ps5_game_title_id': 'PPSA00001' },
      ),
    ).toEqual(no)
    expect(
      await act({ action: 'player', id: 'media_player.sala', command: 'volume_up' }, { 'remote.sala': null }),
    ).toEqual(no)
  })
})
