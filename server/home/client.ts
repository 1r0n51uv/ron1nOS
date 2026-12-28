// Collegamento a Home Assistant (HOME-001): un WebSocket solo, aperto alla
// prima richiesta e riaperto quando cade. Il token resta sul server e deve
// essere di un utente non amministratore.

export class HomeUnavailableError extends Error {}
export class HomeNotConfiguredError extends Error {}

export type HomeAssistant = {
  call<T>(type: string, payload?: Record<string, unknown>): Promise<T>
}

type Options = {
  url: string
  token: string
  timeoutMs?: number
  connect?: (url: string) => WebSocket
}

type Pending = { resolve: (v: unknown) => void; reject: (e: Error) => void; timer: NodeJS.Timeout }

export function createHomeAssistant({
  url,
  token,
  timeoutMs = 10_000,
  connect = (u) => new WebSocket(u),
}: Options): HomeAssistant {
  let opening: Promise<WebSocket> | null = null
  let lastId = 0
  const pending = new Map<number, Pending>()

  function open(): Promise<WebSocket> {
    return new Promise((resolve, reject) => {
      const socket = connect(`${url.replace(/^http/, 'ws')}/api/websocket`)
      const fail = (message: string) => {
        clearTimeout(timer)
        opening = null
        reject(new HomeUnavailableError(message))
        for (const [id, p] of pending) {
          clearTimeout(p.timer)
          p.reject(new HomeUnavailableError(message))
          pending.delete(id)
        }
        socket.close()
      }
      const timer = setTimeout(() => fail('nessuna risposta'), timeoutMs)
      socket.onerror = () => fail('collegamento non riuscito')
      socket.onclose = () => fail('collegamento chiuso')
      socket.onmessage = ({ data }) => {
        const msg = JSON.parse(String(data)) as {
          type: string
          id?: number
          success?: boolean
          result?: unknown
          error?: { message?: string }
        }
        if (msg.type === 'auth_required') {
          socket.send(JSON.stringify({ type: 'auth', access_token: token }))
        } else if (msg.type === 'auth_invalid') {
          fail('token rifiutato')
        } else if (msg.type === 'auth_ok') {
          clearTimeout(timer)
          resolve(socket)
        } else if (msg.type === 'result' && msg.id !== undefined) {
          const p = pending.get(msg.id)
          if (!p) return
          pending.delete(msg.id)
          clearTimeout(p.timer)
          if (msg.success) p.resolve(msg.result)
          else p.reject(new HomeUnavailableError(msg.error?.message ?? 'richiesta rifiutata'))
        }
      }
    })
  }

  return {
    async call<T>(type: string, payload: Record<string, unknown> = {}) {
      const socket = await (opening ??= open())
      const id = ++lastId
      return new Promise<T>((resolve, reject) => {
        const timer = setTimeout(() => {
          pending.delete(id)
          reject(new HomeUnavailableError('nessuna risposta'))
        }, timeoutMs)
        pending.set(id, { resolve: resolve as (v: unknown) => void, reject, timer })
        socket.send(JSON.stringify({ id, type, ...payload }))
      })
    },
  }
}
