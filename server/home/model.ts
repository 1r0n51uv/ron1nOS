// Da Home Assistant al contratto di api/openapi.yaml (HOME-001): le stesse
// regole dell'app del tablet all'ingresso (repo ron1n-home, casa/Casa.kt).

export type Entity = { entity_id: string; state: string; attributes: Record<string, unknown> }
export type Area = { area_id: string; name: string }
export type Device = {
  id: string
  name: string | null
  name_by_user?: string | null
  area_id: string | null
}
// Le chiavi corte di `config/entity_registry/list_for_display`.
export type RegistryEntry = {
  ei: string
  di?: string
  ai?: string
  pl?: string
  tk?: string
  ec?: number
  hb?: boolean
  lb?: string[]
}
export type Registry = { areas: Area[]; devices: Device[]; entities: RegistryEntry[] }

export type DeviceKind = 'light' | 'plug' | 'tv' | 'robot'
export const TINTS = ['warm', 'neutral', 'cool', 'blue', 'violet', 'pink', 'green'] as const
export type Tint = (typeof TINTS)[number]

const TINT_VALUES: Record<Tint, { kelvin?: number; rgb: [number, number, number] }> = {
  warm: { kelvin: 2700, rgb: [255, 169, 87] },
  neutral: { kelvin: 4000, rgb: [255, 209, 163] },
  cool: { kelvin: 6500, rgb: [255, 249, 253] },
  blue: { rgb: [60, 140, 255] },
  violet: { rgb: [140, 80, 255] },
  pink: { rgb: [255, 70, 150] },
  green: { rgb: [40, 220, 120] },
}

export type HomeDevice = {
  id: string
  name: string
  room: string | null
  kind: DeviceKind
  state: string
  on: boolean
  reachable: boolean
  // Una TV spenta da tanto si stacca dalla rete: non è un guasto.
  asleep: boolean
  // Luminosità di una luce o carica del robot.
  percent: number | null
  watts: number | null
  // Prima di spegnerlo si chiede conferma: etichetta `conferma` in Home Assistant.
  confirm: boolean
  // Solo per le luci che si regolano: le tinte che sanno fare e quella di adesso.
  light: { tints: Tint[]; tint: Tint | null } | null
}

export type HomeState = {
  scenes: { id: string; name: string; devices: string[] }[]
  devices: HomeDevice[]
  players: {
    id: string
    name: string
    title: string
    subtitle: string | null
    playing: boolean
    volume: number | null
    can: { pause: boolean; next: boolean; previous: boolean; volume: boolean }
  }[]
  console: {
    name: string
    reachable: boolean
    on: boolean
    game: string | null
    level: number | null
    progress: number | null
    trophies: { platinum: number; gold: number; silver: number; bronze: number } | null
  } | null
  weather: {
    condition: string
    temperature: number | null
    min: number | null
    max: number | null
    hours: { at: string; condition: string; temperature: number }[]
  } | null
  automations: { id: string; name: string; active: boolean; reachable: boolean; lastRun: string | null }[]
  energy: { todayKwh: number; hours: number[] } | null
}

export type Forecast = { datetime: string; condition?: string; temperature?: number; templow?: number }
export type Statistic = { start: number; mean?: number | null; change?: number | null }

const ABSENT = new Set(['unavailable', 'unknown'])
const KINDS: Record<string, DeviceKind> = {
  light: 'light',
  switch: 'plug',
  media_player: 'tv',
  vacuum: 'robot',
}
const KIND_ORDER: DeviceKind[] = ['light', 'plug', 'tv', 'robot']
// Gli interruttori della base del robot (lavaggio, svuotamento) non sono
// prese: un tocco per sbaglio li farebbe partire.
const ROBOT_PLATFORMS = new Set(['roborock'])
const COLOR_MODES = new Set(['hs', 'xy', 'rgb', 'rgbw', 'rgbww'])
const FIRST_SCENES = ['esco', 'rientro', 'notte']

