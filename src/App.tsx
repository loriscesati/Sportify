import { BrowserRouter, Navigate, Route, Routes, useLocation } from 'react-router-dom'
import { AuthProvider } from './context/AuthContext'
import { ThemeProvider } from './context/ThemeContext'
import { useAuth } from './context/authContext'
import BottomNav from './components/BottomNav'
import OfflineBanner from './components/OfflineBanner'
import InstallPrompt from './components/InstallPrompt'
import LoginPage from './pages/LoginPage'
import RegisterPage from './pages/RegisterPage'
import HomePage from './pages/HomePage'
import SportsPage from './pages/SportsPage'
import NewMatchPage from './pages/NewMatchPage'
import HistoryPage from './pages/HistoryPage'
import LeaderboardsPage from './pages/LeaderboardsPage'
import BettingPage from './pages/BettingPage'
import MyBetsPage from './pages/MyBetsPage'

function ProtectedRoutes() {
  const { user, loading } = useAuth()
  const location = useLocation()
  const isAuthPage =
    location.pathname === '/login' || location.pathname === '/register'
  const inApp = !!user && !isAuthPage

  if (loading) return <main className="auth-page"><p>Caricamento…</p></main>

  return (
    <div className={inApp ? 'app-shell' : undefined}>
      {inApp && (
        <>
          <OfflineBanner />
          <InstallPrompt />
        </>
      )}
      <Routes>
        <Route path="/login" element={user ? <Navigate to="/" replace /> : <LoginPage />} />
        <Route
          path="/register"
          element={user ? <Navigate to="/" replace /> : <RegisterPage />}
        />
        {user ? (
          <>
            <Route path="/" element={<HomePage />} />
            <Route path="/sport" element={<SportsPage />} />
            <Route path="/nuova-partita" element={<NewMatchPage />} />
            <Route path="/storico" element={<HistoryPage />} />
            <Route path="/classifiche" element={<LeaderboardsPage />} />
            <Route path="/scommesse" element={<BettingPage />} />
            <Route path="/mie-scommesse" element={<MyBetsPage />} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </>
        ) : (
          <Route path="*" element={<Navigate to="/login" replace />} />
        )}
      </Routes>
      {user && !isAuthPage && <BottomNav />}
    </div>
  )
}

export default function App() {
  return (
    <ThemeProvider>
      <AuthProvider>
        <BrowserRouter>
          <ProtectedRoutes />
        </BrowserRouter>
      </AuthProvider>
    </ThemeProvider>
  )
}
