import { getAiProviderConfig } from './aiProviderConfig.js'

function createAnthropicError(message, code, status = null) {
  const error = new Error(message)
  error.name = 'AnthropicProviderError'
  error.code = code
  error.status = status
  return error
}

function normalizeBaseUrl(baseUrl) {
  return String(baseUrl || '').replace(/\/+$/, '')
}

function normalizeMessages(messages = []) {
  let system = ''
  const normalized = []

  for (const message of messages) {
    if (!message || !message.role || typeof message.content !== 'string') continue

    if (message.role === 'system') {
      system = system ? `${system}\n\n${message.content}` : message.content
      continue
    }

    if (message.role === 'user' || message.role === 'assistant') {
      normalized.push({
        role: message.role,
        content: message.content,
      })
    }
  }

  return { system, messages: normalized }
}

export async function callAnthropicMessages({ messages, maxTokens, temperature } = {}) {
  const config = getAiProviderConfig()
  const { baseUrl, model, apiKey } = config.anthropic

  if (!apiKey) {
    throw createAnthropicError('Missing ANTHROPIC_API_KEY.', 'MISSING_ANTHROPIC_API_KEY')
  }

  if (!Array.isArray(messages) || messages.length === 0) {
    throw createAnthropicError('messages must be a non-empty array.', 'INVALID_MESSAGES')
  }

  const normalized = normalizeMessages(messages)

  if (!normalized.messages.length) {
    throw createAnthropicError('Anthropic messages must include at least one user or assistant message.', 'INVALID_MESSAGES')
  }

  const body = {
    model,
    messages: normalized.messages,
    max_tokens: maxTokens ?? config.maxTokens,
    temperature: temperature ?? config.temperature,
  }

  if (normalized.system) {
    body.system = normalized.system
  }

  const response = await fetch(`${normalizeBaseUrl(baseUrl)}/messages`, {
    method: 'POST',
    headers: {
      'x-api-key': apiKey,
      'anthropic-version': '2023-06-01',
      'content-type': 'application/json',
    },
    body: JSON.stringify(body),
  })

  if (!response.ok) {
    let errorText = ''
    try {
      errorText = await response.text()
    } catch {
      errorText = ''
    }

    if (response.status === 401 || response.status === 403) {
      throw createAnthropicError('Anthropic authentication failed.', 'ANTHROPIC_AUTH_ERROR', response.status)
    }

    if (response.status === 404) {
      throw createAnthropicError('Anthropic model not found.', 'ANTHROPIC_MODEL_NOT_FOUND', response.status)
    }

    if (response.status === 429) {
      throw createAnthropicError('Anthropic rate limit exceeded.', 'ANTHROPIC_RATE_LIMIT', response.status)
    }

    throw createAnthropicError(
      `Anthropic request failed with HTTP ${response.status}. ${errorText}`.trim(),
      'ANTHROPIC_HTTP_ERROR',
      response.status
    )
  }

  const data = await response.json()
  const text = Array.isArray(data?.content)
    ? data.content.map((part) => part?.text || '').join('').trim()
    : ''

  if (!text) {
    throw createAnthropicError('Anthropic returned an empty or invalid response.', 'ANTHROPIC_EMPTY_RESPONSE')
  }

  return {
    provider: 'anthropic',
    model,
    text,
  }
}