const domain = (id: string) => id.split('.')[0]
const num = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? v : null)
const str = (v: unknown) => (typeof v === 'string' && v.trim() ? v : null)
const list = (v: unknown) => (Array.isArray(v) ? (v as unknown[]) : [])
const byName = (a: { name: string }, b: { name: string }) => a.name.localeCompare(b.name, 'it')

function visibleEntities(states: Entity[], registry: Registry) {
  const info = new Map(registry.entities.map((e) => [e.ei, e]))
  const visible = states.filter((s) => {
    const e = info.get(s.entity_id)
    const robotBase = ROBOT_PLATFORMS.has(e?.pl ?? '') && domain(s.entity_id) === 'switch'
    return !(e && (e.ec !== undefined || e.hb || robotBase))
  })
  return { info, visible }
}

const isPower = (e: Entity) =>
  domain(e.entity_id) === 'sensor' && e.attributes.device_class === 'power' && !ABSENT.has(e.state)

// I sensori di potenza e di energia delle prese, per i consumi di oggi.
export function meters(states: Entity[], registry: Registry) {
  const { info, visible } = visibleEntities(states, registry)
  const sensors = visible.filter((e) => domain(e.entity_id) === 'sensor' && info.get(e.entity_id)?.di)
  return {
    power: sensors
      .filter((e) => e.attributes.device_class === 'power')
      .map((e) => ({ id: e.entity_id, factor: e.attributes.unit_of_measurement === 'kW' ? 1000 : 1 })),
    energy: sensors
      .filter(
        (e) =>
          e.attributes.device_class === 'energy' &&
          ['total', 'total_increasing'].includes(String(e.attributes.state_class)),
      )
      .map((e) => e.entity_id),
  }
}

export function weatherId(states: Entity[], registry: Registry) {
  return visibleEntities(states, registry).visible.find(
    (e) => domain(e.entity_id) === 'weather' && !ABSENT.has(e.state),
  )?.entity_id
}

function tintOf(e: Entity, tints: Tint[]): Tint | null {
  if (e.attributes.color_mode === 'color_temp') {
    const kelvin = num(e.attributes.color_temp_kelvin)
    return (
      tints.find((t) => {
        const k = TINT_VALUES[t].kelvin
        return kelvin !== null && k !== undefined && Math.abs(k - kelvin) <= 150
      }) ?? null
    )
  }
  const rgb = list(e.attributes.rgb_color).map(Number)
  if (rgb.length !== 3) return null
  // Le luci arrotondano il colore e lo riportano al massimo della luminosità.
  const full = (c: number[]) => c.map((v) => (v * 255) / Math.max(1, ...c))
  const now = full(rgb)
  return tints.find((t) => full(TINT_VALUES[t].rgb).every((v, i) => Math.abs(v - now[i]) <= 25)) ?? null
}

function lightOf(e: Entity): HomeDevice['light'] {
  const modes = list(e.attributes.supported_color_modes).map(String)
  if (!modes.some((m) => m !== 'onoff')) return null
  const colors = modes.some((m) => COLOR_MODES.has(m))
  const whites = modes.includes('color_temp')
  const tints = TINTS.filter((t) => colors || (whites && TINT_VALUES[t].kelvin !== undefined))
  return { tints, tint: e.state === 'on' ? tintOf(e, tints) : null }
}

// I dati per `light.turn_on` con questa tinta.
export function tintData(e: Entity, tint: Tint) {
  const { kelvin, rgb } = TINT_VALUES[tint]
  const whites = list(e.attributes.supported_color_modes).includes('color_temp')
  return whites && kelvin ? { color_temp_kelvin: kelvin } : { rgb_color: rgb }
}

