/**
 * Server-side AI provider configuration.
 *
 * NVIDIA GLM-5.2 is the preferred provider for future Pro-only AI analysis.
 * This file must remain server-side only.
 */

export function getPreferredAiProvider() {
  return process.env.AI_PROVIDER || 'nvidia'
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
    nvidia: {
      baseUrl: config.nvidia.baseUrl,
      model: config.nvidia.model,
      apiKeyConfigured: Boolean(config.nvidia.apiKey),
    },
  }
}
