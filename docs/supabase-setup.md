# Setting up the hosted project

The app needs a Supabase project on the internet, with Google to sign in and
emails that carry a code. These steps are done once, by whoever owns the
project. Everything else is in the repository, under `supabase/`, and needs no
setup on your PC beyond the one of [CONTRIBUTING.md](../CONTRIBUTING.md).

In what follows, `<project ref>` is the identifier of your project: the part
that comes after `/project/` in the address of its dashboard,
`https://supabase.com/dashboard/project/<project ref>`. The address of the
project itself is `https://<project ref>.supabase.co`.

The dashboards of Google and Supabase change their menus now and then. The
links go to the page of each step.

## Before you start: the emails

Signing up and recovering a password send a code by email. Supabase has its own
email service only for trying things out:

- It sends only to the addresses of the members of your Supabase organization.
  Anyone else gets an error.
- It sends 2 emails an hour.
- On the Free plan, a project created on or after June 3, 2026 cannot change
  its email templates while it uses that service. Without the templates of step
  6 the email has no code, so nobody can create an account with email.

So set up your own email service, step 5. Until then only signing in with
Google works, once you do steps 1 to 4 and 7.

That is why the app, as built by default, does not offer **Create an account**
nor **Forgot your password?**: it offers Google, and signing in with the email
and password of an account that already exists. After steps 5 and 6, turn them
on by building the app with `--dart-define=EMAIL_CODES=true`, as in step 8.
([Custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp),
[email templates](https://supabase.com/docs/guides/auth/auth-email-templates))

## 1. Create a project in Google Cloud

Google Cloud is where Google learns about the app.

1. Open <https://console.cloud.google.com/>.
2. Sign in with your Google account.
3. Accept the terms, if it asks.
4. Open <https://console.cloud.google.com/projectcreate>.
5. In **Project name**, type `El Patron`.
6. Click **Create**.
7. Wait until it finishes.
8. At the top of the page, check that `El Patron` is the chosen project. The
   next steps apply to the chosen one. If it is another, click its name and
   choose `El Patron`.

## 2. Say who the app is and who can use it

1. Open <https://console.cloud.google.com/auth/overview>.
2. Click **Get started**.
3. Under **App Information**, type `El Patrón` in **App name**.
4. Choose your email in **User support email**.
5. Click **Next**.
6. Under **Audience**, choose **External**.
7. Click **Next**.
8. Under **Contact Information**, type your email.
9. Click **Next**.
10. Accept the Google API Services User Data Policy.
11. Click **Continue**.
12. Click **Create**.

Leave the publishing status in **Testing**, and add no test users. The app asks
Google only for the name and the email address, and for those Testing does not
limit who can sign in: nobody has to be in the list, nobody sees a warning, and
the permission does not expire after seven days
([Google's help](https://support.google.com/cloud/answer/15549945)). If the app
ever asks for more, the limits of Testing apply.

## 3. Create the Google client

The client is the pair of an identifier and a secret with which Supabase talks
to Google.

1. Open <https://console.cloud.google.com/auth/clients>.
2. Click **Create client**.
3. In **Application type**, choose **Web application**. It is a web client even
   though the app is not a website: it is Supabase that talks to Google.
4. In **Name**, type `Supabase`.
5. Leave **Authorized JavaScript origins** empty.
6. Under **Authorized redirect URIs**, click **Add URI**.
7. Paste this, with your project ref:

   ```
   https://<project ref>.supabase.co/auth/v1/callback
   ```

8. Click **Create**.
9. Copy the **Client ID** to a safe place, such as your password manager.
10. Copy the **Client secret** there too, now: Google shows it in full only this
    once. If you lose it, you have to make another.

The secret never goes into the repository, nor into the app.

## 4. Set up sign-in in Supabase

### Google

1. Open
   `https://supabase.com/dashboard/project/<project ref>/auth/providers?provider=Google`.
2. Turn on the Google provider.
3. Paste the client ID in **Client IDs**.
4. Paste the client secret in the field for the secret.
5. Check that the callback address that the page shows is the one you gave to
   Google in step 3.
6. Click **Save**.

### Email and passwords

1. Open `https://supabase.com/dashboard/project/<project ref>/auth/providers`.
2. Check that new users can sign up.
3. Check that **Confirm email** is on.
4. Click **Save**.
5. Open the **Email** provider on the same page.
6. Set the minimum password length to `8`. The app accepts 8 to 72 characters.
7. Set the length of the email code to `6`.
8. Set the expiration of the code to `3600` seconds. The emails say that it works
   for one hour.
9. Click **Save**.

### Return addresses

After Google, Supabase sends the person back to the app, and only to an address
in this list.

1. Open
   `https://supabase.com/dashboard/project/<project ref>/auth/url-configuration`.
2. In **Site URL**, type `http://localhost:47821/sign-in`. The app has no
   website: this is where it waits on a PC.
3. Click **Save**.
4. Under **Redirect URLs**, add these four, exactly as written:

   ```
   http://localhost:47821/sign-in?state=*
   http://localhost:47822/sign-in?state=*
   http://localhost:47823/sign-in?state=*
   dev.elpatron.app://sign-in?state=*
   ```

5. Save the list.

The first three are for Windows and Linux, which use the first of those ports
that is free. The last one is for Android.

## 5. Set up your own email service

You need an account in a service that sends email over SMTP.
[Supabase lists some](https://supabase.com/docs/guides/auth/auth-smtp). Each one
has its own conditions, prices and limits, and usually asks you to prove that
the sending address is yours.

1. In that service, create the SMTP credentials.
2. Note the host, the port, the user, the password and the address that the
   emails will come from.
3. Open `https://supabase.com/dashboard/project/<project ref>/auth/smtp`.
4. Turn on custom SMTP.
5. Fill in the sender address, the sender name (`El Patrón`), the host, the
   port, the user and the password.
6. Click **Save**.

Supabase then limits the project to 30 emails an hour. You can change that in
`https://supabase.com/dashboard/project/<project ref>/auth/rate-limits`.

## 6. Make the emails show the code

Two templates change. The app asks for the code, so the email must show
`{{ .Token }}` instead of a link.

1. Open `https://supabase.com/dashboard/project/<project ref>/auth/templates`.
2. Open **Confirm sign up**.
3. In **Subject**, paste:

   ```
   Your El Patrón code · Tu código de El Patrón
   ```

4. In the source of the body, delete what is there and paste the whole content of
   [`supabase/templates/confirmation.html`](../supabase/templates/confirmation.html).
5. Click **Save**.
6. Go back to the list of templates.
7. Open **Reset password**.
8. In **Subject**, paste:

   ```
   Your code for a new password · Tu código para una contraseña nueva
   ```

9. In the body, delete what is there and paste the whole content of
   [`supabase/templates/recovery.html`](../supabase/templates/recovery.html).
10. Click **Save**.

Now the app can create accounts and recover passwords with email. Those buttons
appear only in a build with `--dart-define=EMAIL_CODES=true`: add it to every
`flutter run` and `flutter build` from now on. A local server, which shows its
emails at <http://127.0.0.1:54324>, needs it too to create accounts with email.

## 7. Create the tables

This applies the migrations of `supabase/migrations` to the hosted project. It
needs Node.js. Run it from the root of the repository.

1. Sign in to the Supabase CLI. The command opens the browser.

   ```sh
   npx supabase@3.7.0 login
   ```

2. Connect this folder to your project. If it asks for the database password,
   it is the one chosen when the project was created.

   ```sh
   npx supabase@3.7.0 link --project-ref <project ref>
   ```

3. Look at what would change, without changing anything. On a new project it
   lists every file of `supabase/migrations`.

   ```sh
   npx supabase@3.7.0 db push --remote --dry-run
   ```

4. If the list is what you expect, apply it:

   ```sh
   npx supabase@3.7.0 db push --remote
   ```

Keep `--remote`: without it, `db push` works on the local database.

`db push` sends only the migrations. The settings of `supabase/config.jsonc` are
for the local Supabase, which is why steps 4 to 6 are done by hand.

## 8. Try it

The app takes the address and the publishable key of the project when it is
built. Copy the key, which begins with `sb_publishable_`, from
`https://supabase.com/dashboard/project/<project ref>/settings/api-keys`. It is
public by design. Never use the secret key in the app.

From the `app` folder:

```sh
flutter run -d linux --dart-define=SUPABASE_URL=https://<project ref>.supabase.co --dart-define=SUPABASE_KEY=<publishable key> --dart-define=EMAIL_CODES=true
```

Leave out `EMAIL_CODES=true` until steps 5 and 6 are done. Then check that you
can create an account with an email and its code, sign in with Google, and
recover a password. Without it, check Google and signing in with an account
that exists.

## What the security advisor says

The advisor of the dashboard
(`https://supabase.com/dashboard/project/<project ref>/advisors/security`) warns
that signed-in users can execute `public.push_changes` and
`public.delete_account`, functions that run with the rights of their owner
(`security definer`). That is intended: they are the only way to write, each
takes the person from `auth.uid()` and never from the request, and `anon` cannot
execute them (`supabase/tests/push.test.sql` checks it). Do not "fix" the warning
by revoking them from `authenticated`: the app could no longer sync nor delete
accounts.

Deleting the account needs only a valid session, as the app asks for nothing
else: whoever has the access token of a person can delete their account until
the token expires, within 1 hour. The app keeps the session in its private
folder, like the data.
