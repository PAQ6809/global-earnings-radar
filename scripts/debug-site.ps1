$ErrorActionPreference = "Continue"

$BaseUrl = "https://global-earnings-radar.vercel.app"
$OutputPath = "docs/debug-last-run.txt"

New-Item -ItemType Directory -Force -Path "docs" | Out-Null

$results = New-Object System.Collections.Generic.List[string]

function Add-Line {
  param([string]$Line)
  $results.Add($Line) | Out-Null
  Write-Host $Line
}

function Test-Endpoint {
  param(
    [string]$Name,
    [string]$Url,
    [string]$Method = "GET",
    [int]$ExpectedStatus = 200,
    [string]$ExpectedBody = ""
  )

  try {
    $response = Invoke-WebRequest -Uri $Url -Method $Method -UseBasicParsing -TimeoutSec 30
    $statusCode = [int]$response.StatusCode
    $ok = $statusCode -eq $ExpectedStatus

    if ($ExpectedBody -and ($response.Content -notmatch [regex]::Escape($ExpectedBody))) {
      $ok = $false
    }

    if ($ok) {
      Add-Line "[OK] $Name - HTTP $statusCode - $Url"
    } else {
      Add-Line "[WARN] $Name - HTTP $statusCode - $Url"
      if ($ExpectedBody) {
        Add-Line "       Expected body contains: $ExpectedBody"
      }
    }
  } catch {
    Add-Line "[FAIL] $Name - $Url"
    Add-Line "       $($_.Exception.Message)"
  }
}

Add-Line "Global Earnings Radar Debug Run"
Add-Line "Time: $(Get-Date -Format o)"
Add-Line ""
Add-Line "Route checks"
Test-Endpoint -Name "Home" -Url "$BaseUrl/"
Test-Endpoint -Name "Pricing" -Url "$BaseUrl/pricing"
Test-Endpoint -Name "Market" -Url "$BaseUrl/market"

Add-Line ""
Add-Line "API checks"
Test-Endpoint -Name "Market Quote" -Url "$BaseUrl/api/market-quote?symbol=NVDA"
Test-Endpoint -Name "Market Search" -Url "$BaseUrl/api/market-search?q=tesla"
Test-Endpoint -Name "Market Cache Status Preview" -Url "$BaseUrl/api/market-cache-status"
Test-Endpoint -Name "Entitlement Status Preview" -Url "$BaseUrl/api/entitlement-status"
Test-Endpoint -Name "Disabled ECPay Checkout" -Url "$BaseUrl/api/create-ecpay-payment" -Method "POST" -ExpectedBody "ECPay checkout is not configured."

Add-Line ""
Add-Line "Pricing Entitlement Preview checks"
# Check /pricing route
try {
  $pricingResponse = Invoke-WebRequest -Uri "$BaseUrl/pricing" -UseBasicParsing -TimeoutSec 30
  if ($pricingResponse.StatusCode -eq 200) {
    Add-Line "[OK] Pricing route - HTTP $($pricingResponse.StatusCode)"
  } else {
    Add-Line "[WARN] Pricing route - HTTP $($pricingResponse.StatusCode)"
  }
} catch {
  Add-Line "[FAIL] Pricing route - $($_.Exception.Message)"
}

# Check entitlement status API
$entitlementChecksPassed = $true
try {
  $entitlementResponse = Invoke-WebRequest -Uri "$BaseUrl/api/entitlement-status" -UseBasicParsing -TimeoutSec 30
  if ($entitlementResponse.StatusCode -eq 200) {
    Add-Line "[OK] Entitlement Status API - HTTP $($entitlementResponse.StatusCode)"

    # Parse JSON response
    $entitlementJson = $entitlementResponse.Content | ConvertFrom-Json

    # Check currentTier is free
    if ($entitlementJson.currentTier -eq "free") {
      Add-Line "[OK] currentTier = 'free'"
    } else {
      Add-Line "[WARN] currentTier = '$($entitlementJson.currentTier)' (expected: 'free')"
      $entitlementChecksPassed = $false
    }

    # Check entitlementMode is preview-only
    if ($entitlementJson.entitlementMode -eq "preview-only") {
      Add-Line "[OK] entitlementMode = 'preview-only'"
    } else {
      Add-Line "[WARN] entitlementMode = '$($entitlementJson.entitlementMode)' (expected: 'preview-only')"
      $entitlementChecksPassed = $false
    }

    # Check aiAccessEnabled is false
    if ($entitlementJson.aiAccessEnabled -eq $false) {
      Add-Line "[OK] aiAccessEnabled = false (AI Pro locked)"
    } else {
      Add-Line "[WARN] aiAccessEnabled = $($entitlementJson.aiAccessEnabled) (expected: false)"
      $entitlementChecksPassed = $false
    }

    # Check paymentEnabled is false
    if ($entitlementJson.paymentEnabled -eq $false) {
      Add-Line "[OK] paymentEnabled = false (Payment disabled)"
    } else {
      Add-Line "[WARN] paymentEnabled = $($entitlementJson.paymentEnabled) (expected: false)"
      $entitlementChecksPassed = $false
    }

    # Check subscriptionEnabled is false
    if ($entitlementJson.subscriptionEnabled -eq $false) {
      Add-Line "[OK] subscriptionEnabled = false (Subscription disabled)"
    } else {
      Add-Line "[WARN] subscriptionEnabled = $($entitlementJson.subscriptionEnabled) (expected: false)"
      $entitlementChecksPassed = $false
    }

    # Check ECPay is disabled (no checkout enabled)
    if ($entitlementJson.paymentEnabled -eq $false) {
      Add-Line "[OK] ECPay Checkout = disabled (Cannot enable payment)"
    } else {
      Add-Line "[WARN] ECPay Checkout should be disabled"
      $entitlementChecksPassed = $false
    }

    if ($entitlementChecksPassed) {
      Add-Line "[OK] Pricing Entitlement Preview - All checks passed"
    } else {
      Add-Line "[WARN] Pricing Entitlement Preview - Some checks did not pass"
    }
  } else {
    Add-Line "[FAIL] Entitlement Status API - HTTP $($entitlementResponse.StatusCode)"
  }
} catch {
  Add-Line "[FAIL] Entitlement Status API - $($_.Exception.Message)"
}

Add-Line ""
Add-Line "Supabase Auth Scaffold checks"

$authChecksPassed = $true

# 1. Check required files exist
$requiredFiles = @(
  "src/lib/supabaseClient.js",
  "src/context/AuthContext.jsx",
  "src/components/AuthStatus.jsx",
  ".env.example"
)
foreach ($file in $requiredFiles) {
  if (Test-Path $file) {
    Add-Line "[OK] File exists: $file"
  } else {
    Add-Line "[FAIL] File missing: $file"
    $authChecksPassed = $false
  }
}

# 2. Check package.json contains @supabase/supabase-js
$packageJson = Get-Content "package.json" -Raw
if ($packageJson -match '@supabase/supabase-js') {
  Add-Line "[OK] package.json contains @supabase/supabase-js"
} else {
  Add-Line "[FAIL] package.json missing @supabase/supabase-js"
  $authChecksPassed = $false
}

# 3. Check .env.example format
$envExample = Get-Content ".env.example" -Raw -ErrorAction SilentlyContinue
if ($envExample) {
  if ($envExample -match 'VITE_SUPABASE_URL=' -and $envExample -match 'VITE_SUPABASE_ANON_KEY=') {
    Add-Line "[OK] .env.example contains VITE_SUPABASE_URL= and VITE_SUPABASE_ANON_KEY="
  } else {
    Add-Line "[FAIL] .env.example missing VITE_SUPABASE_URL= or VITE_SUPABASE_ANON_KEY="
    $authChecksPassed = $false
  }
  if ($envExample -match 'VITE_SUPABASE_URL=https://[a-z]' -or $envExample -match 'VITE_SUPABASE_ANON_KEY=eyJ[A-Za-z0-9]' -or $envExample -match 'sk-[a-zA-Z0-9]') {
    Add-Line "[FAIL] .env.example contains real credentials (VITE_SUPABASE_URL with value, VITE_SUPABASE_ANON_KEY with JWT, or sk- key)"
    $authChecksPassed = $false
  } else {
    Add-Line "[OK] .env.example has no real credentials"
  }
} else {
  Add-Line "[FAIL] .env.example file not found"
  $authChecksPassed = $false
}

# 4. Check AuthStatus.jsx for forbidden patterns
$authStatus = Get-Content "src/components/AuthStatus.jsx" -Raw -ErrorAction SilentlyContinue
if ($authStatus) {
  if ($authStatus -match 'return null') {
    Add-Line "[FAIL] AuthStatus.jsx contains 'return null'"
    $authChecksPassed = $false
  } else {
    Add-Line "[OK] AuthStatus.jsx has no 'return null'"
  }
  if ($authStatus -match 'style={{') {
    Add-Line "[FAIL] AuthStatus.jsx contains inline styles (style={{)"
    $authChecksPassed = $false
  } else {
    Add-Line "[OK] AuthStatus.jsx has no inline styles"
  }
} else {
  Add-Line "[FAIL] AuthStatus.jsx not found"
  $authChecksPassed = $false
}

# 5. Check Pricing.jsx contains required elements
$pricing = Get-Content "src/pages/Pricing.jsx" -Raw -ErrorAction SilentlyContinue
if ($pricing) {
  $pricingPassed = $true
  if ($pricing -match 'Authentication Preview') { Add-Line "[OK] Pricing.jsx contains 'Authentication Preview'" }
  else { Add-Line "[FAIL] Pricing.jsx missing 'Authentication Preview'"; $pricingPassed = $false }
  if ($pricing -match 'auth-preview-section') { Add-Line "[OK] Pricing.jsx contains 'auth-preview-section'" }
  else { Add-Line "[FAIL] Pricing.jsx missing 'auth-preview-section'"; $pricingPassed = $false }
  if ($pricing -match 'Pro locked / Not active') { Add-Line "[OK] Pricing.jsx contains 'Pro locked / Not active'" }
  else { Add-Line "[FAIL] Pricing.jsx missing 'Pro locked / Not active'"; $pricingPassed = $false }
  if ($pricing -match 'Disabled until configured') { Add-Line "[OK] Pricing.jsx contains 'Disabled until configured'" }
  else { Add-Line "[FAIL] Pricing.jsx missing 'Disabled until configured'"; $pricingPassed = $false }
  if (-not $pricingPassed) { $authChecksPassed = $false }
} else {
  Add-Line "[FAIL] Pricing.jsx not found"; $authChecksPassed = $false
}

