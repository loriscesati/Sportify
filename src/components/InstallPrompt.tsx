import { useEffect, useState } from 'react'

/** Evento `beforeinstallprompt` (tipo non standard, solo browser Chromium). */
interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>
  userChoice: Promise<{ outcome: 'accepted' | 'dismissed' }>
}

const DISMISS_KEY = 'sportify:install-dismissed'

function isIOS(): boolean {
  const ua = navigator.userAgent
  const iOS = /iphone|ipad|ipod/i.test(ua)
  // iPadOS 13+ si presenta come Macintosh con multitouch disponibile.
  const iPadOS = ua.includes('Macintosh') && navigator.maxTouchPoints > 1
  return iOS || iPadOS
}

function isStandalone(): boolean {
  return (
    window.matchMedia('(display-mode: standalone)').matches ||
    (navigator as Navigator & { standalone?: boolean }).standalone === true
  )
}

/**
 * Prompt di installazione (Fase D).
 * - Browser Chromium: intercetta `beforeinstallprompt` (la prompt nativa
 *   richiede un gesto dell'utente, quindi l'evento va salvato e attivato
 *   al click sul bottone) e mostra un banner con "Installa".
 * - iOS Safari: non supporta `beforeinstallprompt`; mostra le istruzioni
 *   manuali "Condividi → Aggiungi a Home".
 * La chiusura (×) viene ricordata in localStorage; se l'app è già in
 * esecuzione standalone il banner non compare.
 */
export default function InstallPrompt() {
  const [deferred, setDeferred] = useState<BeforeInstallPromptEvent | null>(null)
  const [dismissed, setDismissed] = useState(() => localStorage.getItem(DISMISS_KEY) === '1')
  const [installed, setInstalled] = useState(isStandalone)

  useEffect(() => {
    const onPrompt = (e: Event) => {
      e.preventDefault()
      setDeferred(e as BeforeInstallPromptEvent)
    }
    const onInstalled = () => {
      setInstalled(true)
      setDeferred(null)
    }
    window.addEventListener('beforeinstallprompt', onPrompt)
    window.addEventListener('appinstalled', onInstalled)
    return () => {
      window.removeEventListener('beforeinstallprompt', onPrompt)
      window.removeEventListener('appinstalled', onInstalled)
    }
  }, [])

  if (dismissed || installed) return null
  // iOS senza evento e Chromium senza `beforeinstallprompt` (già proposée o
  // requisiti non soddisfatti): nessun banner finché non arriva l'evento.
  if (!deferred && !isIOS()) return null

  function dismiss() {
    localStorage.setItem(DISMISS_KEY, '1')
    setDismissed(true)
  }

  async function install() {
    if (!deferred) return
    await deferred.prompt()
    const { outcome } = await deferred.userChoice
    if (outcome === 'accepted') setInstalled(true)
    setDeferred(null)
  }

  return (
    <div className="install-prompt" role="status">
      {deferred ? (
        <>
          <p>Installa Sportify sul tuo dispositivo per usarlo offline.</p>
          <div className="install-actions">
            <button type="button" className="btn primary" onClick={install}>
              Installa
            </button>
            <button type="button" className="btn" onClick={dismiss}>
              Non ora
            </button>
          </div>
        </>
      ) : (
        <>
          <p>
            Per installare Sportify: tocca <strong>Condividi</strong> e poi{' '}
            <strong>“Aggiungi a Home”</strong>.
          </p>
          <button type="button" className="btn" onClick={dismiss}>
            Chiudi
          </button>
        </>
      )}
    </div>
  )
}