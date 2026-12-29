/** The encrypted text was touched, or another key encrypted it. */
export class Unreadable extends Error {
  override name = "Unreadable";
}

/** Encrypts with AES-256-GCM and a new IV: "v1.<iv>.<data>". The key has 32 bytes in base64. */
export async function encrypt(text: string, key: string): Promise<string> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const data = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv },
    await aesKey(key),
    new TextEncoder().encode(text),
  );
  return `v1.${toBase64Url(iv)}.${toBase64Url(new Uint8Array(data))}`;
}

/** Opens what `encrypt` gave, or throws `Unreadable`. */
export async function decrypt(sealed: string, key: string): Promise<string> {
  const [version, iv, data, ...rest] = sealed.split(".");
  if (version !== "v1" || !iv || !data || rest.length > 0) {
    throw new Unreadable("The encrypted text has another shape");
  }
  // Out of the try: a key that is not one says nothing of the text.
  const opener = await aesKey(key);
  try {
    const text = await crypto.subtle.decrypt(
      { name: "AES-GCM", iv: fromBase64Url(iv) },
      opener,
      fromBase64Url(data),
    );
    return new TextDecoder().decode(text);
  } catch {
    throw new Unreadable("The key does not open the encrypted text");
  }
}

/** SHA-256, in hex. */
export async function hash(text: string): Promise<string> {
  const bytes = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(text),
  );
  return Array.from(
    new Uint8Array(bytes),
    (byte) => byte.toString(16).padStart(2, "0"),
  ).join("");
}

/** Whether two texts are the same, in a time that does not say how much they look alike. */
export async function sameSecret(one: string, other: string): Promise<boolean> {
  // The hashes always have the same length.
  const [a, b] = await Promise.all([hash(one), hash(other)]);
  let different = 0;
  for (let i = 0; i < a.length; i++) {
    different |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return different === 0;
}

/** The PKCE challenge of a verifier, S256. */
export async function challenge(verifier: string): Promise<string> {
  const bytes = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(verifier),
  );
  return toBase64Url(new Uint8Array(bytes));
}

/** 32 random bytes, in base64url. */
export function randomToken(): string {
  return toBase64Url(crypto.getRandomValues(new Uint8Array(32)));
}

/** The id of a connected account, always the same for the same Google account. */
export async function accountId(sub: string): Promise<string> {
  return (await hash(`google:${sub}`)).slice(0, 32);
}

/** The id of a calendar, always the same for the same calendar of an account. */
export async function calendarId(
  account: string,
  googleId: string,
): Promise<string> {
  return (await hash(`${account}:${googleId}`)).slice(0, 32);
}

export function fromBase64Url(text: string): Uint8Array<ArrayBuffer> {
  const binary = atob(text.replaceAll("-", "+").replaceAll("_", "/"));
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}

function toBase64Url(bytes: Uint8Array): string {
  return btoa(String.fromCharCode(...bytes))
    .replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
}

/** Whether a text is 32 bytes in base64. */
export function isKey(text: string): boolean {
  try {
    return fromBase64Url(text).length === 32;
  } catch {
    return false;
  }
}

async function aesKey(key: string): Promise<CryptoKey> {
  // Web Crypto would also take a shorter key, for a weaker encryption.
  if (!isKey(key)) throw new Error("The key must have 32 bytes");
  return await crypto.subtle.importKey(
    "raw",
    fromBase64Url(key),
    "AES-GCM",
    false,
    [
      "encrypt",
      "decrypt",
    ],
  );
}
