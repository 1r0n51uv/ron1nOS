// Come si leggono i valori di Home Assistant.
export const ABSENT = new Set(['unavailable', 'unknown'])
export const domain = (id: string) => id.split('.')[0]
export const num = (v: unknown) => (typeof v === 'number' && Number.isFinite(v) ? v : null)
export const str = (v: unknown) => (typeof v === 'string' && v.trim() ? v : null)
export const list = (v: unknown) => (Array.isArray(v) ? (v as unknown[]) : [])
