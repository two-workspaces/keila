# Deploy and Host Keila on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/deploy/keila-server?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=keila)

[Keila](https://github.com/pentacent/keila) is an open-source newsletter tool and Mailchimp alternative: contact lists with custom fields and segments, sign-up forms with double opt-in, a block, Markdown or MJML campaign editor, scheduled sending, open and click tracking, and an API. This template runs the official image, pinned to a release, on its own Postgres, and creates your admin account on the first boot.

## About Hosting Keila

- **Yours from the first second.** The admin account is created from `KEILA_USER` and the generated `KEILA_PASSWORD` on the first boot, and sign-up is closed: only you, and the users you add under Admin, can sign in.
- **Two services.** Keila (the web app and its background sending queue) and Postgres, which holds contacts, campaigns and the queue. Images you upload into campaigns and forms sit on a volume, so everything survives redeploys and upgrades.
- **Secrets generated.** The session key, the salt behind public campaign and unsubscribe links, the admin password and the Postgres password are generated at deploy.
- **A clear page instead of a crash loop.** If a variable is malformed, Postgres is unreachable or the service has too little memory, the domain shows a page that says what to fix.

## Common Use Cases

- A company or product newsletter with a sign-up form on your site and double opt-in
- Announcements to customers and users, segmented by custom fields
- A self-hosted Mailchimp replacement that sends through Amazon SES, Postmark, Mailgun or SendGrid
- Adding contacts and sending campaigns from your own app through Keila's API

## Dependencies for Keila Hosting

- Postgres (included)
- An email sending service (Amazon SES, Postmark, Mailgun or SendGrid) to deliver newsletters

### Deployment Dependencies

- [Keila on GitHub](https://github.com/pentacent/keila)
- [Keila documentation](https://www.keila.io/docs)
- [Template source on GitHub](https://github.com/two-workspaces/keila)

### Implementation Details

**Sign in.** Wait for the first deploy (the first boot runs the database migrations, under a minute), open the Keila service's domain and sign in with `KEILA_USER` and `KEILA_PASSWORD` from its **Variables** tab. Change both under **Account** in Keila: editing the variables later has no effect.

**Send newsletters.** Railway opens outbound SMTP on the Pro plan only, so on other plans add a Sender in Keila (**Senders > New sender**) of type Amazon SES, Postmark, Mailgun or SendGrid: these send over HTTPS with an API key and work on every plan. On Pro an SMTP sender works too.

**Keila's own emails (optional).** Password resets and activation mails for users you add go through an SMTP relay set in `MAILER_SMTP_HOST`, `MAILER_SMTP_PORT`, `MAILER_SMTP_USER`, `MAILER_SMTP_PASSWORD` and `MAILER_SMTP_FROM_EMAIL` (Pro plan only, as above). Without them Keila runs normally and logs those mails as failed; the admin account never needs one.

**Team members.** Sign-up is closed (`DISABLE_REGISTRATION=true`). Add people under **Admin > Users**; without a mail relay they can't receive the activation mail, so set `DISABLE_REGISTRATION=false` for a moment and let them register, or set up the relay. Set it back to `true` afterwards.

**Sign-up forms.** Public forms use a captcha. Without your own keys Keila falls back to hCaptcha's test keys, which let every submission through; set `CAPTCHA_SITE_KEY` and `CAPTCHA_SECRET_KEY` (hCaptcha, or Friendly Captcha with `CAPTCHA_PROVIDER=friendly_captcha`) before you put a form on a public site.

**Custom domain.** Add it to the Keila service, set `URL_HOST` to the bare domain (no `https://`) and redeploy. Keep `HASHID_SALT` unchanged, or links in mail you already sent stop working.

**Memory.** Measured on Railway with 2,000 contacts: Keila uses about 0.3 GB and Postgres about 0.15 GB, so both fit the 0.5 GB per-service limit of Railway's Free plan. Below 256 MB Keila shows what to change instead of being killed. The template turns off Keila's boot-time time-zone data download (`DISABLE_TZDATA_UPDATES`), which briefly needs more than 0.5 GB; the bundled data is refreshed with each upgrade.

**Upgrades.** The template pins a Keila release. Each new release is tested and pushed to the template's repository, and Railway offers it to your deploys as an update; Keila runs any new migrations on its next boot.

## Why Deploy Keila on Railway?

Railway is a singular platform to deploy your infrastructure stack. Railway will host your infrastructure so you don't have to deal with configuration, while allowing you to vertically and horizontally scale it.

By deploying Keila on Railway, you are one step closer to supporting a complete full-stack application with minimal burden. Host your servers, databases, AI agents, and more on Railway.

---

Keila is a trademark of its owners; this is an independent community template, not an official Keila product. Keila is licensed under AGPL-3.0; the template's own files are MIT.
