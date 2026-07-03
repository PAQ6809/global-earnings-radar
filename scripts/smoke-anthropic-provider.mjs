import { callAnthropicMessages } from '../api/_lib/anthropicProvider.js'

if (!process.env.ANTHROPIC_API_KEY) {
  console.log('[SKIP] ANTHROPIC_API_KEY is not set. Smoke test skipped.')
  process.exit(0)
}

try {
  const result = await callAnthropicMessages({
    messages: [
      {
        role: 'user',
        content: 'Give me a short earnings analysis checklist in 5 bullets.',
      },
    ],
    maxTokens: 512,
    temperature: 0.2,
  })

  console.log('[OK] Anthropic provider smoke test passed')
  console.log('provider:', result.provider)
  console.log('model:', result.model)
  console.log('text:', result.text.slice(0, 300))
} catch (error) {
  console.error('[FAIL] Anthropic provider smoke test failed')
  console.error(error.code || error.name || 'UNKNOWN_ERROR')
  console.error(error.message)
  process.exit(1)
}
