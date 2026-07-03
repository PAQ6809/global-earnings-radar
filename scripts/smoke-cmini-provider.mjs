import { callCminiChatCompletion } from '../api/_lib/cminiProvider.js'

try {
  const result = await callCminiChatCompletion({
    messages: [
      {
        role: 'user',
        content: 'Give me a short earnings analysis checklist in 5 bullets.',
      },
    ],
    maxTokens: 512,
    temperature: 0.2,
  })

  console.log('[OK] CMINI provider smoke test passed')
  console.log('provider:', result.provider)
  console.log('model:', result.model)
  console.log('text:', result.text.slice(0, 300))
} catch (error) {
  console.error('[FAIL] CMINI provider smoke test failed')
  console.error(error.code || error.name || 'UNKNOWN_ERROR')
  console.error(error.message)
  process.exit(1)
}
