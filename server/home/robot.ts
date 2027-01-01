// Il robot oltre ad avvio, pausa e base (HOME-003): le stesse regole dell'app
// del tablet all'ingresso (repo ron1n-home, casa/Robot.kt). Quello che il
// robot non sa fare non c'è.
import type { Entity, Registry, RegistryEntry } from './model.ts'
import { ABSENT, domain, list, num, str } from './values.ts'

export type HomeOption = { value: string; name: string }
// Un'impostazione con le sue voci; `value` è null se ora non risponde.
export type HomeChoice = { id: string; name: string; options: HomeOption[]; value: string | null }

export type HomeRobot = {
  // L'entità `vacuum`, la stessa del dispositivo.
  id: string
  // Le pulizie preparate nell'app del robot. Passano dal cloud, che a volte manca.
  routines: { id: string; name: string; room: string | null; job: string | null; ready: boolean }[]
  settings: HomeChoice[]
  // I lavori della base: si avviano solo con il robot sopra.
  base: { id: string; name: string; running: boolean; ready: boolean }[]
  // Cosa manca alla base: "Acqua finita".
  alerts: string[]
  locate: boolean
  // `on` è null se non risponde.
  switches: { id: string; name: string; on: boolean | null }[]
  volume: { id: string; value: number } | null
}

type Setting = { name: string; key: string | null; options: Record<string, string> }
// `key` è il nome interno in Home Assistant, null per la potenza, che è del robot stesso.
const SETTINGS: Setting[] = [
  {
    name: 'Modo',
    key: 'cleaning_mode',
    options: {
      vacuum: 'Aspira',
      mop: 'Lava',
      vac_and_mop: 'Aspira e lava',
      vac_then_mop: 'Aspira, poi lava',
      custom: 'Personalizzato',
    },
  },
  {
    name: 'Aspirazione',
    key: null,
    options: {
      off: 'Spenta',
      off_raise_main_brush: 'Spenta, spazzola su',
      gentle: 'Delicata',
      quiet: 'Silenziosa',
      balanced: 'Equilibrata',
      max: 'Massima',
      max_plus: 'Massima+',
      custom: 'Personalizzata',
    },
  },
  {
    name: 'Acqua',
    key: 'mop_intensity',
    options: {
      off: 'Niente',
      min: 'Minima',
      slight: 'Leggera',
      low: 'Bassa',
      mild: 'Lieve',
      gentle: 'Delicata',
      medium: 'Media',
      moderate: 'Moderata',
      high: 'Alta',
      intense: 'Intensa',
      max: 'Massima',
      extreme: 'Estrema',
      custom: 'Personalizzata',
      custom_water_flow: 'Su misura',
    },
  },
  {
    name: 'Percorso',
    key: 'mop_mode',
    options: { fast: 'Rapido', deep: 'Profondo', deep_plus: 'Profondo+', custom: 'Personalizzato' },
  },
  {
    name: 'Svuotamento',
    key: 'dust_collection_mode',
    options: { light: 'Leggero', balanced: 'Equilibrato', max: 'Massimo' },
  },
]
const BASE = { dust_emptying: 'Svuota', mop_washing: 'Lava i panni', mop_drying: 'Asciuga' }
const SWITCHES = { dnd_switch: 'Non disturbare', child_lock: 'Blocco bambini' }
const DOCK_ERRORS: Record<string, string> = {
  water_empty: 'Acqua finita',
  waste_water_tank_full: 'Acqua sporca da svuotare',
  dirty_tank_latch_open: "Vasca dell'acqua sporca aperta",
  no_dustbin: 'Manca il contenitore della polvere',
  duct_blockage: 'Condotto ostruito',
  cleaning_tank_full_or_blocked: 'Vasca di lavaggio piena o bloccata',
}
// I problemi che la base dice con un sensore ciascuno.
const WARNINGS = {
  clean_box_empty: 'Acqua finita',
  dirty_box_full: 'Acqua sporca da svuotare',
  clean_fluid_empty: 'Detergente finito',
}
// "Studio asp" aspira lo studio, "Studio lav" lo lava.
const JOBS: [suffix: string, name: string][] = [
  [' asp', 'Aspira'],
  [' lav', 'Lava'],
]
const PLATFORMS = new Set(['roborock'])
// Bit di `supported_features`: risponde quando lo si cerca.
const LOCATE = 512

export const isRobotEntry = (e: RegistryEntry | undefined) => PLATFORMS.has(e?.pl ?? '')

// Un'opzione nuova resta leggibile: `super_deep` diventa "Super deep".
function optionName(known: Record<string, string>, value: string) {
  if (known[value]) return known[value]
  if (value === 'smart_mode') return 'Smart'
  const text = value.replaceAll('_', ' ')
  return text.charAt(0).toUpperCase() + text.slice(1)
}