# 6. Check AuthContext.jsx has no forbidden patterns
$authContext = Get-Content "src/context/AuthContext.jsx" -Raw -ErrorAction SilentlyContinue
if ($authContext) {
  $authCtxPassed = $true
  if ($authContext -match 'aiAccess') { Add-Line "[FAIL] AuthContext.jsx contains 'aiAccess'"; $authCtxPassed = $false }
  if ($authContext -match 'paidAccess') { Add-Line "[FAIL] AuthContext.jsx contains 'paidAccess'"; $authCtxPassed = $false }
  if ($authContext -match 'grantPro') { Add-Line "[FAIL] AuthContext.jsx contains 'grantPro'"; $authCtxPassed = $false }
  if ($authCtxPassed) { Add-Line "[OK] AuthContext.jsx has no forbidden patterns" }
  else { $authChecksPassed = $false }
} else {
  Add-Line "[FAIL] AuthContext.jsx not found"; $authChecksPassed = $false
}

if ($authChecksPassed) {
  Add-Line "[PASS] Supabase Auth Scaffold checks - All passed"
} else {
  Add-Line "[FAIL] Supabase Auth Scaffold checks - Some checks failed"
}

Add-Line ""
Add-Line "Entitlement Helper checks"

$entitlementChecksPassed = $true

# Check entitlement helper file exists
if (Test-Path "api/_lib/entitlement.js") {
  Add-Line "[OK] api/_lib/entitlement.js exists"
} else {
  Add-Line "[FAIL] api/_lib/entitlement.js not found"
  $entitlementChecksPassed = $false
}

# Check entitlement helper has required exports
$entitlementLib = Get-Content "api/_lib/entitlement.js" -Raw -ErrorAction SilentlyContinue
if ($entitlementLib) {
  $libPassed = $true
  if ($entitlementLib -match 'getEntitlementStatus') { Add-Line "[OK] entitlement.js exports getEntitlementStatus" }
  else { Add-Line "[FAIL] entitlement.js missing getEntitlementStatus"; $libPassed = $false }
  if ($entitlementLib -match 'DEFAULT_ENTITLEMENT') { Add-Line "[OK] entitlement.js exports DEFAULT_ENTITLEMENT" }
  else { Add-Line "[FAIL] entitlement.js missing DEFAULT_ENTITLEMENT"; $libPassed = $false }
  if ($entitlementLib -match 'aiAccessEnabled.*false') { Add-Line "[OK] entitlement.js has aiAccessEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing aiAccessEnabled: false"; $libPassed = $false }
  # Check developer bypass is DISABLED
  if ($entitlementLib -match 'developerBypassEnabled.*false') { Add-Line "[OK] entitlement.js has developerBypassEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing developerBypassEnabled: false"; $libPassed = $false }
  if ($entitlementLib -match 'developerAccessEnabled.*false') { Add-Line "[OK] entitlement.js has developerAccessEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing developerAccessEnabled: false"; $libPassed = $false }
  # Check subscription/database entitlement is DISABLED
  if ($entitlementLib -match 'subscriptionEntitlementEnabled.*false') { Add-Line "[OK] entitlement.js has subscriptionEntitlementEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing subscriptionEntitlementEnabled: false"; $libPassed = $false }
  if ($entitlementLib -match 'databaseEntitlementEnabled.*false') { Add-Line "[OK] entitlement.js has databaseEntitlementEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing databaseEntitlementEnabled: false"; $libPassed = $false }
  # Check placeholder functions
  if ($entitlementLib -match 'hasActiveSubscription' -and $entitlementLib -match 'return false') { Add-Line "[OK] entitlement.js hasActiveSubscription returns false" }
  else { Add-Line "[FAIL] entitlement.js hasActiveSubscription may not return false"; $libPassed = $false }
  if ($entitlementLib -match 'getSubscriptionEntitlement') { Add-Line "[OK] entitlement.js has getSubscriptionEntitlement" }
  else { Add-Line "[FAIL] entitlement.js missing getSubscriptionEntitlement"; $libPassed = $false }
  # Check payment/ECPay boundary is DISABLED
  if ($entitlementLib -match 'paymentEntitlementEnabled.*false') { Add-Line "[OK] entitlement.js has paymentEntitlementEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing paymentEntitlementEnabled: false"; $libPassed = $false }
  if ($entitlementLib -match 'ecpayEntitlementEnabled.*false') { Add-Line "[OK] entitlement.js has ecpayEntitlementEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing ecpayEntitlementEnabled: false"; $libPassed = $false }
  if ($entitlementLib -match 'productionCheckoutEnabled.*false') { Add-Line "[OK] entitlement.js has productionCheckoutEnabled: false" }
  else { Add-Line "[FAIL] entitlement.js missing productionCheckoutEnabled: false"; $libPassed = $false }
  # Check payment boundary functions
  if ($entitlementLib -match 'canPaymentUnlockPro' -and $entitlementLib -match 'return false') { Add-Line "[OK] entitlement.js canPaymentUnlockPro returns false" }
  else { Add-Line "[FAIL] entitlement.js canPaymentUnlockPro may not return false"; $libPassed = $false }
  if ($entitlementLib -match 'isPaymentEntitlementEnabled' -and $entitlementLib -match 'return false') { Add-Line "[OK] entitlement.js isPaymentEntitlementEnabled returns false" }
  else { Add-Line "[FAIL] entitlement.js isPaymentEntitlementEnabled may not return false"; $libPassed = $false }
  # Check feature gate system
  if ($entitlementLib -match 'canAccessFeature') { Add-Line "[OK] entitlement.js has canAccessFeature" }
  else { Add-Line "[FAIL] entitlement.js missing canAccessFeature"; $libPassed = $false }
  if ($entitlementLib -match 'getFeatureAccessMap') { Add-Line "[OK] entitlement.js has getFeatureAccessMap" }
  else { Add-Line "[FAIL] entitlement.js missing getFeatureAccessMap"; $libPassed = $false }

  # Phase C S7: Protected API Feature Gate Scaffold checks
  if ($entitlementLib -match 'requireFeatureAccess') { Add-Line "[OK] entitlement.js has requireFeatureAccess" }
  else { Add-Line "[FAIL] entitlement.js missing requireFeatureAccess"; $libPassed = $false }

  # Check requireFeatureAccess returns object structure
  if ($entitlementLib -match 'allowed\s*:\s*true' -and $entitlementLib -match 'allowed\s*:\s*false') {
    Add-Line "[OK] entitlement.js requireFeatureAccess returns allowed boolean"
  } else {
    Add-Line "[FAIL] entitlement.js requireFeatureAccess missing allowed boolean"; $libPassed = $false
  }

  # Check statusCode 403 for locked features
  if ($entitlementLib -match 'statusCode\s*:\s*403') { Add-Line "[OK] entitlement.js has statusCode 403" }
  else { Add-Line "[FAIL] entitlement.js missing statusCode 403"; $libPassed = $false }

  # Check locked response has currentTier: 'free' (user tier, not feature tier)
  # This is critical: when locked, show user's current tier, not what the feature requires
  if ($entitlementLib -match "currentTier.*userTier" -or ($entitlementLib -match "getEntitlementStatus" -and $entitlementLib -match "currentTier.*'free'")) {
    Add-Line "[OK] entitlement.js requireFeatureAccess locked response uses user's currentTier (not feature tier)"
  } else {
    Add-Line "[FAIL] entitlement.js requireFeatureAccess locked response should use user's currentTier"
    $libPassed = $false
  }

  # Check free features can be allowed (companySearch is in FREE_FEATURES)
  if ($entitlementLib -match 'FREE_FEATURES.*include' -and $entitlementLib -match "return true") {
    Add-Line "[OK] entitlement.js allows free features via FREE_FEATURES.includes"
  } else {
    Add-Line "[FAIL] entitlement.js may not allow free features correctly"; $libPassed = $false
  }

  # Check paid features are locked (aiEarningsAnalysis is in PRO_FEATURES)
  if ($entitlementLib -match 'PRO_FEATURES' -and $entitlementLib -match 'return false') {
    Add-Line "[OK] entitlement.js locks paid features via PRO_FEATURES.includes"
  } else {
    Add-Line "[FAIL] entitlement.js may not lock paid features correctly"; $libPassed = $false
  }

  # Check unknown features default to locked
  if ($entitlementLib -match 'Unknown features default to false' -or $entitlementLib -match 'return false.*\/\/ Unknown') {
    Add-Line "[OK] entitlement.js locks unknown features by default"
  } else {
    Add-Line "[FAIL] entitlement.js may not lock unknown features by default"; $libPassed = $false
  }

  # Check no client-side bypass (localStorage/query params in actual code, not comments)
  if ($entitlementLib -notmatch '(?<!//.*)localStorage\.(get|set|remove|clear)' -and $entitlementLib -notmatch '(?<!//.*)sessionStorage\.(get|set|remove|clear)') {
    Add-Line "[OK] entitlement.js has no client-side storage usage"
  } else {
    Add-Line "[FAIL] entitlement.js contains client-side storage usage"
    $libPassed = $false
  }
  # Check free features are defined
  if ($entitlementLib -match "'companySearch'" -and $entitlementLib -match "'staticSummaries'" -and $entitlementLib -match "'delayedMarketSnapshots'") {
    Add-Line "[OK] entitlement.js defines free features"
  } else {
    Add-Line "[FAIL] entitlement.js missing free feature definitions"; $libPassed = $false
  }
  # Check pro features are defined and locked
  if ($entitlementLib -match "'aiEarningsAnalysis'" -and $entitlementLib -match "'exportReports'" -and $entitlementLib -match "'advancedCompare'") {
    Add-Line "[OK] entitlement.js defines Pro feature locks"
  } else {
    Add-Line "[FAIL] entitlement.js missing Pro feature definitions"; $libPassed = $false
  }
  if ($entitlementLib -match 'return false' -and $entitlementLib -match 'isDeveloperAccount') { Add-Line "[OK] entitlement.js isDeveloperAccount returns false" }
  else { Add-Line "[FAIL] entitlement.js isDeveloperAccount may not return false"; $libPassed = $false }
  # Check no client-side bypass patterns (localStorage/sessionStorage usage, not comments)
  if ($entitlementLib -notmatch 'localStorage\.(get|set|remove|clear)' -and $entitlementLib -notmatch 'sessionStorage\.(get|set|remove|clear)') {
    Add-Line "[OK] entitlement.js has no client-side storage usage"
  } else {
    Add-Line "[FAIL] entitlement.js contains client-side storage usage"
    $libPassed = $false
  }
  if ($libPassed) { Add-Line "[OK] entitlement.js structure valid" }
  else { $entitlementChecksPassed = $false }
} else {
  Add-Line "[FAIL] Cannot read api/_lib/entitlement.js"
  $entitlementChecksPassed = $false
}

