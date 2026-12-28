export type BadgeState = 'idle' | 'connecting' | 'ready' | 'writing';
export interface DeviceOptions {
  /** Local JPEG, PNG, GIF or video bytes as padded Base64, no data URI. */
  imageBase64?: string;
  /** Public campaign identifier. Never pass user information. */
  partner?: string;
}
export declare const Badge: {
  /** Resolves when the native page is launched, not on a transfer. */
  open(options?: DeviceOptions): Promise<void>;
  /** Acquires a single-device session. Call from a user action. */
  connect(addressOrPairingCode: string): Promise<void>;
  /** Resolves after the native transfer completes. */
  send(imageBase64: string): Promise<void>;
  getState(): Promise<BadgeState>;
  disconnect(): Promise<void>;
};

/** Localized labels for the example controls or a custom host UI. */
export declare function badgeLabels(locale?: string): Readonly<Record<
  'device' | 'address' | 'headless' | 'saved' | 'retry' | 'denied' |
  'invalid' | 'noAck' | 'busy' | 'photo' | 'lost', string
>>;
