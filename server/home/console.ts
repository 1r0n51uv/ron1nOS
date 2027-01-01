// La PlayStation e il PC (HOME-004): le stesse regole dell'app del tablet
// all'ingresso (repo ron1n-home, casa/Ps5.kt e casa/Giochi.kt). Misure e
// comandi li dà la console stessa; se tace restano il gioco, il livello e i
// trofei di PlayStation Network. Un comando che manca è null.
import type { Entity, Registry } from './model.ts'
import type { HomeChoice, HomeOption } from './robot.ts'
import { ABSENT, list, num, str } from './values.ts'

export type HomeConsole = {
  name: string
  reachable: boolean
  on: boolean
  game: string | null
  level: number | null
  progress: number | null
  trophies: { platinum: number; gold: number; silver: number; bronze: number } | null
  // Da quando il gioco è in corso.
  since: string | null
  // Null se la console non parla.
  stats: {
    temperature: number | null
    watts: number | null
    fps: number | null
    fan: number | null
    freeGb: number | null
  } | null
  // L'ultimo trofeo vinto da quando è accesa.
  trophy: { name: string; grade: string } | null
  // I giochi che si possono avviare: con uno in corso va prima chiuso quello.
  games: { id: string; ready: boolean; options: HomeOption[] } | null
  light: HomeChoice | null
  // Le entità da premere (`press`), quando si può.
  wake: string | null
  rest: string | null
  off: string | null
}

export type HomePc = {
  state: 'playing' | 'on' | 'off'
  minutes: number
  // Il primo è quello in corso o l'ultimo.
  games: { title: string; minutes: number; last: string | null }[]
  wake: string | null
  off: string | null
}

// Vero se la console manda le sue misure, `unavailable` se è spenta o a riposo.
const ALIVE = 'binary_sensor.ps5_ps5_exporter'
const GAME = 'select.ps5_game_to_start'
export const START_GAME = 'button.ps5_start_game'
const LIGHT = 'select.ps5_light_colour'
const WAKE_PS5 = 'script.accendi_ps5'
const WAKE_PC = 'script.accendi_pc'
const PC = 'sensor.console_pc'
const PC_OFF = 'input_button.c0n50le_spegni_pc'

const LIGHTS: Record<string, string> = {
  System: 'Automatica',
  Blue: 'Blu',
  White: 'Bianca',
  Orange: 'Arancio',
  Purple: 'Viola',
  Pink: 'Rosa',
  Off: 'Spenta',
}
const GRADES: Record<string, string> = {
  bronze: 'bronzo',
  silver: 'argento',
  gold: 'oro',
  platinum: 'platino',
}
// Le voci dei giochi sono `Nome (CODICE)`.
const CODE = / \(([A-Z0-9]+)\)$/
const NAMELESS = 'Gioco senza nome'

// Un pulsante mai premuto è `unknown`, ma c'è.
const pressable = (e: Entity | undefined) => (e && e.state !== 'unavailable' ? e.entity_id : null)
const runnable = (e: Entity | undefined) => (e && !ABSENT.has(e.state) ? e.entity_id : null)

export function toConsole(
  states: Map<string, Entity>,
  registry: Registry,
  consoles: Set<string>,
): HomeConsole | null {
  const network = fromNetwork(states, registry, consoles)
  const alive = states.get(ALIVE)?.state
  const wake = runnable(states.get(WAKE_PS5))
  if (alive !== 'on') {
    if (!network && alive !== 'unavailable') return null
    const base = network ?? blank('PlayStation 5')
    // La console di solito parla e adesso no: è spenta o a riposo. Solo se la
    // rete dice che si sta giocando ha ragione lei.
    const silent = alive === 'unavailable' && !network?.playing
    const { playing: _, ...rest } = silent
      ? { ...base, reachable: true, on: base.reachable && base.active, game: null }
      : base
    return toPublic(rest, rest.on ? null : wake)
  }

  const value = (id: string) => {
    const s = states.get(id)?.state
    return s !== undefined && !ABSENT.has(s) ? s : null
  }
  const measure = (key: string) => {
    const v = value(`sensor.ps5_${key}`)
    return v !== null && Number.isFinite(Number(v)) ? Math.round(Number(v)) : null
  }
  const code = value('sensor.ps5_game_title_id')
  const options = list(states.get(GAME)?.attributes.options)
    .map(String)
    .map((v) => ({ value: v, name: v.replace(CODE, ''), code: CODE.exec(v)?.[1] }))
  // Finché non riconosce il gioco, la console dà il codice come titolo.
  const title = value('sensor.ps5_game')
  const installed = options.find((o) => o.code === code && o.name !== code)?.name
  const game =
    code === null ? null : ((title !== code ? title : null) ?? installed ?? network?.game ?? NAMELESS)
  const event = states.get('event.ps5_trophy')
  const trophy = event && event.state !== 'unavailable' ? str(event.attributes.trophy) : null
  const grade = GRADES[String(event?.attributes.event_type)]
  const light = states.get(LIGHT)
  const colors = light && light.state !== 'unavailable' ? list(light.attributes.options).map(String) : []
  const lights = Object.entries(LIGHTS)
    .filter(([v]) => colors.includes(v))
    .map(([v, name]) => ({ value: v, name }))
  // Home Assistant può mettere la stanza prima del nome: conta come finisce.
  const button = (end: string) =>
    [...states.values()]
      .map((e) => (e.entity_id.startsWith('button.') && e.entity_id.endsWith(end) ? pressable(e) : null))
      .find((id) => id !== null) ?? null
  const gameSelect = states.get(GAME)

  const base = network ?? blank('PlayStation 5')
  return {
    ...toPublic({ ...base, reachable: true, on: true, game }, null),
    since: code !== null ? (states.get('sensor.ps5_game_title_id')?.last_changed ?? null) : null,
    stats: {
      temperature: measure('temperature'),
      watts: measure('power'),
      fps: code !== null ? measure('frame_rate') : null,
      fan: measure('fan'),
      freeGb: measure('free_space'),
    },
    trophy: trophy && grade ? { name: trophy, grade } : null,
    games:
      gameSelect && pressable(gameSelect) && pressable(states.get(START_GAME)) && options.length
        ? {
            id: GAME,
            ready: code === null,
            options: options
              .map(({ value, name }) => ({ value, name }))
              .sort((a, b) => a.name.localeCompare(b.name, 'it')),
          }
        : null,
    light: lights.length
      ? {
          id: LIGHT,
          name: 'Luce',
          options: lights,
          value: lights.find((l) => l.value === light?.state)?.value ?? null,
        }
      : null,
    rest: button('ps5_rest_mode'),
    off: button('ps5_power_off'),
  }
}

