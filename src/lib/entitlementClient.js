/**
 * Frontend Entitlement Client
 *
 * Read-only client for fetching entitlement status from server.
 * All entitlement decisions are made server-side - this is for display only.
 *
 * SECURITY: This module does NOT:
 * - Unlock Pro features
 * - Bypass entitlement checks
 * - Store entitlement in localStorage/sessionStorage
 * - Accept query parameters for entitlement
 * - Use dev=true or any frontend flags
 */

/**
 * Default fallback entitlement state (preview-only, all locked)
 */
const DEFAULT_ENTITLEMENT = {
  currentTier: 'free',
  entitlementMode: 'preview-only',
  aiAccessEnabled: false,
  paymentEnabled: false,
  subscriptionEnabled: false,
  developerBypassEnabled: false,
  developerAccessEnabled: false,
  subscriptionEntitlementEnabled: false,
  databaseEntitlementEnabled: false,
  paymentEntitlementEnabled: false,
  ecpayEntitlementEnabled: false,
  productionCheckoutEnabled: false,
}

/**
 * Fetch entitlement status from server
 *
 * @returns {Promise<Object>} Entitlement status or safe fallback
 */
export async function fetchEntitlementStatus() {
  try {
    const response = await fetch('/api/entitlement-status', {
      method: 'GET',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
      },
    })

    if (response.ok) {
      const data = await response.json()
      return data
    }

    // Non-OK response, return safe fallback
    return {
      ...DEFAULT_ENTITLEMENT,
    }
  } catch {
    // Network error or parsing error, return safe fallback
    return {
      ...DEFAULT_ENTITLEMENT,
    }
  }
}

/**
 * Check if AI features are locked
 *
 * @param {Object} entitlement - Entitlement status object
 * @returns {boolean} True if AI is locked, false if accessible
 */
export function isAiLocked(entitlement) {
  if (!entitlement) {
    return true
  }
  return entitlement.aiAccessEnabled !== true
}

/**
 * Get feature access status for a given feature key
 *
 * @param {Object} entitlement - Entitlement status object
 * @param {string} featureKey - The feature to check
 * @returns {string} Feature access status ('free-preview', 'locked', 'pro-locked', etc.)
 */
export function getFeatureAccess(entitlement, featureKey) {
  if (!entitlement || !entitlement.featureAccess) {
    return 'locked'
  }

  return entitlement.featureAccess[featureKey] || 'locked'
}

/**
 * Check if user has Pro-level access
 *
 * @param {Object} entitlement - Entitlement status object
 * @returns {boolean} True if user has Pro access
 */
export function isProAccess(entitlement) {
  if (!entitlement) {
    return false
  }
  return entitlement.currentTier === 'pro' && entitlement.aiAccessEnabled === true
}

/**
 * Check if payment is enabled (for UI display only)
 *
 * @param {Object} entitlement - Entitlement status object
 * @returns {boolean} True if payment is enabled
 */
export function isPaymentEnabled(entitlement) {
  if (!entitlement) {
    return false
  }
  return entitlement.paymentEnabled === true
}

/**
 * Check if authentication is enabled
 *
 * @param {Object} entitlement - Entitlement status object
 * @returns {boolean} True if auth is enabled
 */
export function isAuthEnabled(entitlement) {
  if (!entitlement) {
    return false
  }
  return entitlement.authEnabled === true
}