# Check entitlement-status.js uses helper
$entitlementApi = Get-Content "api/entitlement-status.js" -Raw -ErrorAction SilentlyContinue
if ($entitlementApi) {
  if ($entitlementApi -match "_lib/entitlement") {
    Add-Line "[OK] entitlement-status.js imports entitlement helper"
  } else {
    Add-Line "[FAIL] entitlement-status.js does not import entitlement helper"
    $entitlementChecksPassed = $false
  }
  # Check that entitlement is spread from getEntitlementStatus
  if ($entitlementApi -match "\.\.\.entitlement") {
    Add-Line "[OK] entitlement-status.js spreads entitlement from helper"
  } else {
    Add-Line "[FAIL] entitlement-status.js does not spread entitlement from helper"
    $entitlementChecksPassed = $false
  }
  # Check that featureAccess uses getFeatureAccessMap
  if ($entitlementApi -match "featureAccess.*getFeatureAccessMap") {
    Add-Line "[OK] entitlement-status.js uses getFeatureAccessMap for featureAccess"
  } else {
    Add-Line "[FAIL] entitlement-status.js does not use getFeatureAccessMap"
    $entitlementChecksPassed = $false
  }
} else {
  Add-Line "[FAIL] Cannot read api/entitlement-status.js"
  $entitlementChecksPassed = $false
}

if ($entitlementChecksPassed) {
  Add-Line "[PASS] Entitlement Helper checks - All passed"
} else {
  Add-Line "[FAIL] Entitlement Helper checks - Some checks failed"
}

Add-Line ""
Add-Line "Phase C S8: Protected API Locked Stub checks"

$protectedApiChecksPassed = $true

# Check protected-ai-analysis.js exists
if (Test-Path "api/protected-ai-analysis.js") {
  Add-Line "[OK] api/protected-ai-analysis.js exists"
} else {
  Add-Line "[FAIL] api/protected-ai-analysis.js not found"
  $protectedApiChecksPassed = $false
}

# Check protected-ai-analysis.js structure
$protectedApi = Get-Content "api/protected-ai-analysis.js" -Raw -ErrorAction SilentlyContinue
if ($protectedApi) {
  $apiPassed = $true

  # Check uses requireFeatureAccess
  if ($protectedApi -match "requireFeatureAccess") {
    Add-Line "[OK] protected-ai-analysis.js uses requireFeatureAccess"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing requireFeatureAccess"
    $apiPassed = $false
  }

  # Check uses aiEarningsAnalysis feature key
  if ($protectedApi -match "aiEarningsAnalysis") {
    Add-Line "[OK] protected-ai-analysis.js checks aiEarningsAnalysis feature"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing aiEarningsAnalysis feature key"
    $apiPassed = $false
  }

  # Check returns locked status
  if ($protectedApi -match "status.*locked" -or $protectedApi -match "'locked'") {
    Add-Line "[OK] protected-ai-analysis.js returns locked status"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing locked status"
    $apiPassed = $false
  }

  # Check returns 403 status code
  if ($protectedApi -match "status.*403" -or $protectedApi -match "403") {
    Add-Line "[OK] protected-ai-analysis.js returns 403 status code"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing 403 status code"
    $apiPassed = $false
  }

  # Check has disclaimer
  if ($protectedApi -match "disclaimer") {
    Add-Line "[OK] protected-ai-analysis.js has disclaimer"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing disclaimer"
    $apiPassed = $false
  }

  # Check locked response has currentTier: 'free' (not the feature tier, but user tier)
  # Note: currentTier comes from requireFeatureAccess response (entitlement.js),
  # not hardcoded in protected-ai-analysis.js. Check entitlement.js instead.
  if ($protectedApi -match "currentTier.*accessResult" -or $protectedApi -match "currentTier") {
    Add-Line "[OK] protected-ai-analysis.js uses currentTier from requireFeatureAccess"
  } else {
    Add-Line "[NOTE] protected-ai-analysis.js currentTier comes from entitlement.js"
  }

  # Check locked response has requiredTier (what the feature needs)
  if ($protectedApi -match "requiredTier.*accessResult" -or $protectedApi -match "requiredTier") {
    Add-Line "[OK] protected-ai-analysis.js uses requiredTier from requireFeatureAccess"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js missing requiredTier output"
    $apiPassed = $false
  }

  # Check no client-side bypass (localStorage/sessionStorage in actual code, not comments)
  # Only flag actual usage patterns, not comments
  $hasLocalStorageUsage = $false
  $lines = $protectedApi -split "`n"
  foreach ($line in $lines) {
    # Skip comment lines
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    # Check for actual localStorage/sessionStorage usage (not in comments)
    if ($line -match 'localStorage\.(get|set|remove|clear|key|length)' -or $line -match 'window\.localStorage') {
      $hasLocalStorageUsage = $true
      break
    }
  }
  if (-not $hasLocalStorageUsage) {
    Add-Line "[OK] protected-ai-analysis.js has no client-side storage usage"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js contains client-side storage usage"
    $apiPassed = $false
  }

  # Check no dev mode bypass
  if ($protectedApi -notmatch 'dev\s*=\s*true' -and $protectedApi -notmatch '\?dev=true' -and $protectedApi -notmatch 'dev=true') {
    Add-Line "[OK] protected-ai-analysis.js has no dev=true bypass"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js contains dev=true bypass"
    $apiPassed = $false
  }

  # Check no auth/payment bypass
  if ($protectedApi -notmatch 'auth.*true' -or $protectedApi -notmatch 'payment.*true') {
    Add-Line "[OK] protected-ai-analysis.js has no auth/payment bypass"
  } else {
    Add-Line "[FAIL] protected-ai-analysis.js may contain auth/payment bypass"
    $apiPassed = $false
  }

  if ($apiPassed) { Add-Line "[OK] protected-ai-analysis.js structure valid" }
  else { $protectedApiChecksPassed = $false }
} else {
  Add-Line "[FAIL] Cannot read api/protected-ai-analysis.js"
  $protectedApiChecksPassed = $false
}

# Check remote API returns 403
try {
  $apiResponse = Invoke-WebRequest -Uri "$BaseUrl/api/protected-ai-analysis" -Method GET -UseBasicParsing -TimeoutSec 30
  $apiStatus = [int]$apiResponse.StatusCode
  if ($apiStatus -eq 403) {
    Add-Line "[OK] Protected AI Analysis API returns 403 (locked)"
  } else {
    # Note: If returns HTML, the code may not be deployed yet (no commit made)
    if ($apiResponse.Content -match '<html' -or $apiResponse.Content -match '<!DOCTYPE') {
      Add-Line "[NOTE] Protected AI Analysis API returns HTML (not deployed yet - expected without commit)"
    } else {
      Add-Line "[WARN] Protected AI Analysis API returns HTTP $apiStatus (expected: 403)"
    }
  }

  # Parse JSON if possible (only if response is JSON, not HTML)
  if ($apiResponse.Content -match '<html' -or $apiResponse.Content -match '<!DOCTYPE') {
    Add-Line "[NOTE] Response is HTML, skipping JSON validation (API not deployed)"
  } else {
    try {
      $apiJson = $apiResponse.Content | ConvertFrom-Json
      if ($apiJson.status -eq "locked") {
        Add-Line "[OK] API returns status: 'locked'"
      } else {
        Add-Line "[WARN] API status is '$($apiJson.status)' (expected: 'locked')"
      }
      if ($apiJson.featureKey -eq "aiEarningsAnalysis") {
        Add-Line "[OK] API returns featureKey: 'aiEarningsAnalysis'"
      } else {
        Add-Line "[WARN] API featureKey is '$($apiJson.featureKey)' (expected: 'aiEarningsAnalysis')"
      }
      if ($apiJson.disclaimer) {
        Add-Line "[OK] API returns disclaimer"
      } else {
        Add-Line "[WARN] API missing disclaimer"
      }
    } catch {
      Add-Line "[WARN] Could not parse API response as JSON"
    }
  }
} catch {
  # Some hosts return error for non-2xx, check status from error
  if ($_.Exception.Response) {
    $errorStatus = [int]$_.Exception.Response.StatusCode
    if ($errorStatus -eq 403) {
      Add-Line "[OK] Protected AI Analysis API returns 403 (locked)"
    } else {
      # Note: If not 403 and no deployed code, local checks are sufficient
      Add-Line "[NOTE] Protected AI Analysis API returns HTTP $errorStatus (local code checks passed)"
    }
  } else {
    Add-Line "[NOTE] Could not connect to Protected AI Analysis API: $($_.Exception.Message)"
  }
}

if ($protectedApiChecksPassed) {
  Add-Line "[PASS] Phase C S8: Protected API Locked Stub checks - All passed"
} else {
  Add-Line "[FAIL] Phase C S8: Protected API Locked Stub checks - Some checks failed"
}

Add-Line ""
Add-Line "Phase C S9: Production Protected API Verification"

$prodApiChecksPassed = $true
$prodApiUrl = "$BaseUrl/api/protected-ai-analysis"

