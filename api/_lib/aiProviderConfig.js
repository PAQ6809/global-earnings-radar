/**
 * Server-side AI provider configuration.
 *
 * CMINI is the preferred provider for future Pro-only AI earnings analysis.
 * This file must remain server-side only.
 */

export function getPreferredAiProvider() {
  return process.env.AI_PROVIDER || 'cmini'
}

function toNumber(value, fallback) {
  const parsed = Number(value)
  return Number.isFinite(parsed) ? parsed : fallback
}

export function getAiProviderConfig() {
  const provider = getPreferredAiProvider()

  return {
    provider,
    maxTokens: toNumber(process.env.AI_MAX_TOKENS, 4096),
    temperature: toNumber(process.env.AI_TEMPERATURE, 0.2),
    cmini: {
      baseUrl: process.env.CMINI_BASE_URL || 'http://localhost:8000/v1',
      model: process.env.CMINI_MODEL || 'cmini',
      apiKey: process.env.CMINI_API_KEY || '',
    },
    anthropic: {
      baseUrl: process.env.ANTHROPIC_BASE_URL || 'https://api.anthropic.com/v1',
      model: process.env.ANTHROPIC_MODEL || 'claude-sonnet-4-5',
      apiKey: process.env.ANTHROPIC_API_KEY || '',
    },
    nvidia: {
      baseUrl: process.env.NVIDIA_BASE_URL || 'https://integrate.api.nvidia.com/v1',
      model: process.env.NVIDIA_MODEL || 'z-ai/glm-5.2',
      apiKey: process.env.NVIDIA_API_KEY || '',
    },
  }
}

export function getPublicAiProviderConfig() {
  const config = getAiProviderConfig()

  return {
    provider: config.provider,
    maxTokens: config.maxTokens,
    temperature: config.temperature,
    cmini: {
      baseUrl: config.cmini.baseUrl,
      model: config.cmini.model,
      apiKeyConfigured: Boolean(config.cmini.apiKey),
    },
    anthropic: {
      baseUrl: config.anthropic.baseUrl,
      model: config.anthropic.model,
      apiKeyConfigured: Boolean(config.anthropic.apiKey),
    },
    nvidia: {
      baseUrl: config.nvidia.baseUrl,
      model: config.nvidia.model,
      apiKeyConfigured: Boolean(config.nvidia.apiKey),
    },
  }
}