export function toHome(states: Entity[], registry: Registry): Omit<HomeState, 'energy'> {
  const { info, visible } = visibleEntities(states, registry)
  const areas = new Map(registry.areas.map((a) => [a.area_id, a.name]))
  const hardware = new Map(registry.devices.map((d) => [d.id, d]))
  const nameOf = (e: Entity) => str(e.attributes.friendly_name) ?? e.entity_id.split('.')[1]
  const hardwareOf = (id: string) => hardware.get(info.get(id)?.di ?? '')
  const roomOf = (id: string) => areas.get(info.get(id)?.ai ?? hardwareOf(id)?.area_id ?? '') ?? null

  const consoles = new Set(
    registry.entities
      .filter((e) => e.pl === 'playstation_network' && domain(e.ei) === 'media_player')
      .map((e) => e.ei),
  )
  // Una ciabatta misura tutte le sue prese insieme: il dato non è di una sola.
  const plugsPerDevice = new Map<string, number>()
  for (const e of visible) {
    const di = info.get(e.entity_id)?.di
    if (domain(e.entity_id) === 'switch' && di) plugsPerDevice.set(di, (plugsPerDevice.get(di) ?? 0) + 1)
  }

  const devices = visible
    .flatMap((e): HomeDevice[] => {
      const kind = KINDS[domain(e.entity_id)]
      if (!kind || (kind === 'tv' && e.attributes.device_class !== 'tv')) return []
      const di = info.get(e.entity_id)?.di
      const alone = kind === 'plug' && di !== undefined && plugsPerDevice.get(di) === 1
      const own = hardwareOf(e.entity_id)
      const meter = alone ? visible.find((s) => isPower(s) && info.get(s.entity_id)?.di === di) : undefined
      const reachable = !ABSENT.has(e.state)
      const brightness = num(e.attributes.brightness)
      return [
        {
          id: e.entity_id,
          // Una presa sola prende il nome del dispositivo: "PC", non "PC Presa".
          name: (alone && (own?.name_by_user || own?.name)) || nameOf(e),
          room: roomOf(e.entity_id),
          kind,
          state: e.state,
          on:
            kind === 'robot'
              ? e.state === 'cleaning'
              : kind === 'tv'
                ? reachable && e.state !== 'off' && e.state !== 'standby'
                : e.state === 'on',
          reachable,
          asleep: kind === 'tv' && !reachable,
          percent:
            kind === 'light' && brightness !== null
              ? Math.max(1, Math.round((brightness / 255) * 100))
              : kind === 'robot'
                ? num(e.attributes.battery_level)
                : null,
          watts: meter
            ? Math.round(Number(meter.state) * (meter.attributes.unit_of_measurement === 'kW' ? 1000 : 1))
            : null,
          confirm: info.get(e.entity_id)?.lb?.includes('conferma') ?? false,
          light: kind === 'light' ? lightOf(e) : null,
        },
      ]
    })
    .sort(
      (a, b) =>
        Number(a.room === null) - Number(b.room === null) ||
        (a.room ?? '').localeCompare(b.room ?? '', 'it') ||
        KIND_ORDER.indexOf(a.kind) - KIND_ORDER.indexOf(b.kind) ||
        byName(a, b),
    )
  const deviceName = new Map(devices.map((d) => [d.id, d.name]))

  const rank = (name: string) => {
    const i = FIRST_SCENES.indexOf(name.toLowerCase())
    return i < 0 ? FIRST_SCENES.length : i
  }
  const scenes = visible
    .filter((e) => domain(e.entity_id) === 'scene')
    .map((e) => ({
      id: e.entity_id,
      name: nameOf(e),
      devices: list(e.attributes.entity_id).flatMap((id) => deviceName.get(String(id)) ?? []),
    }))
    .sort((a, b) => rank(a.name) - rank(b.name) || byName(a, b))

  const players = visible
    .filter((e) => domain(e.entity_id) === 'media_player' && !consoles.has(e.entity_id))
    .flatMap((e) => {
      const app = str(e.attributes.app_name)
      const title = str(e.attributes.media_title) ?? app
      if (ABSENT.has(e.state) || ['off', 'standby'].includes(e.state) || !title) return []
      const subtitle = str(e.attributes.media_artist) ?? str(e.attributes.media_series_title) ?? app
      const bits = num(e.attributes.supported_features) ?? 0
      const volume = num(e.attributes.volume_level)
      return [
        {
          id: e.entity_id,
          name: nameOf(e),
          title,
          subtitle: subtitle === title ? null : subtitle,
          playing: e.state === 'playing' || e.state === 'buffering',
          volume: volume === null ? null : Math.round(volume * 100),
          can: {
            pause: (bits & 1) !== 0 || (bits & 16384) !== 0,
            volume: (bits & 4) !== 0,
            previous: (bits & 16) !== 0,
            next: (bits & 32) !== 0,
          },
        },
      ]
    })
    .sort((a, b) => Number(b.playing) - Number(a.playing) || byName(a, b))

  const weather = visible.find((e) => domain(e.entity_id) === 'weather' && !ABSENT.has(e.state))
  const temperature = num(weather?.attributes.temperature)
  return {
    scenes,
    devices,
    players,
    console: toConsole(visible, registry, consoles),
    weather: weather
      ? {
          condition: weather.state,
          temperature: temperature === null ? null : Math.round(temperature),
          min: null,
          max: null,
          hours: [],
        }
      : null,
    automations: visible
      .filter((e) => domain(e.entity_id) === 'automation')
      .map((e) => ({
        id: e.entity_id,
        name: nameOf(e),
        active: e.state === 'on',
        reachable: !ABSENT.has(e.state),
        lastRun: str(e.attributes.last_triggered),
      }))
      .sort(byName),
  }
}

