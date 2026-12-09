// Erstatter @vercel/functions hos romverten: arbeid som skal gå ferdig etter at svaret er sendt (etterpaa() i src/lib).
import { AsyncLocalStorage } from 'node:async_hooks';
export const denne = new AsyncLocalStorage<ExecutionContext>();
export function waitUntil(p: Promise<unknown>) { const c = denne.getStore(); if (c) c.waitUntil(p); }
