import { invoke } from '@tauri-apps/api/core';
import { listen, UnlistenFn } from '@tauri-apps/api/event';
import {
  ActionResult,
  HostEvent,
  InteractiveRect,
  ShellBridge,
  ShellTelemetry,
} from './shellBridge';

interface TauriToastPayload {
  id?: string;
  kicker: string;
  title: string;
  detail: string;
  tone?: 'brass' | 'crimson' | 'parchment';
}

/**
 * Production Tauri v2 host bridge for Windows 11.
 * Streams real sysinfo + Win32 power telemetry, forwards interactive hitbox rects
 * for 30ms click-through evaluation, and listens to global hotkeys & tray events.
 */
export class TauriShellBridge implements ShellBridge {
  private listeners = new Set<(event: HostEvent) => void>();
  private unlistenFns: UnlistenFn[] = [];
  private disposed = false;
  private lastRectSignature = '';
  private eventsBound = false;

  constructor() {
    this.bindTauriEvents();
  }

  private emit(event: HostEvent): void {
    this.listeners.forEach((fn) => fn(event));
  }

  private async bindTauriEvents(): Promise<void> {
    if (this.eventsBound || this.disposed) return;
    this.eventsBound = true;

    const registrations: Array<[string, (payload: unknown) => void]> = [
      [
        'frontier:telemetry',
        (payload) => {
          if (payload && typeof payload === 'object') {
            this.emit({ type: 'telemetry', telemetry: payload as ShellTelemetry });
          }
        },
      ],
      [
        'frontier:toast',
        (payload) => {
          if (payload && typeof payload === 'object') {
            const p = payload as TauriToastPayload;
            this.emit({
              type: 'toast',
              id: p.id ?? `tauri-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
              kicker: p.kicker,
              title: p.title,
              detail: p.detail,
              tone: p.tone ?? 'brass',
            });
          }
        },
      ],
      ['frontier:toggle-wheel', () => this.emit({ type: 'toggleWheel' })],
      ['frontier:toggle-dead-eye', () => this.emit({ type: 'toggleDeadEye' })],
      ['frontier:toggle-ledger', () => this.emit({ type: 'toggleLedger' })],
      ['frontier:toggle-hud', () => this.emit({ type: 'toggleHudVisibility' })],
      ['frontier:toggle-mute', () => this.emit({ type: 'toggleMute' })],
      ['frontier:toggle-camp', () => this.emit({ type: 'toggleCamp' })],
      [
        'frontier:ambience-duck',
        (payload) => this.emit({ type: 'ambienceDuck', ducked: Boolean(payload) }),
      ],
    ];

    for (const [eventName, handler] of registrations) {
      if (this.disposed) break;
      try {
        const unlisten = await listen(eventName, (event) => handler(event.payload));
        if (this.disposed) {
          unlisten();
        } else {
          this.unlistenFns.push(unlisten);
        }
      } catch {
        // Ignore individual listener errors when running outside full Tauri capability scope
      }
    }
  }

  public async getTelemetry(): Promise<ShellTelemetry> {
    return invoke<ShellTelemetry>('get_telemetry');
  }

  public async executeAction(
    actionId: string,
    payload?: Record<string, unknown>,
  ): Promise<ActionResult> {
    try {
      const result = await invoke<ActionResult>('execute_action', {
        actionId,
        payload: payload ?? null,
      });

      this.emit({
        type: 'toast',
        id: `act-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        kicker: result.ok ? 'FRONTIER ACTION' : 'ACTION FAILED',
        title: String(payload?.label ?? actionId),
        detail: result.message,
        tone: result.ok ? (actionId === 'system:kill-switch' ? 'crimson' : 'brass') : 'crimson',
      });

      return result;
    } catch (err) {
      const message = err instanceof Error ? err.message : String(err);
      this.emit({
        type: 'toast',
        id: `act-err-${Date.now()}`,
        kicker: 'ACTION FAILED',
        title: String(payload?.label ?? actionId),
        detail: message,
        tone: 'crimson',
      });
      return { ok: false, actionId, message };
    }
  }

  public async setFocusAssist(enabled: boolean): Promise<void> {
    await invoke<void>('set_focus_assist', { enabled });
    this.emit({ type: 'focusAssistChanged', enabled });
  }

  public async setFoleyMuted(muted: boolean): Promise<void> {
    await invoke('set_foley_muted', { muted }).catch(() => {});
  }

  public async setFoleyVolume(volume: number): Promise<void> {
    await invoke('set_foley_volume', { volume }).catch(() => {});
  }

  public reportInteractiveRects(rects: InteractiveRect[]): void {
    const signature = rects
      .map((r) => `${r.id}:${r.x},${r.y},${r.width},${r.height}`)
      .join('|');
    if (signature === this.lastRectSignature) {
      return;
    }
    this.lastRectSignature = signature;
    invoke<void>('report_interactive_rects', { rects }).catch(() => {});
  }

  public onHostEvent(listener: (event: HostEvent) => void): () => void {
    this.listeners.add(listener);
    return () => {
      this.listeners.delete(listener);
    };
  }

  public dispose(): void {
    this.disposed = true;
    while (this.unlistenFns.length > 0) {
      const unlisten = this.unlistenFns.pop();
      try {
        unlisten?.();
      } catch {
        // Ignore unlisten failure during teardown
      }
    }
    this.listeners.clear();
  }
}
