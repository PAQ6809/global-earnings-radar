import { getAiProviderConfig } from './aiProviderConfig.js'

function createNvidiaError(message, code, status = null) {
  const error = new Error(message)
  error.name = 'NvidiaProviderError'
  error.code = code
  error.status = status
  return error
}

function normalizeBaseUrl(baseUrl) {
  return String(baseUrl || '').replace(/\/+$/, '')
}

export async function callNvidiaChatCompletion({ messages, maxTokens, temperature } = {}) {
  const config = getAiProviderConfig()
  const { baseUrl, model, apiKey } = config.nvidia

  if (!apiKey) {
    throw createNvidiaError('Missing NVIDIA_API_KEY.', 'MISSING_NVIDIA_API_KEY')
  }

  if (!Array.isArray(messages) || messages.length === 0) {
    throw createNvidiaError('messages must be a non-empty array.', 'INVALID_MESSAGES')
  }

  const response = await fetch(`${normalizeBaseUrl(baseUrl)}/chat/completions`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${apiKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      model,
      messages,
      temperature: temperature ?? config.temperature,
      max_tokens: maxTokens ?? config.maxTokens,
      stream: false,
    }),
  })

  if (!response.ok) {
    let errorText = ''
    try {
      errorText = await response.text()
    } catch {
      errorText = ''
    }

    if (response.status === 401 || response.status === 403) {
      throw createNvidiaError('NVIDIA authentication failed.', 'NVIDIA_AUTH_ERROR', response.status)
    }

    if (response.status === 404) {
      throw createNvidiaError('NVIDIA model not found.', 'NVIDIA_MODEL_NOT_FOUND', response.status)
    }

    if (response.status === 429) {
      throw createNvidiaError('NVIDIA rate limit exceeded.', 'NVIDIA_RATE_LIMIT', response.status)
    }

    throw createNvidiaError(
      `NVIDIA request failed with HTTP ${response.status}. ${errorText}`.trim(),
      'NVIDIA_HTTP_ERROR',
      response.status
    )
  }

  const data = await response.json()
  const text = data?.choices?.[0]?.message?.content

  if (!text || typeof text !== 'string') {
    throw createNvidiaError('NVIDIA returned an empty or invalid response.', 'NVIDIA_EMPTY_RESPONSE')
  }

  return {
    provider: 'nvidia',
    model,
    text,
  }
}