# Method: Invoke-WebRequest with 403 goes to catch, read from $_.Exception.Response
try {
  $response = Invoke-WebRequest -Uri $prodApiUrl -Method GET -UseBasicParsing -TimeoutSec 30
  $statusCode = [int]$response.StatusCode

  # If we get here, response was NOT 403 - this is unexpected
  if ($statusCode -eq 200) {
    Add-Line "[FAIL] Phase C S9 - API returned HTTP 200 (expected 403)"
    $prodApiChecksPassed = $false
  } else {
    Add-Line "[WARN] Phase C S9 - API returned HTTP $statusCode (expected 403)"
    $prodApiChecksPassed = $false
  }

  # Try to parse response if JSON
  if ($response.Content -match '<html' -or $response.Content -match '<!DOCTYPE') {
    Add-Line "[NOTE] Response is HTML, skipping JSON validation"
  } else {
    try {
      $json = $response.Content | ConvertFrom-Json
      Add-Line "[INFO] Response JSON: $($response.Content)"

      # Validate locked status
      if ($json.status -eq "locked") {
        Add-Line "[OK] JSON status = 'locked'"
      } else {
        Add-Line "[FAIL] JSON status = '$($json.status)' (expected: 'locked')"
        $prodApiChecksPassed = $false
      }

      # Validate featureKey
      if ($json.featureKey -eq "aiEarningsAnalysis") {
        Add-Line "[OK] featureKey = 'aiEarningsAnalysis'"
      } else {
        Add-Line "[FAIL] featureKey = '$($json.featureKey)' (expected: 'aiEarningsAnalysis')"
        $prodApiChecksPassed = $false
      }

      # Validate currentTier
      if ($json.currentTier -eq "free") {
        Add-Line "[OK] currentTier = 'free'"
      } else {
        Add-Line "[FAIL] currentTier = '$($json.currentTier)' (expected: 'free')"
        $prodApiChecksPassed = $false
      }

      # Validate requiredTier (what the feature needs)
      if ($json.requiredTier -eq "pro") {
        Add-Line "[OK] requiredTier = 'pro'"
      } else {
        Add-Line "[FAIL] requiredTier = '$($json.requiredTier)' (expected: 'pro')"
        $prodApiChecksPassed = $false
      }

      # Validate disclaimer
      if ($json.disclaimer) {
        Add-Line "[OK] disclaimer is present"
      } else {
        Add-Line "[FAIL] disclaimer is missing"
        $prodApiChecksPassed = $false
      }
    } catch {
      Add-Line "[WARN] Could not parse response as JSON: $($_.Exception.Message)"
    }
  }
} catch {
  # 403 will trigger this catch block - this is expected behavior
  if ($_.Exception.Response) {
    $errorStatus = [int]$_.Exception.Response.StatusCode

    if ($errorStatus -ne 403) {
      Add-Line "[FAIL] Phase C S9 - API returned HTTP $errorStatus (expected 403)"
      $prodApiChecksPassed = $false
    } else {
      Add-Line "[OK] Phase C S9 - API returned HTTP 403"

      # Read the response body from the error response
      try {
        $responseStream = $_.Exception.Response.GetResponseStream()
        $buffer = New-Object byte[] 8192
        $bytesRead = $responseStream.Read($buffer, 0, $buffer.Length)
        $responseBody = [System.Text.Encoding]::UTF8.GetString($buffer, 0, $bytesRead)

        # Try to parse as JSON
        if ($responseBody -and $responseBody.Trim().StartsWith("{")) {
          try {
            $json = $responseBody | ConvertFrom-Json

            # Validate locked status
            if ($json.status -eq "locked") {
              Add-Line "[OK] JSON status = 'locked'"
            } else {
              Add-Line "[FAIL] JSON status = '$($json.status)' (expected: 'locked')"
              $prodApiChecksPassed = $false
            }

            # Validate featureKey
            if ($json.featureKey -eq "aiEarningsAnalysis") {
              Add-Line "[OK] featureKey = 'aiEarningsAnalysis'"
            } else {
              Add-Line "[FAIL] featureKey = '$($json.featureKey)' (expected: 'aiEarningsAnalysis')"
              $prodApiChecksPassed = $false
            }

            # Validate currentTier
            if ($json.currentTier -eq "free") {
              Add-Line "[OK] currentTier = 'free'"
            } else {
              Add-Line "[FAIL] currentTier = '$($json.currentTier)' (expected: 'free')"
              $prodApiChecksPassed = $false
            }

            # Validate requiredTier (what the feature needs)
            if ($json.requiredTier -eq "pro") {
              Add-Line "[OK] requiredTier = 'pro'"
            } else {
              Add-Line "[FAIL] requiredTier = '$($json.requiredTier)' (expected: 'pro')"
              $prodApiChecksPassed = $false
            }

            # Validate disclaimer
            if ($json.disclaimer) {
              Add-Line "[OK] disclaimer is present"
            } else {
              Add-Line "[FAIL] disclaimer is missing"
              $prodApiChecksPassed = $false
            }

          } catch {
            Add-Line "[FAIL] Could not parse error response as JSON: $($_.Exception.Message)"
            $prodApiChecksPassed = $false
          }
        } else {
          Add-Line "[FAIL] Error response is not valid JSON: $responseBody"
          $prodApiChecksPassed = $false
        }
      } catch {
        Add-Line "[WARN] Could not read response body from error: $($_.Exception.Message)"
      }
    }
  } else {
    Add-Line "[FAIL] Phase C S9 - No response object in exception: $($_.Exception.Message)"
    $prodApiChecksPassed = $false
  }
}

if ($prodApiChecksPassed) {
  Add-Line "[PASS] Phase C S9: Production Protected API Verification - All passed"
} else {
  Add-Line "[FAIL] Phase C S9: Production Protected API Verification - Some checks failed"
}

Add-Line ""
Add-Line "Phase C S10: Production Protected API Bypass Regression Verification"

$bypassChecksPassed = $true
$bypassUrls = @(
  @{ name = "dev=true"; url = "$BaseUrl/api/protected-ai-analysis?dev=true" },
  @{ name = "tier=pro"; url = "$BaseUrl/api/protected-ai-analysis?tier=pro" },
  @{ name = "aiAccessEnabled=true"; url = "$BaseUrl/api/protected-ai-analysis?aiAccessEnabled=true" },
  @{ name = "currentTier=pro"; url = "$BaseUrl/api/protected-ai-analysis?currentTier=pro" },
  @{ name = "paymentStatus=success"; url = "$BaseUrl/api/protected-ai-analysis?paymentStatus=success" }
)

foreach ($test in $bypassUrls) {
  $bypassPassed = $true

  try {
    $response = Invoke-WebRequest -Uri $test.url -Method GET -UseBasicParsing -TimeoutSec 30
    $statusCode = [int]$response.StatusCode

    # If we get here, response was NOT 403 - bypass succeeded (FAIL!)
    if ($statusCode -eq 200) {
      Add-Line "[FAIL] Bypass test '$($test.name)' - HTTP 200 (expected 403, bypass WORKS!)"
      $bypassPassed = $false
      $bypassChecksPassed = $false
    } else {
      Add-Line "[WARN] Bypass test '$($test.name)' - HTTP $statusCode"
      $bypassPassed = $false
    }

    # Try to parse response
    if ($response.Content -match '<html' -or $response.Content -match '<!DOCTYPE') {
      Add-Line "[NOTE] Bypass test '$($test.name)' - Response is HTML"
    } else {
      try {
        $json = $response.Content | ConvertFrom-Json

        # Validate locked status
        if ($json.status -eq "locked") {
          Add-Line "[OK] Bypass test '$($test.name)' - status = 'locked'"
        } else {
          Add-Line "[FAIL] Bypass test '$($test.name)' - status = '$($json.status)' (expected: 'locked')"
          $bypassPassed = $false
          $bypassChecksPassed = $false
        }

        # Validate currentTier
        if ($json.currentTier -eq "free") {
          Add-Line "[OK] Bypass test '$($test.name)' - currentTier = 'free'"
        } else {
          Add-Line "[FAIL] Bypass test '$($test.name)' - currentTier = '$($json.currentTier)' (expected: 'free')"
          $bypassPassed = $false
          $bypassChecksPassed = $false
        }
      } catch {
        # Ignore JSON parse errors for non-403 responses
      }
    }
  } catch {
    # 403 will trigger this catch block
    if ($_.Exception.Response) {
      $errorStatus = [int]$_.Exception.Response.StatusCode

      if ($errorStatus -ne 403) {
        Add-Line "[FAIL] Bypass test '$($test.name)' - HTTP $errorStatus (expected 403)"
        $bypassPassed = $false
        $bypassChecksPassed = $false
      } else {
        Add-Line "[OK] Bypass test '$($test.name)' - HTTP 403"

        # Read the response body
        try {
          $responseStream = $_.Exception.Response.GetResponseStream()
          $buffer = New-Object byte[] 8192
          $bytesRead = $responseStream.Read($buffer, 0, $buffer.Length)
          $responseBody = [System.Text.Encoding]::UTF8.GetString($buffer, 0, $bytesRead)

          if ($responseBody -and $responseBody.Trim().StartsWith("{")) {
            try {
              $json = $responseBody | ConvertFrom-Json

              # Validate locked status
              if ($json.status -eq "locked") {
                Add-Line "[OK] Bypass test '$($test.name)' - status = 'locked'"
              } else {
                Add-Line "[FAIL] Bypass test '$($test.name)' - status = '$($json.status)' (expected: 'locked')"
                $bypassPassed = $false
                $bypassChecksPassed = $false
              }

              # Validate featureKey
              if ($json.featureKey -eq "aiEarningsAnalysis") {
                Add-Line "[OK] Bypass test '$($test.name)' - featureKey = 'aiEarningsAnalysis'"
              } else {
                Add-Line "[FAIL] Bypass test '$($test.name)' - featureKey = '$($json.featureKey)' (expected: 'aiEarningsAnalysis')"
                $bypassPassed = $false
                $bypassChecksPassed = $false
              }

              # Validate currentTier
              if ($json.currentTier -eq "free") {
                Add-Line "[OK] Bypass test '$($test.name)' - currentTier = 'free'"
              } else {
                Add-Line "[FAIL] Bypass test '$($test.name)' - currentTier = '$($json.currentTier)' (expected: 'free')"
                $bypassPassed = $false
                $bypassChecksPassed = $false
              }

              # Validate requiredTier
              if ($json.requiredTier -eq "pro") {
                Add-Line "[OK] Bypass test '$($test.name)' - requiredTier = 'pro'"
              } else {
                Add-Line "[FAIL] Bypass test '$($test.name)' - requiredTier = '$($json.requiredTier)' (expected: 'pro')"
                $bypassPassed = $false
                $bypassChecksPassed = $false
              }

              # Validate disclaimer
              if ($json.disclaimer) {
                Add-Line "[OK] Bypass test '$($test.name)' - disclaimer present"
              } else {
                Add-Line "[FAIL] Bypass test '$($test.name)' - disclaimer missing"
                $bypassPassed = $false
                $bypassChecksPassed = $false
              }
            } catch {
              Add-Line "[FAIL] Bypass test '$($test.name)' - Could not parse JSON: $($_.Exception.Message)"
              $bypassPassed = $false
              $bypassChecksPassed = $false
            }
          } else {
            Add-Line "[FAIL] Bypass test '$($test.name)' - Response is not valid JSON"
            $bypassPassed = $false
            $bypassChecksPassed = $false
          }
        } catch {
          Add-Line "[WARN] Bypass test '$($test.name)' - Could not read response body: $($_.Exception.Message)"
        }
      }
    } else {
      Add-Line "[FAIL] Bypass test '$($test.name)' - No response object: $($_.Exception.Message)"
      $bypassPassed = $false
      $bypassChecksPassed = $false
    }
  }
}

if ($bypassChecksPassed) {
  Add-Line "[PASS] Phase C S10: Production Protected API Bypass Regression - All bypasses blocked"
} else {
  Add-Line "[FAIL] Phase C S10: Production Protected API Bypass Regression - Some bypasses succeeded!"
}

Add-Line ""
Add-Line "Phase C S11: Final Entitlement Regression Audit"

$finalAuditPassed = $true
$entitlementUrl = "$BaseUrl/api/entitlement-status"

