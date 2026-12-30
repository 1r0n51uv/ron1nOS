import { expect, test } from '@playwright/test'

test.describe('pasti per il pannello di casa (NUT-038)', () => {
  test('Home Assistant li legge con un token, senza sessione', async ({ request, playwright, baseURL }) => {
    const made = await request.post('/api/v1/auth/tokens', { data: { name: 'e2e casa' } })
    expect(made.status()).toBe(201)
    const { id, token } = (await made.json()) as { id: string; token: string }

    // Un client nuovo, senza il cookie del login fatto per la suite.
    const casa = await playwright.request.newContext({
      baseURL,
      storageState: { cookies: [], origins: [] },
    })
    expect((await casa.get('/api/v1/nutrition/panel')).status()).toBe(401)
    const res = await casa.get('/api/v1/nutrition/panel', {
      headers: { authorization: `Bearer ${token}` },
    })
    expect(res.status()).toBe(200)
    const panel = (await res.json()) as Record<string, unknown>
    expect(panel).toMatchObject({
      date: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
      meals: expect.any(Array),
      tasks: expect.any(Array),
    })
    await casa.dispose()
    await request.delete(`/api/v1/auth/tokens/${id}`)
  })
})