// Le entità di questo robot. La base è un dispositivo a parte: con un robot
// solo è sua, con due non si sa di chi sia.
function entriesOf(id: string, registry: Registry): RegistryEntry[] {
  const all = registry.entities.filter((e) => isRobotEntry(e) && !e.hb)
  const own = all.find((e) => e.ei === id)
  if (!own) return []
  const robots = all.filter((e) => domain(e.ei) === 'vacuum').length
  return robots === 1 ? all : all.filter((e) => e.di === own.di)
}

// La carica: Home Assistant non la dà più con il robot, ma con un sensore suo.
export function batteryOf(robot: Entity, states: Map<string, Entity>, registry: Registry): number | null {
  const own = num(robot.attributes.battery_level)
  if (own !== null) return Math.round(own)
  for (const { ei } of entriesOf(robot.entity_id, registry)) {
    const s = states.get(ei)
    if (domain(ei) !== 'sensor' || s?.attributes.device_class !== 'battery' || ABSENT.has(s.state)) continue
    if (Number.isFinite(Number(s.state))) return Math.round(Number(s.state))
  }
  return null
}

export function toRobot(robot: Entity, states: Map<string, Entity>, registry: Registry): HomeRobot {
  // Una voce del registro senza stato è di un'entità che non c'è più.
  const entries = entriesOf(robot.entity_id, registry).flatMap((entry) => {
    const entity = states.get(entry.ei)
    return entity ? [{ entry, entity }] : []
  })
  const find = (type: string, key: string) =>
    entries.find(({ entry }) => domain(entry.ei) === type && entry.tk === key)?.entity
  const prefix = `${str(robot.attributes.friendly_name) ?? ''} `
  const docked = robot.state === 'docked'

  const settings = SETTINGS.flatMap(({ name, key, options }): HomeChoice[] => {
    const entity = key === null ? robot : find('select', key)
    if (!entity) return []
    const values = list(key === null ? robot.attributes.fan_speed_list : entity.attributes.options).map(
      String,
    )
    if (values.length < 2) return []
    const now = key === null ? str(robot.attributes.fan_speed) : entity.state
    return [
      {
        id: entity.entity_id,
        name,
        options: values.map((value) => ({ value, name: optionName(options, value) })),
        value: now !== null && !ABSENT.has(now) ? now : null,
      },
    ]
  })

  const dockError = DOCK_ERRORS[find('sensor', 'dock_error')?.state ?? '']
  const warnings = Object.entries(WARNINGS).flatMap(([key, text]) =>
    find('binary_sensor', key)?.state === 'on' ? [text] : [],
  )
  const volume = find('number', 'volume')
  const level = volume && !ABSENT.has(volume.state) ? Number(volume.state) : NaN

  return {
    id: robot.entity_id,
    // Gli altri pulsanti, come azzerare un filtro, hanno un nome interno: le
    // routine no, il nome gliel'ha dato chi le ha fatte.
    routines: entries
      .filter(({ entry }) => domain(entry.ei) === 'button' && !entry.tk)
      .map(({ entry, entity }) => {
        const friendly = str(entity.attributes.friendly_name)
        const name =
          str(entry.en) ??
          (friendly?.startsWith(prefix) ? friendly.slice(prefix.length) : friendly) ??
          entry.ei.split('.')[1]
        const job = JOBS.find(([suffix]) => name.toLowerCase().endsWith(suffix))
        return {
          id: entry.ei,
          name,
          room: job ? name.slice(0, -job[0].length).trim() : null,
          job: job ? job[1] : null,
          // Mai premuto è `unknown`, ma c'è.
          ready: entity.state !== 'unavailable',
        }
      })
      .sort((a, b) => a.name.localeCompare(b.name, 'it')),
    settings,
    base: Object.entries(BASE).flatMap(([key, name]) => {
      const entity = find('switch', key)
      if (!entity) return []
      const running = entity.state === 'on'
      return [
        { id: entity.entity_id, name, running, ready: entity.state !== 'unavailable' && (running || docked) },
      ]
    }),
    alerts: [...new Set([...(dockError ? [dockError] : []), ...warnings])],
    locate: ((num(robot.attributes.supported_features) ?? 0) & LOCATE) !== 0,
    switches: Object.entries(SWITCHES).flatMap(([key, name]) => {
      const entity = find('switch', key)
      return entity
        ? [{ id: entity.entity_id, name, on: ABSENT.has(entity.state) ? null : entity.state === 'on' }]
        : []
    }),
    volume: volume && Number.isFinite(level) ? { id: volume.entity_id, value: Math.round(level) } : null,
  }
}