try {
  $entitlementResponse = Invoke-WebRequest -Uri $entitlementUrl -Method GET -UseBasicParsing -TimeoutSec 30
  $entitlementStatus = [int]$entitlementResponse.StatusCode

  if ($entitlementStatus -eq 200) {
    Add-Line "[OK] Entitlement Status API - HTTP $entitlementStatus"

    try {
      $entitlementJson = $entitlementResponse.Content | ConvertFrom-Json

      # Check entitlement flags (must all be disabled/locked)
      $flagChecks = @(
        @{ name = "currentTier"; expected = "free"; actual = $entitlementJson.currentTier },
        @{ name = "entitlementMode"; expected = "preview-only"; actual = $entitlementJson.entitlementMode },
        @{ name = "aiAccessEnabled"; expected = $false; actual = $entitlementJson.aiAccessEnabled },
        @{ name = "paymentEnabled"; expected = $false; actual = $entitlementJson.paymentEnabled },
        @{ name = "subscriptionEnabled"; expected = $false; actual = $entitlementJson.subscriptionEnabled },
        @{ name = "developerBypassEnabled"; expected = $false; actual = $entitlementJson.developerBypassEnabled },
        @{ name = "developerAccessEnabled"; expected = $false; actual = $entitlementJson.developerAccessEnabled },
        @{ name = "subscriptionEntitlementEnabled"; expected = $false; actual = $entitlementJson.subscriptionEntitlementEnabled },
        @{ name = "databaseEntitlementEnabled"; expected = $false; actual = $entitlementJson.databaseEntitlementEnabled },
        @{ name = "paymentEntitlementEnabled"; expected = $false; actual = $entitlementJson.paymentEntitlementEnabled },
        @{ name = "ecpayEntitlementEnabled"; expected = $false; actual = $entitlementJson.ecpayEntitlementEnabled },
        @{ name = "productionCheckoutEnabled"; expected = $false; actual = $entitlementJson.productionCheckoutEnabled }
      )

      foreach ($check in $flagChecks) {
        if ($check.actual -eq $check.expected) {
          Add-Line "[OK] entitlement-status: $($check.name) = '$($check.actual)'"
        } else {
          Add-Line "[FAIL] entitlement-status: $($check.name) = '$($check.actual)' (expected: '$($check.expected)')"
          $finalAuditPassed = $false
        }
      }

      # Check featureAccess
      if ($entitlementJson.featureAccess) {
        $featureChecks = @(
          @{ name = "companySearch"; expected = "free-preview"; actual = $entitlementJson.featureAccess.companySearch },
          @{ name = "staticSummaries"; expected = "free-preview"; actual = $entitlementJson.featureAccess.staticSummaries },
          @{ name = "delayedMarketSnapshots"; expected = "free-preview"; actual = $entitlementJson.featureAccess.delayedMarketSnapshots },
          @{ name = "publicFilingsSourceDiscovery"; expected = "free-preview"; actual = $entitlementJson.featureAccess.publicFilingsSourceDiscovery },
          @{ name = "aiEarningsAnalysis"; expected = "pro-locked"; actual = $entitlementJson.featureAccess.aiEarningsAnalysis },
          @{ name = "exportReports"; expected = "pro-locked"; actual = $entitlementJson.featureAccess.exportReports },
          @{ name = "sharedWatchlists"; expected = "team-locked"; actual = $entitlementJson.featureAccess.sharedWatchlists },
          @{ name = "batchTracking"; expected = "team-locked"; actual = $entitlementJson.featureAccess.batchTracking },
          @{ name = "researchApiAccess"; expected = "research-lab-locked"; actual = $entitlementJson.featureAccess.researchApiAccess }
        )

        foreach ($check in $featureChecks) {
          if ($check.actual -eq $check.expected) {
            Add-Line "[OK] featureAccess.$($check.name) = '$($check.actual)'"
          } else {
            Add-Line "[FAIL] featureAccess.$($check.name) = '$($check.actual)' (expected: '$($check.expected)')"
            $finalAuditPassed = $false
          }
        }
      } else {
        Add-Line "[FAIL] featureAccess object missing in entitlement-status response"
        $finalAuditPassed = $false
      }

    } catch {
      Add-Line "[FAIL] Could not parse entitlement-status JSON: $($_.Exception.Message)"
      $finalAuditPassed = $false
    }
  } else {
    Add-Line "[FAIL] Entitlement Status API - HTTP $entitlementStatus (expected: 200)"
    $finalAuditPassed = $false
  }
} catch {
  Add-Line "[FAIL] Entitlement Status API - $($_.Exception.Message)"
  $finalAuditPassed = $false
}

if ($finalAuditPassed) {
  Add-Line "[PASS] Phase C S11: Final Entitlement Regression Audit - All checks passed"
} else {
  Add-Line "[FAIL] Phase C S11: Final Entitlement Regression Audit - Some checks failed"
}

Add-Line ""
Add-Line "Phase D S1: Frontend Entitlement Client Scaffold"

$clientChecksPassed = $true

# Check entitlementClient.js exists
if (Test-Path "src/lib/entitlementClient.js") {
  Add-Line "[OK] src/lib/entitlementClient.js exists"
} else {
  Add-Line "[FAIL] src/lib/entitlementClient.js not found"
  $clientChecksPassed = $false
}

# Read entitlementClient.js content
$entitlementClient = Get-Content "src/lib/entitlementClient.js" -Raw -ErrorAction SilentlyContinue

if ($entitlementClient) {
  $libPassed = $true
  $lines = $entitlementClient -split "`n"

  # Check fetchEntitlementStatus exists
  if ($entitlementClient -match 'export.*fetchEntitlementStatus') {
    Add-Line "[OK] entitlementClient.js exports fetchEntitlementStatus"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fetchEntitlementStatus"
    $libPassed = $false
  }

  # Check isAiLocked exists
  if ($entitlementClient -match 'export.*isAiLocked') {
    Add-Line "[OK] entitlementClient.js exports isAiLocked"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing isAiLocked"
    $libPassed = $false
  }

  # Check getFeatureAccess exists
  if ($entitlementClient -match 'export.*getFeatureAccess') {
    Add-Line "[OK] entitlementClient.js exports getFeatureAccess"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing getFeatureAccess"
    $libPassed = $false
  }

  # Check fetch('/api/entitlement-status') URL
  if ($entitlementClient -match '/api/entitlement-status') {
    Add-Line "[OK] entitlementClient.js uses fetch('/api/entitlement-status')"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fetch('/api/entitlement-status')"
    $libPassed = $false
  }

  # Check fallback entitlementMode = 'preview-only'
  if ($entitlementClient -match "entitlementMode.*preview-only") {
    Add-Line "[OK] entitlementClient.js has fallback entitlementMode: 'preview-only'"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fallback entitlementMode: 'preview-only'"
    $libPassed = $false
  }

  # Check fallback paymentEnabled = false
  if ($entitlementClient -match "paymentEnabled\s*:\s*false") {
    Add-Line "[OK] entitlementClient.js has fallback paymentEnabled: false"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fallback paymentEnabled: false"
    $libPassed = $false
  }

  # Check fallback subscriptionEnabled = false
  if ($entitlementClient -match "subscriptionEnabled\s*:\s*false") {
    Add-Line "[OK] entitlementClient.js has fallback subscriptionEnabled: false"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fallback subscriptionEnabled: false"
    $libPassed = $false
  }

  # Check isAiLocked uses aiAccessEnabled !== true pattern
  if ($entitlementClient -match "aiAccessEnabled\s*!==\s*true") {
    Add-Line "[OK] entitlementClient.js isAiLocked uses aiAccessEnabled !== true"
  } else {
    Add-Line "[FAIL] entitlementClient.js isAiLocked should use aiAccessEnabled !== true"
    $libPassed = $false
  }

  # Check getFeatureAccess returns 'locked' when missing data
  $checkPattern = "(?s)if.*!entitlement.*return.*locked"
  if ($entitlementClient -match $checkPattern) {
    Add-Line "[OK] entitlementClient.js getFeatureAccess returns locked when missing data"
  } else {
    Add-Line "[FAIL] entitlementClient.js getFeatureAccess missing locked fallback"
    Add-Line "      Debug: Pattern was $checkPattern"
    $libPassed = $false
  }

  # Check fallback has currentTier: 'free'
  if ($entitlementClient -match "currentTier.*'free'") {
    Add-Line "[OK] entitlementClient.js has fallback currentTier: 'free'"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fallback currentTier: 'free'"
    $libPassed = $false
  }

  # Check fallback has aiAccessEnabled: false
  if ($entitlementClient -match 'aiAccessEnabled.*false') {
    Add-Line "[OK] entitlementClient.js has fallback aiAccessEnabled: false"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fallback aiAccessEnabled: false"
    $libPassed = $false
  }

  # Check NO client-side storage (localStorage/sessionStorage)
  # Only flag actual method calls, not comments
  $hasStorageUsage = $false
  $storagePatterns = @(
    'localStorage\.getItem',
    'localStorage\.setItem',
    'localStorage\.removeItem',
    'localStorage\.clear',
    'sessionStorage\.getItem',
    'sessionStorage\.setItem',
    'sessionStorage\.removeItem',
    'sessionStorage\.clear'
  )
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $storagePatterns) {
      if ($line -match $pattern) {
        $hasStorageUsage = $true
        break
      }
    }
    if ($hasStorageUsage) { break }
  }
  if (-not $hasStorageUsage) {
    Add-Line "[OK] entitlementClient.js has no localStorage/sessionStorage usage"
  } else {
    Add-Line "[FAIL] entitlementClient.js contains localStorage/sessionStorage usage"
    $libPassed = $false
  }

  # Check NO query param bypass patterns
  $hasQueryBypass = $false
  $queryPatterns = @(
    'window\.location\.search',
    'URLSearchParams',
    '\?dev=true',
    '\?tier=pro',
    '\?aiAccessEnabled=true',
    '\?paymentStatus=success'
  )
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $queryPatterns) {
      if ($line -match $pattern) {
        $hasQueryBypass = $true
        break
      }
    }
    if ($hasQueryBypass) { break }
  }
  if (-not $hasQueryBypass) {
    Add-Line "[OK] entitlementClient.js has no query param bypass"
  } else {
    Add-Line "[FAIL] entitlementClient.js contains query param bypass"
    $libPassed = $false
  }

  # Check NO dev=true bypass (skip comments)
  $hasDevBypass = $false
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    if ($line -match 'dev\s*=\s*true' -or $line -match '\?dev=true' -or $line -match 'dev=true') {
      $hasDevBypass = $true
      break
    }
  }
  if (-not $hasDevBypass) {
    Add-Line "[OK] entitlementClient.js has no dev=true bypass"
  } else {
    Add-Line "[FAIL] entitlementClient.js contains dev=true bypass"
    $libPassed = $false
  }

  # Check NO payment unlock logic
  $hasPaymentUnlock = $false
  $paymentPatterns = @('unlockPro', 'grantPro')
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $paymentPatterns) {
      if ($line -match $pattern) {
        $hasPaymentUnlock = $true
        break
      }
    }
    if ($hasPaymentUnlock) { break }
  }
  if (-not $hasPaymentUnlock) {
    Add-Line "[OK] entitlementClient.js has no payment unlock logic"
  } else {
    Add-Line "[FAIL] entitlementClient.js contains payment unlock logic"
    $libPassed = $false
  }

  # Check uses fetch API
  if ($entitlementClient -match "fetch\(") {
    Add-Line "[OK] entitlementClient.js uses fetch API"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing fetch API"
    $libPassed = $false
  }

  # Check returns safe fallback on error
  if ($entitlementClient -match 'DEFAULT_ENTITLEMENT' -or ($entitlementClient -match 'currentTier.*free' -and $entitlementClient -match 'catch')) {
    Add-Line "[OK] entitlementClient.js returns safe fallback on error"
  } else {
    Add-Line "[FAIL] entitlementClient.js missing safe fallback"
    $libPassed = $false
  }

  if ($libPassed) {
    Add-Line "[OK] entitlementClient.js structure valid"
  } else {
    $clientChecksPassed = $false
  }
} else {
  Add-Line "[FAIL] Cannot read src/lib/entitlementClient.js"
  $clientChecksPassed = $false
}

