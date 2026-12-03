export type Chat = { id: string; cli: string; titel: string; status: 'wartet' | 'alt' | 'arbeitet' | 'fertig' | 'still'; hinweis: string; alterMin: number }

declare module 'claude-code' {
  interface PluginState {
    'chat-ampel': { chats: Shaped<Chat[]>; stand: Shaped<string>; adresse: Shaped<string>; offen: Shaped<string[]> }
  }
}
