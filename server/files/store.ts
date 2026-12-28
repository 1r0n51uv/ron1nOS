// File manager sulla cartella dei download (DL-012): elenco, lettura e
// scrittura di testo, cartelle, rinomina e spostamento, eliminazione e
// flusso di un file. Ogni percorso è relativo alla radice (`/` è la radice)
// e non esce mai da lì, nemmeno con `..` o con un link simbolico.
import { createReadStream } from 'node:fs'
import { mkdir, readdir, readFile, realpath, rename, rm, stat, writeFile } from 'node:fs/promises'
import { basename, dirname, join, posix, sep } from 'node:path'
import { Readable } from 'node:stream'

export class FilesDisabledError extends Error {}
export class InvalidPathError extends Error {}
export class PathNotFoundError extends Error {}
export class PathExistsError extends Error {}
export class NotTextError extends Error {}
export class NotAFileError extends Error {}

export type FileEntry = {
  name: string
  path: string
  kind: 'file' | 'folder'
  size: number // byte; 0 per le cartelle
  modifiedAt: string // ISO 8601, UTC
}

export type Listing = { path: string; entries: FileEntry[] }

// Oltre questa soglia un file non si apre come testo.
export const MAX_TEXT_BYTES = 1024 * 1024

export type FilesStore = ReturnType<typeof createFilesStore>