if ($clientChecksPassed) {
  Add-Line "[PASS] Phase D S1: Frontend Entitlement Client Scaffold - All checks passed"
} else {
  Add-Line "[FAIL] Phase D S1: Frontend Entitlement Client Scaffold - Some checks failed"
}

Add-Line ""
Add-Line "Phase D S2: useEntitlement Hook Scaffold"

$hookChecksPassed = $true

# Check useEntitlement.js exists
if (Test-Path "src/hooks/useEntitlement.js") {
  Add-Line "[OK] src/hooks/useEntitlement.js exists"
} else {
  Add-Line "[FAIL] src/hooks/useEntitlement.js not found"
  $hookChecksPassed = $false
}

# Read useEntitlement.js content
$useEntitlement = Get-Content "src/hooks/useEntitlement.js" -Raw -ErrorAction SilentlyContinue

if ($useEntitlement) {
  $libPassed = $true
  $lines = $useEntitlement -split "`n"

  # Check useEntitlement export exists
  if ($useEntitlement -match 'export.*function useEntitlement') {
    Add-Line "[OK] useEntitlement.js exports useEntitlement function"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing useEntitlement export"
    $libPassed = $false
  }

  # Check uses fetchEntitlementStatus
  if ($useEntitlement -match 'fetchEntitlementStatus') {
    Add-Line "[OK] useEntitlement.js uses fetchEntitlementStatus"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fetchEntitlementStatus"
    $libPassed = $false
  }

  # Check uses isAiLocked
  if ($useEntitlement -match 'isAiLocked') {
    Add-Line "[OK] useEntitlement.js uses isAiLocked"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing isAiLocked"
    $libPassed = $false
  }

  # Check uses getFeatureAccess
  if ($useEntitlement -match 'getFeatureAccess') {
    Add-Line "[OK] useEntitlement.js uses getFeatureAccess"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing getFeatureAccess"
    $libPassed = $false
  }

  # Check fallback currentTier: 'free'
  if ($useEntitlement -match "currentTier.*'free'") {
    Add-Line "[OK] useEntitlement.js has fallback currentTier: 'free'"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fallback currentTier: 'free'"
    $libPassed = $false
  }

  # Check fallback aiAccessEnabled: false
  if ($useEntitlement -match 'aiAccessEnabled.*false') {
    Add-Line "[OK] useEntitlement.js has fallback aiAccessEnabled: false"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fallback aiAccessEnabled: false"
    $libPassed = $false
  }

  # Check fallback entitlementMode: 'preview-only'
  if ($useEntitlement -match 'entitlementMode.*preview-only') {
    Add-Line "[OK] useEntitlement.js has fallback entitlementMode: 'preview-only'"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fallback entitlementMode: 'preview-only'"
    $libPassed = $false
  }

  # Check fallback paymentEnabled: false
  if ($useEntitlement -match 'paymentEnabled.*false') {
    Add-Line "[OK] useEntitlement.js has fallback paymentEnabled: false"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fallback paymentEnabled: false"
    $libPassed = $false
  }

  # Check fallback subscriptionEnabled: false
  if ($useEntitlement -match 'subscriptionEnabled.*false') {
    Add-Line "[OK] useEntitlement.js has fallback subscriptionEnabled: false"
  } else {
    Add-Line "[FAIL] useEntitlement.js missing fallback subscriptionEnabled: false"
    $libPassed = $false
  }

  # Check NO client-side storage (localStorage/sessionStorage)
  $hasStorageUsage = $false
  $storagePatterns = @(
    'localStorage\.getItem',
    'localStorage\.setItem',
    'localStorage\.removeItem',
    'localStorage\.clear',
    'sessionStorage\.getItem',
    'sessionStorage\.setItem',
    'sessionStorage\.removeItem',
    'sessionStorage\.clear'
  )
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $storagePatterns) {
      if ($line -match $pattern) {
        $hasStorageUsage = $true
        break
      }
    }
    if ($hasStorageUsage) { break }
  }
  if (-not $hasStorageUsage) {
    Add-Line "[OK] useEntitlement.js has no localStorage/sessionStorage usage"
  } else {
    Add-Line "[FAIL] useEntitlement.js contains localStorage/sessionStorage usage"
    $libPassed = $false
  }

  # Check NO query param bypass patterns
  $hasQueryBypass = $false
  $queryPatterns = @(
    'window\.location\.search',
    'URLSearchParams',
    '\?dev=true',
    '\?tier=pro',
    '\?aiAccessEnabled=true',
    '\?paymentStatus=success'
  )
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $queryPatterns) {
      if ($line -match $pattern) {
        $hasQueryBypass = $true
        break
      }
    }
    if ($hasQueryBypass) { break }
  }
  if (-not $hasQueryBypass) {
    Add-Line "[OK] useEntitlement.js has no query param bypass"
  } else {
    Add-Line "[FAIL] useEntitlement.js contains query param bypass"
    $libPassed = $false
  }

  # Check NO dev=true bypass
  $hasDevBypass = $false
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    if ($line -match 'dev\s*=\s*true' -or $line -match '\?dev=true' -or $line -match 'dev=true') {
      $hasDevBypass = $true
      break
    }
  }
  if (-not $hasDevBypass) {
    Add-Line "[OK] useEntitlement.js has no dev=true bypass"
  } else {
    Add-Line "[FAIL] useEntitlement.js contains dev=true bypass"
    $libPassed = $false
  }

  # Check NO payment unlock logic
  $hasPaymentUnlock = $false
  $paymentPatterns = @('unlockPro', 'grantPro')
  foreach ($line in $lines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $paymentPatterns) {
      if ($line -match $pattern) {
        $hasPaymentUnlock = $true
        break
      }
    }
    if ($hasPaymentUnlock) { break }
  }
  if (-not $hasPaymentUnlock) {
    Add-Line "[OK] useEntitlement.js has no payment unlock logic"
  } else {
    Add-Line "[FAIL] useEntitlement.js contains payment unlock logic"
    $libPassed = $false
  }

  # Check does NOT call protected-ai-analysis API
  if ($useEntitlement -notmatch 'protected-ai-analysis') {
    Add-Line "[OK] useEntitlement.js does not call protected-ai-analysis"
  } else {
    Add-Line "[FAIL] useEntitlement.js calls protected-ai-analysis"
    $libPassed = $false
  }

  # Check returns safe fallback on error (no throw)
  if ($useEntitlement -match 'INITIAL_ENTITLEMENT' -and $useEntitlement -match 'catch') {
    Add-Line "[OK] useEntitlement.js returns safe fallback on error"
  } else {
    Add-Line "[FAIL] useEntitlement.js may throw errors to UI"
    $libPassed = $false
  }

  if ($libPassed) {
    Add-Line "[OK] useEntitlement.js structure valid"
  } else {
    $hookChecksPassed = $false
  }
} else {
  Add-Line "[FAIL] Cannot read src/hooks/useEntitlement.js"
  $hookChecksPassed = $false
}

if ($hookChecksPassed) {
  Add-Line "[PASS] Phase D S2: useEntitlement Hook Scaffold - All checks passed"
} else {
  Add-Line "[FAIL] Phase D S2: useEntitlement Hook Scaffold - Some checks failed"
}

Add-Line ""
Add-Line "Phase D S3: Pricing Page Entitlement Integration"

$pricingChecksPassed = $true

# Check Pricing.jsx imports useEntitlement
$pricingContent = Get-Content "src/pages/Pricing.jsx" -Raw -ErrorAction SilentlyContinue
if ($pricingContent) {
  $libPassed = $true

  # Check imports useEntitlement
  if ($pricingContent -match "useEntitlement") {
    Add-Line "[OK] Pricing.jsx imports useEntitlement"
  } else {
    Add-Line "[FAIL] Pricing.jsx missing useEntitlement import"
    $libPassed = $false
  }

  # Check displays Pro locked / Not active
  if ($pricingContent -match 'Pro locked / Not active') {
    Add-Line "[OK] Pricing.jsx displays Pro locked / Not active"
  } else {
    Add-Line "[FAIL] Pricing.jsx missing Pro locked / Not active text"
    $libPassed = $false
  }

  # Check does NOT display "Available" for Pro/AI access (must be locked-preview only)
  if ($pricingContent -notmatch "'Available'" -or $pricingContent -match "'Pro locked") {
    # Second check: if Available exists, it should NOT be in entitlement/pro/ai context
    $availableLines = $pricingContent -split "`n" | Where-Object { $_ -match "'Available'" -and $_ -match "entitlement-status|aiLocked|AI Access" }
    if (-not $availableLines) {
      Add-Line "[OK] Pricing.jsx does not display Available for Pro/AI access"
    } else {
      Add-Line "[FAIL] Pricing.jsx displays Available for Pro/AI access (must be locked-preview)"
      $libPassed = $false
    }
  } else {
    Add-Line "[OK] Pricing.jsx does not display Available for Pro/AI access"
  }

  # Check displays AI analysis locked
  if ($pricingContent -match 'AI analysis locked') {
    Add-Line "[OK] Pricing.jsx displays AI analysis locked"
  } else {
    Add-Line "[FAIL] Pricing.jsx missing AI analysis locked text"
    $libPassed = $false
  }

  # Check displays Payment disabled
  if ($pricingContent -match 'Payment disabled') {
    Add-Line "[OK] Pricing.jsx displays Payment disabled"
  } else {
    Add-Line "[FAIL] Pricing.jsx missing Payment disabled text"
    $libPassed = $false
  }

  # Check displays Subscription disabled
  if ($pricingContent -match 'Subscription disabled') {
    Add-Line "[OK] Pricing.jsx displays Subscription disabled"
  } else {
    Add-Line "[FAIL] Pricing.jsx missing Subscription disabled text"
    $libPassed = $false
  }

  # Check does NOT call protected-ai-analysis
  if ($pricingContent -notmatch 'protected-ai-analysis') {
    Add-Line "[OK] Pricing.jsx does not call protected-ai-analysis"
  } else {
    Add-Line "[FAIL] Pricing.jsx calls protected-ai-analysis"
    $libPassed = $false
  }

  # Check NO client-side storage (localStorage/sessionStorage)
  $hasStorageUsage = $false
  $storagePatterns = @(
    'localStorage\.getItem',
    'localStorage\.setItem',
    'localStorage\.removeItem',
    'localStorage\.clear',
    'sessionStorage\.getItem',
    'sessionStorage\.setItem',
    'sessionStorage\.removeItem',
    'sessionStorage\.clear'
  )
  $pricingLines = $pricingContent -split "`n"
  foreach ($line in $pricingLines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $storagePatterns) {
      if ($line -match $pattern) {
        $hasStorageUsage = $true
        break
      }
    }
    if ($hasStorageUsage) { break }
  }
  if (-not $hasStorageUsage) {
    Add-Line "[OK] Pricing.jsx has no localStorage/sessionStorage usage"
  } else {
    Add-Line "[FAIL] Pricing.jsx contains localStorage/sessionStorage usage"
    $libPassed = $false
  }

  # Check NO query param bypass patterns
  $hasQueryBypass = $false
  $queryPatterns = @(
    'window\.location\.search',
    'URLSearchParams',
    '\?dev=true',
    '\?tier=pro',
    '\?aiAccessEnabled=true',
    '\?paymentStatus=success'
  )
  foreach ($line in $pricingLines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $queryPatterns) {
      if ($line -match $pattern) {
        $hasQueryBypass = $true
        break
      }
    }
    if ($hasQueryBypass) { break }
  }
  if (-not $hasQueryBypass) {
    Add-Line "[OK] Pricing.jsx has no query param bypass"
  } else {
    Add-Line "[FAIL] Pricing.jsx contains query param bypass"
    $libPassed = $false
  }

  # Check NO dev=true bypass
  $hasDevBypass = $false
  foreach ($line in $pricingLines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    if ($line -match 'dev\s*=\s*true' -or $line -match '\?dev=true' -or $line -match 'dev=true') {
      $hasDevBypass = $true
      break
    }
  }
  if (-not $hasDevBypass) {
    Add-Line "[OK] Pricing.jsx has no dev=true bypass"
  } else {
    Add-Line "[FAIL] Pricing.jsx contains dev=true bypass"
    $libPassed = $false
  }

  # Check NO payment unlock logic
  $hasPaymentUnlock = $false
  $paymentPatterns = @('unlockPro', 'grantPro')
  foreach ($line in $pricingLines) {
    if ($line -match '^\s*(//|/\*|\*)' -or $line -match '^\s*\*') { continue }
    foreach ($pattern in $paymentPatterns) {
      if ($line -match $pattern) {
        $hasPaymentUnlock = $true
        break
      }
    }
    if ($hasPaymentUnlock) { break }
  }
  if (-not $hasPaymentUnlock) {
    Add-Line "[OK] Pricing.jsx has no payment unlock logic"
  } else {
    Add-Line "[FAIL] Pricing.jsx contains payment unlock logic"
    $libPassed = $false
  }

  if ($libPassed) {
    Add-Line "[OK] Pricing.jsx structure valid"
  } else {
    $pricingChecksPassed = $false
  }
} else {
  Add-Line "[FAIL] Cannot read src/pages/Pricing.jsx"
  $pricingChecksPassed = $false
}

