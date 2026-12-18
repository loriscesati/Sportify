import { useCallback, useEffect, useState } from 'react'

/** Flash di conferma (classe `.confirmed` + ✓ sul bottone) dopo un
 *  submit andato a buon fine: il bottone resta "confermato" per
 *  `duration` ms e poi torna normale. */
export function useConfirmFlash(duration = 1000) {
  const [confirmed, setConfirmed] = useState(false)

  useEffect(() => {
    if (!confirmed) return
    const t = setTimeout(() => setConfirmed(false), duration)
    return () => clearTimeout(t)
  }, [confirmed, duration])

  const flash = useCallback(() => setConfirmed(true), [])
  return { confirmed, flash }
}