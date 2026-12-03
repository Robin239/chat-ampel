import { atom, read, update } from 'claude-code'
import type { Register, EngineInterface } from 'claude-code'

import type { Chat } from '../types'

const PANE = 'chat-ampel'
const TITEL = 'Chats'
const chats = atom({ plugin: 'chat-ampel', key: 'chats' } as const, [] as Chat[], { shape: 'chats-1' })
const stand = atom({ plugin: 'chat-ampel', key: 'stand' } as const, '')
const adresse = atom({ plugin: 'chat-ampel', key: 'adresse' } as const, '')
const offen = atom({ plugin: 'chat-ampel', key: 'offen' } as const, [] as string[])

const GRUPPEN: { status: Chat['status']; titel: string; farbe: string; zeichen: string; klappbar?: true }[] = [
  { status: 'wartet', titel: 'Wartet auf dich', farbe: '#f5a524', zeichen: '●' },
  { status: 'arbeitet', titel: 'Arbeitet gerade', farbe: '#3b82f6', zeichen: '◐' },
  { status: 'still', titel: 'Kein Fortschritt', farbe: '#9ca3af', zeichen: '○' },
  { status: 'fertig', titel: 'Fertig', farbe: '#22c55e', zeichen: '✓', klappbar: true },
  { status: 'alt', titel: 'Offen seit über 3 Tagen', farbe: '#b45309', zeichen: '●', klappbar: true },
]

const alter = (min: number) => (min < 1 ? 'gerade eben' : min < 60 ? `vor ${min} min` : min < 1440 ? `vor ${Math.round(min / 60)} h` : `vor ${Math.round(min / 1440)} Tagen`)

let laeuft = false
async function holen($: EngineInterface): Promise<void> {
  if (laeuft) return
  laeuft = true
  try {
    await holenEinmal($)
  } finally {
    laeuft = false
  }
}

async function holenEinmal($: EngineInterface): Promise<void> {
  const r = await $.process.run(['/usr/bin/python3', '-I', `${$.plugin.root}/status.py`], { timeoutMs: 20000 })
  if (r.exitCode !== 0) {
    await update($, stand, () => 'Status nicht lesbar')
    return
  }
  const liste = JSON.parse(r.stdout) as Chat[]
  const eigene = await $.session.id()
  const andere = liste.filter(c => c.cli !== eigene)
  await update($, chats, () => andere)
  const d = new Date(await $.clock.now())
  await update($, stand, () => `Stand ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}:${String(d.getSeconds()).padStart(2, '0')}`)
  const warten = andere.filter(c => c.status === 'wartet').length
  $.ui.status(warten ? `${warten} Chat${warten > 1 ? 's' : ''} wartet auf dich` : undefined)
}

async function browser($: EngineInterface, url: string): Promise<void> {
  const app = `${$.plugin.root}/browser/Browser.app`
  // Beim ersten Mal aus main.swift bauen (braucht die Xcode-Kommandozeilenwerkzeuge)
  if ((await $.process.run(['test', '-x', `${app}/Contents/MacOS/Browser`])).exitCode !== 0) {
    $.ui.toast('Browser wird beim ersten Start gebaut …')
    const b = await $.process.run(['sh', `${$.plugin.root}/browser/bauen.sh`], { timeoutMs: 180000 })
    if (b.exitCode !== 0) {
      $.ui.toast('Browser ließ sich nicht bauen: xcode-select --install ausführen')
      return
    }
  }
  const argv = ['open', '-n', app]
  await $.process.run(url.trim() ? [...argv, '--args', url.trim()] : argv)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'chats', description: 'Leiste mit dem Stand aller Chats öffnen' })
    await $.command.register({ name: 'browser', description: 'Schwebendes Browserfenster öffnen, z. B. /browser example.com' })
    void $.ui.open({ id: PANE, title: TITEL })
    void holen($)
    $.clock.every(15000, () => void holen($))
    return next(e)
  })

  on('command.run', { command: 'chats' }, async $ => {
    await $.ui.open({ id: PANE, title: TITEL })
    void holen($)
    return { text: 'Chat-Leiste geöffnet.' }
  })

  on('command.run', { command: 'browser' }, async ($, e) => {
    await browser($, e.args)
    return { text: 'Browserfenster geöffnet. Ziehen am Titel verschiebt es, an den Rändern änderst du die Größe.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const els = $.ui.resolve(e)
    const { Box, Text, Button } = els
    const Input = 'Input' in els ? els.Input : undefined
    const liste = await read($, chats)
    const url = await read($, adresse)
    const auf = await read($, offen)
    const oeffnen = (id: string) => void $.process.run(['open', `claude://claude.ai/epitaxy/${id}`])

    return (
      <Box flexDirection="column" gap={1}>
        <Box flexDirection="row" justifyContent="space-between">
          <Text dimColor>{(await read($, stand)) || 'Lade …'} · alle 15 s</Text>
          <Button key="neu" plain label="↻ Jetzt" onPress={() => void holen($)} />
        </Box>

        {GRUPPEN.map(g => {
          const drin = liste.filter(c => c.status === g.status)
          if (drin.length === 0 && g.status !== 'wartet') return null
          const zu = g.klappbar === true && !auf.includes(g.status)
          return (
            <Box flexDirection="column">
              {g.klappbar ? (
                <Button
                  key={`g:${g.status}`}
                  plain
                  label={`${zu ? '▸' : '▾'} ${g.titel} (${drin.length})`}
                  onPress={() => void update($, offen, l => (l.includes(g.status) ? l.filter(x => x !== g.status) : [...l, g.status]))}
                />
              ) : (
                <Text bold color={g.farbe}>{`${g.titel} (${drin.length})`}</Text>
              )}
              {g.status === 'wartet' && drin.length === 0 && <Text dimColor>Kein Chat wartet auf dich.</Text>}
              {!zu &&
                drin.map(c => (
                  <Box flexDirection="column" paddingLeft={1}>
                    <Button key={`c:${c.id}`} plain label={`${g.zeichen} ${c.titel}`} color={g.farbe} onPress={() => oeffnen(c.id)} />
                    <Text dimColor wrap="wrap">{c.hinweis ? `${alter(c.alterMin)} · ${c.hinweis}` : alter(c.alterMin)}</Text>
                  </Box>
                ))}
            </Box>
          )
        })}

        <Box flexDirection="column" borderStyle="round" paddingX={1}>
          <Text bold>Browser</Text>
          <Text dimColor>Eigenes Fenster: frei verschieben, Größe am Rand ändern.</Text>
          {Input && (
            <Input
              key="url"
              placeholder="Adresse oder Suchbegriff"
              value={url}
              submitLabel="öffnen"
              onInput={(v: string) => void update($, adresse, () => v)}
              onSubmit={(v: string) => void browser($, v)}
            />
          )}
          <Button key="browser" label="Browser öffnen" onPress={() => void browser($, url)} />
        </Box>
      </Box>
    )
  })
}