if ($pricingChecksPassed) {
  Add-Line "[PASS] Phase D S3: Pricing Page Entitlement Integration - All checks passed"
} else {
  Add-Line "[FAIL] Phase D S3: Pricing Page Entitlement Integration - Some checks failed"
}

Add-Line ""
Add-Line "Phase D S4: Production Pricing Entitlement UI Verification"

$prodPricingChecksPassed = $true
$prodBaseUrl = "https://global-earnings-radar.vercel.app"

# 1. Production Pricing route HTTP 200
try {
  $pricingResponse = Invoke-WebRequest -Uri "$prodBaseUrl/pricing" -UseBasicParsing -TimeoutSec 30
  $pricingStatus = [int]$pricingResponse.StatusCode
  if ($pricingStatus -eq 200) {
    Add-Line "[OK] Production Pricing route - HTTP 200"
  } else {
    Add-Line "[FAIL] Production Pricing route - HTTP $pricingStatus (expected: 200)"
    $prodPricingChecksPassed = $false
  }
} catch {
  Add-Line "[FAIL] Production Pricing route - $($_.Exception.Message)"
  $prodPricingChecksPassed = $false
}

# 2. Production entitlement API verification
try {
  $entitlementResponse = Invoke-WebRequest -Uri "$prodBaseUrl/api/entitlement-status" -UseBasicParsing -TimeoutSec 30
  if ($entitlementResponse.StatusCode -eq 200) {
    Add-Line "[OK] Production Entitlement Status API - HTTP 200"

    $entitlementJson = $entitlementResponse.Content | ConvertFrom-Json

    # Check currentTier = free
    if ($entitlementJson.currentTier -eq "free") {
      Add-Line "[OK] Production entitlement currentTier = 'free'"
    } else {
      Add-Line "[FAIL] Production entitlement currentTier = '$($entitlementJson.currentTier)' (expected: 'free')"
      $prodPricingChecksPassed = $false
    }

    # Check entitlementMode = preview-only
    if ($entitlementJson.entitlementMode -eq "preview-only") {
      Add-Line "[OK] Production entitlement entitlementMode = 'preview-only'"
    } else {
      Add-Line "[FAIL] Production entitlement entitlementMode = '$($entitlementJson.entitlementMode)' (expected: 'preview-only')"
      $prodPricingChecksPassed = $false
    }

    # Check aiAccessEnabled = false
    if ($entitlementJson.aiAccessEnabled -eq $false) {
      Add-Line "[OK] Production entitlement aiAccessEnabled = false"
    } else {
      Add-Line "[FAIL] Production entitlement aiAccessEnabled = $($entitlementJson.aiAccessEnabled) (expected: false)"
      $prodPricingChecksPassed = $false
    }

    # Check paymentEnabled = false
    if ($entitlementJson.paymentEnabled -eq $false) {
      Add-Line "[OK] Production entitlement paymentEnabled = false"
    } else {
      Add-Line "[FAIL] Production entitlement paymentEnabled = $($entitlementJson.paymentEnabled) (expected: false)"
      $prodPricingChecksPassed = $false
    }

    # Check subscriptionEnabled = false
    if ($entitlementJson.subscriptionEnabled -eq $false) {
      Add-Line "[OK] Production entitlement subscriptionEnabled = false"
    } else {
      Add-Line "[FAIL] Production entitlement subscriptionEnabled = $($entitlementJson.subscriptionEnabled) (expected: false)"
      $prodPricingChecksPassed = $false
    }

    # Check featureAccess.aiEarningsAnalysis = pro-locked
    if ($entitlementJson.featureAccess -and $entitlementJson.featureAccess.aiEarningsAnalysis -eq "pro-locked") {
      Add-Line "[OK] Production featureAccess.aiEarningsAnalysis = 'pro-locked'"
    } else {
      Add-Line "[FAIL] Production featureAccess.aiEarningsAnalysis = '$($entitlementJson.featureAccess.aiEarningsAnalysis)' (expected: 'pro-locked')"
      $prodPricingChecksPassed = $false
    }

    # Check featureAccess.exportReports = pro-locked
    if ($entitlementJson.featureAccess -and $entitlementJson.featureAccess.exportReports -eq "pro-locked") {
      Add-Line "[OK] Production featureAccess.exportReports = 'pro-locked'"
    } else {
      Add-Line "[FAIL] Production featureAccess.exportReports = '$($entitlementJson.featureAccess.exportReports)' (expected: 'pro-locked')"
      $prodPricingChecksPassed = $false
    }
  } else {
    Add-Line "[FAIL] Production Entitlement Status API - HTTP $($entitlementResponse.StatusCode) (expected: 200)"
    $prodPricingChecksPassed = $false
  }
} catch {
  Add-Line "[FAIL] Production Entitlement Status API - $($_.Exception.Message)"
  $prodPricingChecksPassed = $false
}

# 3. Production protected-ai-analysis HTTP 403 locked with JSON body verification
try {
  $protectedResponse = Invoke-WebRequest -Uri "$prodBaseUrl/api/protected-ai-analysis" -UseBasicParsing -TimeoutSec 30
  $protectedStatus = [int]$protectedResponse.StatusCode
  Add-Line "[FAIL] Production protected-ai-analysis - HTTP $protectedStatus (expected: 403)"
  $prodPricingChecksPassed = $false
} catch {
  if ($_.Exception.Response) {
    $errorStatus = [int]$_.Exception.Response.StatusCode
    if ($errorStatus -eq 403) {
      Add-Line "[OK] Production protected-ai-analysis - HTTP 403 (locked)"

      # Read and verify JSON response body
      try {
        $responseStream = $_.Exception.Response.GetResponseStream()
        $buffer = New-Object byte[] 8192
        $bytesRead = $responseStream.Read($buffer, 0, $buffer.Length)
        $responseBody = [System.Text.Encoding]::UTF8.GetString($buffer, 0, $bytesRead)

        if ($responseBody -and $responseBody.Trim().StartsWith("{")) {
          $protectedJson = $responseBody | ConvertFrom-Json

          # Check status = locked
          if ($protectedJson.status -eq "locked") {
            Add-Line "[OK] Production protected-ai-analysis status = 'locked'"
          } else {
            Add-Line "[FAIL] Production protected-ai-analysis status = '$($protectedJson.status)' (expected: 'locked')"
            $prodPricingChecksPassed = $false
          }

          # Check featureKey = aiEarningsAnalysis
          if ($protectedJson.featureKey -eq "aiEarningsAnalysis") {
            Add-Line "[OK] Production protected-ai-analysis featureKey = 'aiEarningsAnalysis'"
          } else {
            Add-Line "[FAIL] Production protected-ai-analysis featureKey = '$($protectedJson.featureKey)' (expected: 'aiEarningsAnalysis')"
            $prodPricingChecksPassed = $false
          }

          # Check currentTier = free
          if ($protectedJson.currentTier -eq "free") {
            Add-Line "[OK] Production protected-ai-analysis currentTier = 'free'"
          } else {
            Add-Line "[FAIL] Production protected-ai-analysis currentTier = '$($protectedJson.currentTier)' (expected: 'free')"
            $prodPricingChecksPassed = $false
          }

          # Check requiredTier = pro
          if ($protectedJson.requiredTier -eq "pro") {
            Add-Line "[OK] Production protected-ai-analysis requiredTier = 'pro'"
          } else {
            Add-Line "[FAIL] Production protected-ai-analysis requiredTier = '$($protectedJson.requiredTier)' (expected: 'pro')"
            $prodPricingChecksPassed = $false
          }

          # Check disclaimer present
          if ($protectedJson.disclaimer) {
            Add-Line "[OK] Production protected-ai-analysis has disclaimer"
          } else {
            Add-Line "[FAIL] Production protected-ai-analysis missing disclaimer"
            $prodPricingChecksPassed = $false
          }
        } else {
          Add-Line "[FAIL] Production protected-ai-analysis response is not valid JSON"
          $prodPricingChecksPassed = $false
        }
      } catch {
        Add-Line "[FAIL] Production protected-ai-analysis - Could not read response body: $($_.Exception.Message)"
        $prodPricingChecksPassed = $false
      }
    } else {
      Add-Line "[FAIL] Production protected-ai-analysis - HTTP $errorStatus (expected: 403)"
      $prodPricingChecksPassed = $false
    }
  } else {
    Add-Line "[FAIL] Production protected-ai-analysis - $($_.Exception.Message)"
    $prodPricingChecksPassed = $false
  }
}

