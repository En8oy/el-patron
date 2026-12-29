import {
  assert,
  assertEquals,
  assertMatch,
  assertNotEquals,
  assertNotInstanceOf,
  assertRejects,
} from "@std/assert";
import {
  accountId,
  calendarId,
  challenge,
  decrypt,
  encrypt,
  hash,
  randomToken,
  sameSecret,
  Unreadable,
} from "./secrets.ts";

const key = btoa("k".repeat(32));

Deno.test("encrypting twice gives different texts, and both open", async () => {
  const first = await encrypt("1//access ñ", key);
  const second = await encrypt("1//access ñ", key);
  assertMatch(first, /^v1\.[\w-]{16}\.[\w-]+$/);
  assertNotEquals(first, second);
  assertEquals(await decrypt(first, key), "1//access ñ");
  assertEquals(await decrypt(second, key), "1//access ñ");
});

Deno.test("a changed text does not open", async () => {
  const sealed = await encrypt("access", key);
  const [version, iv, data] = sealed.split(".");
  const other = (text: string) => (text[0] === "A" ? "B" : "A") + text.slice(1);
  for (
    const changed of [
      `${version}.${iv}.${other(data)}`,
      `${version}.${other(iv)}.${data}`,
      `v2.${iv}.${data}`,
      `${version}.${iv}`,
      `${sealed}.${data}`,
      "",
    ]
  ) {
    await assertRejects(
      () => decrypt(changed, key),
      Unreadable,
      undefined,
      changed,
    );
  }
});

Deno.test("another key does not open it", async () => {
  const sealed = await encrypt("access", key);
  await assertRejects(
    () => decrypt(sealed, btoa("x".repeat(32))),
    Unreadable,
  );
});

Deno.test("a key that is not of 32 bytes is refused", async () => {
  await assertRejects(
    () => encrypt("access", btoa("k".repeat(16))),
    Error,
    "32 bytes",
  );
  // Nothing says that the text is not good.
  const sealed = await encrypt("access", key);
  assertNotInstanceOf(
    await assertRejects(() => decrypt(sealed, "short"), Error, "32 bytes"),
    Unreadable,
  );
});

Deno.test("the hash is SHA-256 in hex", async () => {
  assertEquals(
    await hash("abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  );
});

Deno.test("a random token has 32 bytes and fits in an address", () => {
  assertMatch(randomToken(), /^[\w-]{43}$/);
  assertNotEquals(randomToken(), randomToken());
});

Deno.test("the ids come from Google's, and are always the same", async () => {
  const account = await accountId("1234");
  assertEquals(account, (await hash("google:1234")).slice(0, 32));
  assertEquals(
    await calendarId(account, "ana@example.com"),
    (await hash(`${account}:ana@example.com`)).slice(0, 32),
  );
});

Deno.test("the challenge is the one of the example of PKCE", async () => {
  // RFC 7636, appendix B.
  assertEquals(
    await challenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
    "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
  );
});

Deno.test("two secrets are the same only if they are equal", async () => {
  assert(await sameSecret("a secret", "a secret"));
  for (const other of ["", "a secre", "a secret ", "b secret", "a secreT"]) {
    assert(!await sameSecret("a secret", other), other);
  }
});
