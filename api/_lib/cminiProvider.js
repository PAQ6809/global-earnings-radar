import { getAiProviderConfig } from './aiProviderConfig.js'

function createCminiError(message, code, status = null) {
  const error = new Error(message)
  error.name = 'CminiProviderError'
  error.code = code
  error.status = status
  return error
}

function normalizeBaseUrl(baseUrl) {
  return String(baseUrl || '').replace(/\/+$/, '')
}

export async function callCminiChatCompletion({ messages, maxTokens, temperature } = {}) {
  const config = getAiProviderConfig()
  const { baseUrl, model, apiKey } = config.cmini

  if (!Array.isArray(messages) || messages.length === 0) {
    throw createCminiError('messages must be a non-empty array.', 'INVALID_MESSAGES')
  }

  const headers = {
    'Content-Type': 'application/json',
  }

  if (apiKey) {
    headers.Authorization = `Bearer ${apiKey}`
  }

  const response = await fetch(`${normalizeBaseUrl(baseUrl)}/chat/completions`, {
    method: 'POST',
    headers,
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
      throw createCminiError('CMINI authentication failed.', 'CMINI_AUTH_ERROR', response.status)
    }

    if (response.status === 404) {
      throw createCminiError('CMINI model not found.', 'CMINI_MODEL_NOT_FOUND', response.status)
    }

    if (response.status === 429) {
      throw createCminiError('CMINI rate limit exceeded.', 'CMINI_RATE_LIMIT', response.status)
    }

    throw createCminiError(
      `CMINI request failed with HTTP ${response.status}. ${errorText}`.trim(),
      'CMINI_HTTP_ERROR',
      response.status
    )
  }

  const data = await response.json()
  const text = data?.choices?.[0]?.message?.content

  if (!text || typeof text !== 'string') {
    throw createCminiError('CMINI returned an empty or invalid response.', 'CMINI_EMPTY_RESPONSE')
  }

  return {
    provider: 'cmini',
    model,
    text,
  }
}
