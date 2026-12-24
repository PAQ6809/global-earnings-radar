import React, { useState, useEffect, useCallback, lazy, Suspense } from 'react'
import { Routes, Route, Link } from 'react-router-dom'
import { DarkModeProvider } from './context/DarkModeContext'
import { AuthProvider } from './context/AuthContext'
import Landing from './pages/Landing'
import Footer from './components/Footer'
import Disclaimer from './components/Disclaimer'
import DarkModeToggle from './components/DarkModeToggle'
import Search from './components/Search'

// 非首頁路由改為按需載入，縮小首頁 JS（code splitting）
const Company = lazy(() => import('./pages/Company'))
const Sector = lazy(() => import('./pages/Sector'))
const Glossary = lazy(() => import('./pages/Glossary'))
const Research = lazy(() => import('./pages/Research'))
const Compare = lazy(() => import('./pages/Compare'))
const Watchlist = lazy(() => import('./pages/Watchlist'))
const Market = lazy(() => import('./pages/Market'))
const Pricing = lazy(() => import('./pages/Pricing'))
const PaymentSuccess = lazy(() => import('./pages/PaymentSuccess'))
const PaymentCancel = lazy(() => import('./pages/PaymentCancel'))
const Waitlist = lazy(() => import('./pages/Waitlist'))
const Privacy = lazy(() => import('./pages/Privacy'))
const Terms = lazy(() => import('./pages/Terms'))
const SiteDisclaimer = lazy(() => import('./pages/SiteDisclaimer'))
const NotFound = lazy(() => import('./pages/NotFound'))

// Liquid Gradient Background Component
function GradientBackground() {
  const handleMouseMove = useCallback((e) => {
    const x = (e.clientX / window.innerWidth) * 100
    const y = (e.clientY / window.innerHeight) * 100
    document.documentElement.style.setProperty('--mouse-x', `${x}%`)
    document.documentElement.style.setProperty('--mouse-y', `${y}%`)
  }, [])

  useEffect(() => {
    // Check for reduced motion preference
    const prefersReducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches
    if (prefersReducedMotion) return

    window.addEventListener('mousemove', handleMouseMove)
    return () => window.removeEventListener('mousemove', handleMouseMove)
  }, [handleMouseMove])

  return (
    <div className="gradient-background" aria-hidden="true">
      <div className="mouse-glow" />
    </div>
  )
}

function Navbar() {
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false)

  const handleNavClick = () => {
    setMobileMenuOpen(false)
  }

  return (
    <nav className="navbar">
      <div className="nav-container">
        <Link to="/" className="nav-logo" onClick={handleNavClick}>
          <span className="logo-text">Global Earnings Radar</span>
        </Link>
        <div className="nav-center">
          <div className="nav-links">
            <Link to="/" onClick={handleNavClick}>Home</Link>
            <Link to="/research" onClick={handleNavClick}>Research</Link>
            <Link to="/compare" onClick={handleNavClick}>Compare</Link>
            <Link to="/watchlist" onClick={handleNavClick}>Watchlist</Link>
            <Link to="/market" onClick={handleNavClick}>Market</Link>
            <Link to="/pricing" onClick={handleNavClick}>Pricing</Link>
            <Link to="/waitlist" onClick={handleNavClick}>Waitlist</Link>
          </div>
        </div>
        <div className="nav-actions">
          <div className="search-controls">
            <Search />
            <DarkModeToggle />
          </div>
        </div>
        <button
          className="nav-mobile-toggle"
          aria-label="Toggle menu"
          aria-expanded={mobileMenuOpen}
          onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
        >
          {mobileMenuOpen ? '×' : '≡'}
        </button>
        <div className={`nav-links-wrapper${mobileMenuOpen ? ' open' : ''}`}>
          <div className="nav-links">
            <Link to="/" onClick={handleNavClick}>Home</Link>
            <Link to="/research" onClick={handleNavClick}>Research</Link>
            <Link to="/compare" onClick={handleNavClick}>Compare</Link>
            <Link to="/watchlist" onClick={handleNavClick}>Watchlist</Link>
            <Link to="/market" onClick={handleNavClick}>Market</Link>
            <Link to="/pricing" onClick={handleNavClick}>Pricing</Link>
            <Link to="/waitlist" onClick={handleNavClick}>Waitlist</Link>
          </div>
        </div>
      </div>
    </nav>
  )
}

function AppContent() {
  return (
    <div className="app">
      <GradientBackground />
      <Navbar />

      <main className="main-content">
        <Suspense fallback={<div className="route-loading" role="status" aria-live="polite">Loading…</div>}>
        <Routes>
          <Route path="/" element={<Landing />} />
          <Route path="/company/:ticker" element={<Company />} />
          <Route path="/sector/:sector" element={<Sector />} />
          <Route path="/glossary" element={<Glossary />} />
          <Route path="/research" element={<Research />} />
          <Route path="/compare" element={<Compare />} />
          <Route path="/watchlist" element={<Watchlist />} />
          <Route path="/market" element={<Market />} />
          <Route path="/pricing" element={<Pricing />} />
          <Route path="/payment-success" element={<PaymentSuccess />} />
          <Route path="/payment-cancel" element={<PaymentCancel />} />
          <Route path="/waitlist" element={<Waitlist />} />
          <Route path="/privacy" element={<Privacy />} />
          <Route path="/terms" element={<Terms />} />
          <Route path="/disclaimer" element={<SiteDisclaimer />} />
          <Route path="*" element={<NotFound />} />
        </Routes>
        </Suspense>
      </main>

      <Disclaimer />
      <Footer />
    </div>
  )
}

export default function App() {
  return (
    <DarkModeProvider>
      <AuthProvider>
        <AppContent />
      </AuthProvider>
    </DarkModeProvider>
  )
}