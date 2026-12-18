import { useEffect, useState } from 'react'

/**
 * Banner "sei offline" (Fase D): compare quando il browser perde la
 * connettività. Le letture degradano alla cache di Firestore (SDK) ma le
 * scritture verso le Netlify Functions non possono partire: il banner lo
 * ricorda e sparisce da solo al ritorno della rete.
 */
export default function OfflineBanner() {
  const [offline, setOffline] = useState(() => navigator.onLine === false)

  useEffect(() => {
    const goOnline = () => setOffline(false)
    const goOffline = () => setOffline(true)
    window.addEventListener('online', goOnline)
    window.addEventListener('offline', goOffline)
    return () => {
      window.removeEventListener('online', goOnline)
      window.removeEventListener('offline', goOffline)
    }
  }, [])

  if (!offline) return null

  return (
    <div className="offline-banner" role="status">
      Sei offline: i dati mostrati potrebbero non essere aggiornati.
    </div>
  )
}