type Base = Pick<HomeConsole, 'name' | 'reachable' | 'on' | 'game' | 'level' | 'progress' | 'trophies'>
type Network = Base & { playing: boolean; active: boolean }

const blank = (name: string): Network => ({
  name,
  reachable: true,
  on: false,
  game: null,
  level: null,
  progress: null,
  trophies: null,
  playing: false,
  active: false,
})

const toPublic = (b: Base, wake: string | null): HomeConsole => ({
  name: b.name,
  reachable: b.reachable,
  on: b.on,
  game: b.game,
  level: b.level,
  progress: b.progress,
  trophies: b.trophies,
  since: null,
  stats: null,
  trophy: null,
  games: null,
  light: null,
  wake,
  rest: null,
  off: null,
})

// La console secondo PlayStation Network.
function fromNetwork(states: Map<string, Entity>, registry: Registry, consoles: Set<string>): Network | null {
  const found = [...consoles].flatMap((id) => states.get(id) ?? [])
  const main = found.find((e) => e.state === 'playing') ?? found[0]
  if (!main) return null
  // Anche gli amici hanno livello e trofei: solo l'account ha l'abbonamento.
  const account = registry.entities.find(
    (e) => e.pl === 'playstation_network' && e.tk === 'ps_plus_status',
  )?.di
  const sensor = (key: string) => {
    const entry = registry.entities.find((e) => e.di === account && account && e.tk === key)
    const state = entry && states.get(entry.ei)?.state
    return state && !ABSENT.has(state) ? state : null
  }
  const count = (key: string) => {
    const v = sensor(key)
    return v !== null && Number.isFinite(Number(v)) ? Math.round(Number(v)) : null
  }
  const [platinum, gold, silver, bronze] = ['platinum', 'gold', 'silver', 'bronze'].map((t) =>
    count(`earned_trophies_${t}`),
  )
  const game = (main.state === 'playing' && str(main.attributes.media_title)) || sensor('now_playing')
  const reachable = !ABSENT.has(main.state)
  const active = reachable && main.state !== 'off'
  return {
    name: str(main.attributes.friendly_name) ?? 'PlayStation',
    reachable,
    on: game !== null || active,
    game,
    level: count('trophy_level'),
    progress: count('trophy_level_progress'),
    trophies:
      platinum !== null && gold !== null && silver !== null && bronze !== null
        ? { platinum, gold, silver, bronze }
        : null,
    playing: main.state === 'playing',
    active,
  }
}

const whole = (v: unknown) => Math.round(num(Number(v ?? 0)) ?? 0)

// Null se il PC non si è mai fatto vivo.
export function toPc(states: Map<string, Entity>): HomePc | null {
  const e = states.get(PC)
  if (!e) return null
  const games = list(e.attributes.giochi).flatMap((v) => {
    const g = (v ?? {}) as Record<string, unknown>
    const title = str(g.titolo)
    return title ? [{ title, minutes: whole(g.minuti), last: str(g.ultima) }] : []
  })
  if (!games.length && !['in_gioco', 'aperta', 'spenta'].includes(e.state)) return null
  const state = e.state === 'in_gioco' ? 'playing' : e.state === 'aperta' ? 'on' : 'off'
  return {
    state,
    minutes: whole(e.attributes.minuti_totali),
    games,
    wake: state === 'off' ? runnable(states.get(WAKE_PC)) : null,
    off: state === 'off' ? null : pressable(states.get(PC_OFF)),
  }
}
