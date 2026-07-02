/**
 * useEntitlement - React hook for entitlement status
 *
 * Read-only hook for fetching and displaying entitlement status.
 * This hook does NOT:
 * - Unlock Pro features
 * - Bypass entitlement checks
 * - Store entitlement in localStorage/sessionStorage
 * - Accept query parameters for entitlement
 * - Use dev=true or any frontend flags
 *
 * All entitlement decisions are made server-side.
 * This hook is for display state only.
 */

import { useState, useEffect, useCallback } from 'react'
import {
  fetchEntitlementStatus,
  isAiLocked,
  getFeatureAccess,
} from '../lib/entitlementClient'

/**
 * Initial safe fallback state (same as DEFAULT_ENTITLEMENT)
 */
const INITIAL_ENTITLEMENT = {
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
  featureAccess: {},
}

/**
 * Custom hook for entitlement status
 *
 * @returns {Object} Entitlement state and helpers
 * @returns {Object} returns.entitlement - Current entitlement status
 * @returns {boolean} returns.loading - Whether entitlement is being fetched
 * @returns {string|null} returns.error - Error message if fetch failed
 * @returns {boolean} returns.aiLocked - Whether AI features are locked
 * @returns {Function} returns.getAccess - Get feature access status
 * @returns {Function} returns.refresh - Force refresh entitlement status
 */
export function useEntitlement() {
  const [entitlement, setEntitlement] = useState(INITIAL_ENTITLEMENT)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState(null)

  /**
   * Fetch entitlement status from server
   * Returns safe fallback on error, never throws
   */
  const fetchStatus = useCallback(async () => {
    setLoading(true)
    setError(null)

    try {
      const status = await fetchEntitlementStatus()

      // Merge with initial fallback to ensure all fields exist
      // This prevents undefined field access in consuming components
      setEntitlement({
        ...INITIAL_ENTITLEMENT,
        ...status,
      })
    } catch (err) {
      // Never throw to UI - always maintain safe fallback
      console.warn('Failed to fetch entitlement status:', err)
      setError('Failed to load entitlement status')
      // Keep using the safe fallback entitlement
      setEntitlement(INITIAL_ENTITLEMENT)
    } finally {
      setLoading(false)
    }
  }, [])

  /**
   * Get feature access status
   *
   * @param {string} featureKey - The feature to check
   * @returns {string} Feature access status ('free-preview', 'locked', 'pro-locked', etc.)
   */
  const getAccess = useCallback(
    (featureKey) => {
      return getFeatureAccess(entitlement, featureKey)
    },
    [entitlement]
  )

  /**
   * Force refresh entitlement status
   */
  const refresh = useCallback(() => {
    return fetchStatus()
  }, [fetchStatus])

  /**
   * Initial fetch on mount
   */
  useEffect(() => {
    fetchStatus()
  }, [fetchStatus])

  /**
   * Computed AI locked state
   * Uses the isAiLocked helper from entitlementClient
   */
  const aiLocked = isAiLocked(entitlement)

  return {
    entitlement,
    loading,
    error,
    aiLocked,
    getAccess,
    refresh,
  }
}

export default useEntitlement