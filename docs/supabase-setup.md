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

The publishing status begins as **Testing**. That is enough to sign in, and you
need no test users: signing in asks Google only for the name and the email
address, and for those Testing does not limit who can do it, shows no warning,
and does not end the permission after seven days
([Google's help](https://support.google.com/cloud/answer/15549945)).

For the calendars it is not enough: in Testing, only test users could connect
one, and Google would end each connection after 7 days. Step 9 changes the
status to **In production**.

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

## 9. Set up the calendars

People connect their Google calendars, and the function `calendar` of the server
reads them. It needs steps 1 to 4 and 7. Do these in order: the last one starts
the task of the database, and everything has to be ready by then.

### Let the app ask for calendars

1. Open
   <https://console.cloud.google.com/apis/library/calendar-json.googleapis.com>.
2. At the top of the page, check that `El Patron` is the chosen project.
3. Click **Enable**.
4. Open <https://console.cloud.google.com/auth/clients>.
5. Click **Create client**.
6. In **Application type**, choose **Web application**.
7. In **Name**, type `Calendars`. It is a second client: the one of step 3 stays
   as it is, for signing in.
8. Leave **Authorized JavaScript origins** empty.
9. Under **Authorized redirect URIs**, click **Add URI**.
10. Paste this, with your project ref:

    ```
    https://<project ref>.supabase.co/functions/v1/calendar/return
    ```

11. Click **Create**.
12. Copy the **Client ID** and the **Client secret** to your password manager,
    now: Google shows the secret in full only this once.
13. Open <https://console.cloud.google.com/auth/audience>.
14. Under **Publishing status**, click **Publish app**, and confirm. The status is
    now **In production**.

Do not ask Google to verify the app yet. Until it is verified
([Google's help](https://support.google.com/cloud/answer/15549945)):

- Whoever connects a calendar first sees a warning that Google has not verified
  the app. To go on, they open **Advanced** and choose to go to El Patrón.
- Only 100 people can accept after that warning, in the whole life of the
  project. The count cannot be reset or raised, so do not spend it on trials.
- Signing in stays as before, without a warning.

### Make the two keys

1. Run this, which needs OpenSSL. It is the access key, which encrypts the access
   to Google that the server keeps:

   ```sh
   openssl rand -base64 32
   ```

2. Save what it writes in your password manager, as `CALENDAR_ACCESS_KEY`. If you
   lose it or change it, everyone is disconnected and has to connect their
   calendars again.
3. Run the same command again. This one is the key with which the database calls
   the function.
4. Save it as `CALENDAR_TICK_KEY`.

### Apply the migrations

They go before the app that uses them, and an older app keeps working. Run this
from the root of the repository, connected to your project as in step 7.

1. Look at what would change, without changing anything:

   ```sh
   npx supabase@3.7.0 db push --remote --dry-run
   ```

   The calendars are these three. If step 7 already applied them, the list does not
   have them.

   ```
   20261229000005_calendar_tables.sql
   20261229000006_calendar_server.sql
   20261229000007_calendar_accounts.sql
   ```

2. If the list is what you expect, apply it:

   ```sh
   npx supabase@3.7.0 db push --remote
   ```

### Give the function its secrets

Paste them in the dashboard, and not in a command, which the history of the shell
would keep.

1. Open `https://supabase.com/dashboard/project/<project ref>/functions/secrets`.
2. Under **Add or replace secrets**, fill in **Name** and **Value** for each of
   these four. **Add another** gives the next row.

   | Name | Value |
   |---|---|
   | `GOOGLE_CLIENT_ID` | The client ID of the client `Calendars` |
   | `GOOGLE_CLIENT_SECRET` | Its client secret |
   | `CALENDAR_ACCESS_KEY` | The first key |
   | `CALENDAR_TICK_KEY` | The second key |

3. Click **Bulk save**.

Do not add `GOOGLE_HOSTS` nor `CALENDAR_PUBLIC_URL`: they are for a local server,
and with either of them the function does not start here.

### Deploy the function

From the root of the repository:

```sh
npx supabase@3.7.0 functions deploy calendar
```

It goes to the connected project. If Docker is not running, add `--use-api`. The
function takes calls without a session, as `supabase/config.jsonc` says: Google and
the database have none, and the function checks by itself who calls.

### Check it before anything calls it

1. Without parameters, the address to which Google returns answers `400`:

   ```sh
   curl -i https://<project ref>.supabase.co/functions/v1/calendar/return
   ```

2. Without its key, the task is refused with `401` and `no_key`:

   ```sh
   curl -i -X POST https://<project ref>.supabase.co/functions/v1/calendar/tick
   ```

3. With its key it answers `200`. This command waits for you to write the header,
   so that the key is not in the history:

   ```sh
   curl -i -X POST -H @- https://<project ref>.supabase.co/functions/v1/calendar/tick
   ```

   Type `x-calendar-key: `, paste `CALENDAR_TICK_KEY`, press Enter, and then
   Ctrl+D.

If one answers `500` or `503`, the function did not start: its logs, below, say
which secret is missing or wrong.

### Start the task

The database calls the function every 5 minutes, once the Vault has where and with
what key.

1. Open
   `https://supabase.com/dashboard/project/<project ref>/integrations/vault/secrets`.
   If it asks to install or enable the Vault, do it.
2. Click **Add new secret**.
3. In **Name**, type `calendar_key`.
4. In **Secret value**, paste `CALENDAR_TICK_KEY`, without a line break at the end.
5. Click **Add secret**.
6. Click **Add new secret** again.
7. In **Name**, type `calendar_url`.
8. In **Secret value**, paste this, with your project ref and without a line break:

   ```
   https://<project ref>.supabase.co/functions/v1/calendar/tick
   ```

9. Click **Add secret**.

### See that it works

Wait 5 minutes.

1. Open
   `https://supabase.com/dashboard/project/<project ref>/integrations/cron/jobs`.
   It has two jobs, `calendar`, which calls the function, and `calendar-clean`,
   which removes what is old. Click one to see its runs, of the last 7 days. A run
   of `calendar` that succeeded only says that the call was sent.
2. To see what the function answered, open
   `https://supabase.com/dashboard/project/<project ref>/sql/new` and run:

   ```sql
   select created, status_code, error_msg
   from net._http_response
   order by created desc
   limit 5;
   ```

   There is one row every 5 minutes, with `200`. Supabase keeps them for 6 hours.
   `401` means that `calendar_key` is not the same as `CALENDAR_TICK_KEY`. No rows
   mean that one of the two secrets of the Vault is missing or has another name.
3. In `https://supabase.com/dashboard/project/<project ref>/functions`, open
   `calendar` and then **Logs**. What fails is there, without names or addresses.

### Stop the task

1. Open
   `https://supabase.com/dashboard/project/<project ref>/integrations/vault/secrets`.
2. In the menu of `calendar_url`, choose **Delete**.
3. Click **Confirm**.

The database then calls nobody, and nothing is lost: add the secret again to go
on. The function is still there, so the notices of Google still bring changes, and
people can still connect.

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