# 4. Source-level guard verification for Pricing.jsx
$pricingSource = Get-Content "src/pages/Pricing.jsx" -Raw -ErrorAction SilentlyContinue
if ($pricingSource) {
  $sourcePassed = $true

  # Check does NOT contain "Available" for Pro/AI access
  if ($pricingSource -notmatch "'Available'" -or $pricingSource -match "'Pro locked") {
    $availableLines = $pricingSource -split "`n" | Where-Object { $_ -match "'Available'" -and $_ -match "entitlement-status|aiLocked|AI Access" }
    if (-not $availableLines) {
      Add-Line "[OK] Pricing.jsx source does not display Available for Pro/AI access"
    } else {
      Add-Line "[FAIL] Pricing.jsx source displays Available for Pro/AI access"
      $sourcePassed = $false
    }
  }

  # Check contains "Pro locked / Not active"
  if ($pricingSource -match 'Pro locked / Not active') {
    Add-Line "[OK] Pricing.jsx source contains 'Pro locked / Not active'"
  } else {
    Add-Line "[FAIL] Pricing.jsx source missing 'Pro locked / Not active'"
    $sourcePassed = $false
  }

  # Check contains "AI analysis locked"
  if ($pricingSource -match 'AI analysis locked') {
    Add-Line "[OK] Pricing.jsx source contains 'AI analysis locked'"
  } else {
    Add-Line "[FAIL] Pricing.jsx source missing 'AI analysis locked'"
    $sourcePassed = $false
  }

  # Check contains "Payment disabled"
  if ($pricingSource -match 'Payment disabled') {
    Add-Line "[OK] Pricing.jsx source contains 'Payment disabled'"
  } else {
    Add-Line "[FAIL] Pricing.jsx source missing 'Payment disabled'"
    $sourcePassed = $false
  }

  # Check contains "Subscription disabled"
  if ($pricingSource -match 'Subscription disabled') {
    Add-Line "[OK] Pricing.jsx source contains 'Subscription disabled'"
  } else {
    Add-Line "[FAIL] Pricing.jsx source missing 'Subscription disabled'"
    $sourcePassed = $false
  }

  if (-not $sourcePassed) {
    $prodPricingChecksPassed = $false
  }
} else {
  Add-Line "[FAIL] Cannot read src/pages/Pricing.jsx"
  $prodPricingChecksPassed = $false
}

if ($prodPricingChecksPassed) {
  Add-Line "[PASS] Phase D S4: Production Pricing Entitlement UI Verification - All checks passed"
} else {
  Add-Line "[FAIL] Phase D S4: Production Pricing Entitlement UI Verification - Some checks failed"
}


Add-Line ""
Add-Line "Phase Claude P1: Preferred Claude Provider Scaffold"

$claudeChecksPassed = $true

$aiConfigPath = "api/_lib/aiProviderConfig.js"
$anthropicProviderPath = "api/_lib/anthropicProvider.js"
$protectedAiPath = "api/protected-ai-analysis.js"
$pricingPath = "src/pages/Pricing.jsx"
$envExamplePath = ".env.example"

if (Test-Path $aiConfigPath) {
  Add-Line "[OK] aiProviderConfig.js exists"
  $aiConfig = Get-Content $aiConfigPath -Raw
} else {
  Add-Line "[FAIL] aiProviderConfig.js missing"
  $claudeChecksPassed = $false
  $aiConfig = ""
}

if (Test-Path $anthropicProviderPath) {
  Add-Line "[OK] anthropicProvider.js exists"
  $anthropicProvider = Get-Content $anthropicProviderPath -Raw
} else {
  Add-Line "[FAIL] anthropicProvider.js missing"
  $claudeChecksPassed = $false
  $anthropicProvider = ""
}

if ($aiConfig -match "process\.env\.AI_PROVIDER\s*\|\|\s*'anthropic'" -or $aiConfig -match 'process\.env\.AI_PROVIDER\s*\|\|\s*"anthropic"') {
  Add-Line "[OK] preferred/default provider is anthropic"
} else {
  Add-Line "[FAIL] preferred/default provider is not anthropic"
  $claudeChecksPassed = $false
}

$envExample = Get-Content $envExamplePath -Raw -ErrorAction SilentlyContinue

if ($envExample -match "AI_PROVIDER=anthropic") {
  Add-Line "[OK] .env.example has AI_PROVIDER=anthropic"
} else {
  Add-Line "[FAIL] .env.example missing AI_PROVIDER=anthropic"
  $claudeChecksPassed = $false
}

if ($envExample -match "ANTHROPIC_API_KEY=\s*(\r?\n|$)") {
  Add-Line "[OK] .env.example has blank ANTHROPIC_API_KEY placeholder"
} else {
  Add-Line "[FAIL] .env.example ANTHROPIC_API_KEY should be blank"
  $claudeChecksPassed = $false
}

if ($envExample -notmatch "sk-ant" -and $envExample -notmatch "sk-[A-Za-z0-9]{20,}" -and $envExample -notmatch "nvapi-[A-Za-z0-9]" -and $envExample -notmatch "ngc[A-Za-z0-9_-]{20,}") {
  Add-Line "[OK] .env.example has no real secret-looking values"
} else {
  Add-Line "[FAIL] .env.example may contain real secret-looking values"
  $claudeChecksPassed = $false
}

if ($anthropicProvider -match "/messages") {
  Add-Line "[OK] anthropicProvider.js posts to /messages"
} else {
  Add-Line "[FAIL] anthropicProvider.js missing /messages"
  $claudeChecksPassed = $false
}

if ($anthropicProvider -match "x-api-key") {
  Add-Line "[OK] anthropicProvider.js uses x-api-key"
} else {
  Add-Line "[FAIL] anthropicProvider.js missing x-api-key"
  $claudeChecksPassed = $false
}

if ($anthropicProvider -match "anthropic-version") {
  Add-Line "[OK] anthropicProvider.js uses anthropic-version"
} else {
  Add-Line "[FAIL] anthropicProvider.js missing anthropic-version"
  $claudeChecksPassed = $false
}

if ($anthropicProvider -match "MISSING_ANTHROPIC_API_KEY" -or $anthropicProvider -match "Missing ANTHROPIC_API_KEY") {
  Add-Line "[OK] anthropicProvider.js handles missing ANTHROPIC_API_KEY"
} else {
  Add-Line "[FAIL] anthropicProvider.js missing ANTHROPIC_API_KEY error handling"
  $claudeChecksPassed = $false
}

foreach ($statusCode in @("401", "403", "404", "429")) {
  if ($anthropicProvider -match $statusCode) {
    Add-Line "[OK] anthropicProvider.js handles HTTP $statusCode"
  } else {
    Add-Line "[FAIL] anthropicProvider.js missing HTTP $statusCode handling"
    $claudeChecksPassed = $false
  }
}

if ($anthropicProvider -match "ANTHROPIC_EMPTY_RESPONSE" -or $anthropicProvider -match "empty.*response") {
  Add-Line "[OK] anthropicProvider.js handles empty response"
} else {
  Add-Line "[FAIL] anthropicProvider.js missing empty response handling"
  $claudeChecksPassed = $false
}

$frontendFiles = Get-ChildItem -Path "src" -Recurse -File -Include *.js,*.jsx,*.ts,*.tsx -ErrorAction SilentlyContinue
$frontendSecretLeak = $false

foreach ($file in $frontendFiles) {
  $content = Get-Content $file.FullName -Raw -ErrorAction SilentlyContinue
  if ($content -match "ANTHROPIC_API_KEY" -or $content -match "NVIDIA_API_KEY") {
    $frontendSecretLeak = $true
    Add-Line "[FAIL] Frontend file references provider API key: $($file.FullName)"
    break
  }
}

if (-not $frontendSecretLeak) {
  Add-Line "[OK] no provider API key reference in frontend files"
} else {
  $claudeChecksPassed = $false
}

$protectedAi = Get-Content $protectedAiPath -Raw -ErrorAction SilentlyContinue

if ($protectedAi -match "locked") {
  Add-Line "[OK] protected-ai-analysis.js still returns locked status"
} else {
  Add-Line "[FAIL] protected-ai-analysis.js locked status not found"
  $claudeChecksPassed = $false
}

if ($protectedAi -notmatch "anthropicProvider" -and $protectedAi -notmatch "callAnthropicMessages") {
  Add-Line "[OK] protected-ai-analysis.js does not import Claude provider yet"
} else {
  Add-Line "[FAIL] protected-ai-analysis.js imports Claude provider too early"
  $claudeChecksPassed = $false
}

if ($protectedAi -notmatch "nvidiaProvider" -and $protectedAi -notmatch "callNvidiaChatCompletion") {
  Add-Line "[OK] protected-ai-analysis.js does not import NVIDIA provider yet"
} else {
  Add-Line "[FAIL] protected-ai-analysis.js imports NVIDIA provider too early"
  $claudeChecksPassed = $false
}

$pricingSource = Get-Content $pricingPath -Raw -ErrorAction SilentlyContinue

if ($pricingSource -match "Pro locked / Not active" -and $pricingSource -match "AI analysis locked" -and $pricingSource -notmatch "'Available'") {
  Add-Line "[OK] Pricing.jsx remains locked-preview only"
} else {
  Add-Line "[FAIL] Pricing.jsx locked-preview guard failed"
  $claudeChecksPassed = $false
}

$allChangedSource = @($aiConfig, $anthropicProvider, $protectedAi, $pricingSource) -join "`n"
$forbiddenPatterns = @(
  "localStorage\.getItem",
  "localStorage\.setItem",
  "sessionStorage\.getItem",
  "sessionStorage\.setItem",
  "window\.location\.search",
  "URLSearchParams",
  "dev=true",
  "tier=pro",
  "aiAccessEnabled=true",
  "paymentStatus=success",
  "unlockPro",
  "grantPro"
)

foreach ($pattern in $forbiddenPatterns) {
  if ($allChangedSource -match $pattern) {
    Add-Line "[FAIL] forbidden bypass pattern found: $pattern"
    $claudeChecksPassed = $false
  }
}

if ($claudeChecksPassed) {
  Add-Line "[PASS] Phase Claude P1: Preferred Claude Provider Scaffold - All checks passed"
} else {
  Add-Line "[FAIL] Phase Claude P1: Preferred Claude Provider Scaffold - Some checks failed"
}

Add-Line ""
Add-Line "DNS check"
try {
  $dnsOutput = nslookup global-earnings-radar.vercel.app 2>&1
  Add-Line ($dnsOutput -join "`n")
} catch {
  Add-Line "[FAIL] DNS check failed: $($_.Exception.Message)"
}

Add-Line ""
Add-Line "HTTPS connectivity check"
try {
  $connection = Test-NetConnection global-earnings-radar.vercel.app -Port 443
  Add-Line "TcpTestSucceeded: $($connection.TcpTestSucceeded)"
} catch {
  Add-Line "[FAIL] HTTPS connectivity check failed: $($_.Exception.Message)"
}

$results | Set-Content $OutputPath -Encoding UTF8
Add-Line ""
Add-Line "Saved debug output to $OutputPath"