export function createFilesStore(rootDir: string | undefined) {
  const real = async () => {
    if (!rootDir) throw new FilesDisabledError()
    try {
      return await realpath(rootDir)
    } catch {
      throw new FilesDisabledError()
    }
  }

  // Percorso API → percorso su disco, dentro la radice. Con `mustExist` il
  // percorso risolto (link simbolici compresi) deve restare nella radice; per
  // un percorso nuovo basta che lo sia la cartella che lo contiene.
  async function resolve(path: unknown, { mustExist = true } = {}) {
    if (typeof path !== 'string' || path.includes('\0')) throw new InvalidPathError()
    const clean = posix.normalize(`/${path}`)
    if (clean.split('/').includes('..')) throw new InvalidPathError()
    const root = await real()
    const full = join(root, clean)
    const inside = (p: string) => p === root || p.startsWith(root + sep)
    let target: string
    try {
      target = await realpath(mustExist ? full : dirname(full))
    } catch {
      throw new PathNotFoundError()
    }
    if (!inside(target)) throw new InvalidPathError()
    return { root, full: mustExist ? target : join(target, basename(full)), clean }
  }

  const entry = (path: string, name: string, s: { isDirectory(): boolean; size: number; mtime: Date }) => ({
    name,
    path,
    kind: s.isDirectory() ? ('folder' as const) : ('file' as const),
    size: s.isDirectory() ? 0 : s.size,
    modifiedAt: s.mtime.toISOString(),
  })

  const validName = (name: unknown): name is string =>
    typeof name === 'string' &&
    name.length > 0 &&
    name.length <= 255 &&
    !/[/\0]/.test(name) &&
    name !== '.' &&
    name !== '..'

  return {
    enabled: Boolean(rootDir),

    // Percorso API di un percorso assoluto di qBittorrent, se sta nella radice.
    fromSavePath(absolute: string): string | null {
      if (!rootDir) return null
      const base = rootDir.replace(/\/+$/, '')
      if (absolute !== base && !absolute.startsWith(`${base}/`)) return null
      return posix.normalize(`/${absolute.slice(base.length)}`)
    },

    async list(path: unknown): Promise<Listing> {
      const { full, clean } = await resolve(path)
      if (!(await stat(full)).isDirectory()) throw new NotAFileError()
      const names = await readdir(full)
      const entries = (
        await Promise.all(
          names.map(async (name) => {
            try {
              return entry(posix.join(clean, name), name, await stat(join(full, name)))
            } catch {
              return null // sparito o link rotto
            }
          }),
        )
      ).filter((e): e is FileEntry => e !== null)
      // Prima le cartelle, poi per nome.
      entries.sort(
        (a, b) =>
          Number(b.kind === 'folder') - Number(a.kind === 'folder') || a.name.localeCompare(b.name, 'it'),
      )
      return { path: clean, entries }
    },

    async info(path: unknown): Promise<FileEntry> {
      const { full, clean } = await resolve(path)
      return entry(clean, basename(clean) || '/', await stat(full))
    },

    async readText(path: unknown) {
      const { full, clean } = await resolve(path)
      const s = await stat(full)
      if (!s.isFile()) throw new NotAFileError()
      if (s.size > MAX_TEXT_BYTES) throw new NotTextError()
      const buffer = await readFile(full)
      if (buffer.includes(0)) throw new NotTextError()
      return {
        path: clean,
        content: buffer.toString('utf8'),
        size: s.size,
        modifiedAt: s.mtime.toISOString(),
      }
    },

    async writeText(path: unknown, content: unknown) {
      if (typeof content !== 'string' || Buffer.byteLength(content) > MAX_TEXT_BYTES)
        throw new InvalidPathError()
      const { full } = await resolve(path)
      if (!(await stat(full)).isFile()) throw new NotAFileError()
      await writeFile(full, content)
    },

    // Un file nuovo, vuoto o con un testo; non ne sostituisce mai uno.
    async create(parent: unknown, name: unknown, content: unknown = '') {
      if (!validName(name)) throw new InvalidPathError()
      if (typeof content !== 'string' || Buffer.byteLength(content) > MAX_TEXT_BYTES)
        throw new InvalidPathError()
      const { full, clean } = await resolve(parent)
      if (!(await stat(full)).isDirectory()) throw new NotAFileError()
      try {
        await writeFile(join(full, name), content, { flag: 'wx' })
      } catch (err) {
        if ((err as NodeJS.ErrnoException).code === 'EEXIST') throw new PathExistsError()
        throw err
      }
      return posix.join(clean, name)
    },

    async mkdir(parent: unknown, name: unknown) {
      if (!validName(name)) throw new InvalidPathError()
      const { full, clean } = await resolve(parent)
      if (!(await stat(full)).isDirectory()) throw new NotAFileError()
      const target = join(full, name)
      if (await exists(target)) throw new PathExistsError()
      await mkdir(target)
      return posix.join(clean, name)
    },

    // Rinomina (`name`) o sposta (`to`, cartella di destinazione) un file o una
    // cartella; i due si possono dare insieme.
    async move(path: unknown, to: unknown, name: unknown) {
      const { full, clean, root } = await resolve(path)
      if (full === root) throw new InvalidPathError()
      const newName = name === undefined ? basename(full) : name
      if (!validName(newName)) throw new InvalidPathError()
      const dest = to === undefined ? dirname(full) : (await resolve(to)).full
      if (!(await stat(dest)).isDirectory()) throw new NotAFileError()
      const target = join(dest, newName)
      if (target === full) return clean
      // Una cartella non entra in se stessa.
      if (target.startsWith(full + sep)) throw new InvalidPathError()
      if (await exists(target)) throw new PathExistsError()
      await rename(full, target)
      return posix.normalize(`/${target.slice(root.length)}`.split(sep).join('/'))
    },

    async remove(path: unknown) {
      const { full, root } = await resolve(path)
      if (full === root) throw new InvalidPathError()
      await rm(full, { recursive: true })
    },

    async open(path: unknown) {
      const { full, clean } = await resolve(path)
      const s = await stat(full)
      if (!s.isFile()) throw new NotAFileError()
      return {
        name: basename(clean),
        size: s.size,
        stream: (range?: { start: number; end: number }) =>
          Readable.toWeb(createReadStream(full, range)) as ReadableStream<Uint8Array>,
      }
    },
  }
}

async function exists(path: string) {
  try {
    await stat(path)
    return true
  } catch {
    return false
  }
}