function toConsole(visible: Entity[], registry: Registry, consoles: Set<string>): HomeState['console'] {
  const states = new Map(visible.map((e) => [e.entity_id, e]))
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
  return {
    name: str(main.attributes.friendly_name) ?? 'PlayStation',
    reachable: !ABSENT.has(main.state),
    on: game !== null || (!ABSENT.has(main.state) && main.state !== 'off'),
    game,
    level: count('trophy_level'),
    progress: count('trophy_level_progress'),
    trophies:
      platinum !== null && gold !== null && silver !== null && bronze !== null
        ? { platinum, gold, silver, bronze }
        : null,
  }
}

export function withForecast(
  weather: HomeState['weather'],
  hourly: Forecast[],
  daily: Forecast[],
  now: Date,
): HomeState['weather'] {
  if (!weather) return null
  const round = (v: number | undefined) => (v === undefined ? null : Math.round(v))
  // La giornata di oggi è la prima: Home Assistant non dà quelle passate.
  const today = daily[0]
  return {
    ...weather,
    min: round(today?.templow),
    max: round(today?.temperature),
    hours: hourly
      .filter((h) => h.temperature !== undefined && new Date(h.datetime) > now)
      .slice(0, 12)
      .map((h) => ({
        at: new Date(h.datetime).toISOString(),
        condition: h.condition ?? '',
        temperature: Math.round(h.temperature!),
      })),
  }
}

export const ENERGY_HOURS = 12

// I kWh di oggi e quelli delle ultime ore, l'ultima è in corso. Le potenze
// sono medie di 5 minuti: sommate danno l'energia di ogni ora.
export function toEnergy(
  daily: Record<string, Statistic[]>,
  fiveMinutes: Record<string, Statistic[]>,
  factors: Map<string, number>,
  now: Date,
): NonNullable<HomeState['energy']> {
  const hours = Array<number>(ENERGY_HOURS).fill(0)
  const current = Math.floor(now.getTime() / 3_600_000)
  for (const [id, points] of Object.entries(fiveMinutes)) {
    for (const p of points) {
      const i = ENERGY_HOURS - 1 - (current - Math.floor(p.start / 3_600_000))
      if (i >= 0 && i < ENERGY_HOURS) hours[i] += ((p.mean ?? 0) * (factors.get(id) ?? 1) * 5) / 60 / 1000
    }
  }
  // L'ultima riga vale solo se è di oggi: comincia a mezzanotte di Home Assistant.
  const today = Object.values(daily).reduce((sum, points) => {
    const last = points.at(-1)
    return sum + (last && now.getTime() - last.start < 86_400_000 ? (last.change ?? 0) : 0)
  }, 0)
  const round = (v: number) => Math.round(Math.max(0, v) * 1000) / 1000
  return { todayKwh: round(today), hours: hours.map(round) }
}
