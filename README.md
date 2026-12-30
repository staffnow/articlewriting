# Tariq’s MicroTask – Article Writing Workspace

A microtask platform where writers claim one article-writing assignment at a time. Each assignment is an article title plus a cloud-hosted outline URL. Claiming is enforced in PostgreSQL, so an article can be claimed only once, globally.

Stack: HTML5, CSS3, JavaScript ES Modules, Supabase (PostgreSQL, RLS, RPC, anonymous auth), GitHub Pages.

There is no login or sign-up screen. Each browser gets a writer identity in the background (see section 2.4).

---

## 1. Project structure

```text
tariqs-microtask/
├── index.html
├── css/style.css
├── js/
│   ├── app.js        # startup, claim flow, outline opening
│   ├── auth.js       # Supabase client and silent writer session
│   ├── claims.js     # calls to secure RPC functions
│   └── ui.js         # DOM rendering helpers
├── config/supabase-config.js   # URL + publishable key (edit this)
├── database/
│   ├── schema.sql
│   ├── functions.sql
│   ├── policies.sql
│   ├── sample-data.csv
│   └── writing-articles-import-template.csv
└── README.md
```

---

## 2. Supabase setup

### 2.1 Create the project

1. Create a new project at supabase.com.
2. Copy the **Project URL** and the **anon / publishable key** from *Project Settings → API*.

### 2.2 Run the SQL files (in this order)

Open *SQL Editor → New query* and run each file in full:

1. `database/schema.sql`: creates `writing_articles` and `writing_claims`, with the unique constraints and indexes.
2. `database/functions.sql`: creates `claim_next_writing_article()`, `get_my_active_writing_claim()` and `set_writing_claim_status()`.
3. `database/policies.sql`: enables RLS, removes direct browser table access, and adds the read-own-claims policy.

### 2.3 Import the article assignments

1. Open *Table Editor → writing_articles → Insert → Import data from CSV*.
2. Upload `database/sample-data.csv` for testing, or your own file based on `database/writing-articles-import-template.csv`.
3. Every `outline_url` must start with `https://`. The database rejects any other value.

### 2.4 Enable anonymous sign-in (required)

*Authentication → Providers → Anonymous Sign-Ins*: turn it **on**.

The app calls `signInAnonymously()` on the first visit. Supabase creates an invisible session for that browser, and its user ID identifies the writer for claims and RLS. The writer never sees a form. The session survives page refreshes.

Turn off *Allow new users to sign up* under *Authentication → Providers → Email* if you don't use email login. It has no effect on anonymous sessions, but it removes an unused sign-up path.

### 2.5 Set the site URL

*Authentication → URL Configuration*: set **Site URL** to your GitHub Pages address, for example `https://YOUR-USERNAME.github.io/tariqs-microtask/`.

### 2.6 Connect the frontend

Edit `config/supabase-config.js`:

```js
export const SUPABASE_URL = 'https://abcdefghijk.supabase.co';
export const SUPABASE_ANON_KEY = 'eyJhbGciOi...your-anon-key...';
```

Use only the anon / publishable key. Never put the `service_role` key in this project.

---

## 3. Important: what "no login" means

Without a login, the app cannot tell who a writer is. These consequences follow:

- **Anyone with the link can claim.** Anonymous sessions are free to create, so anyone who opens the site gets an assignment. If you need only invited writers, you must add identity, such as a login or a per-writer link token. Do not rely on the absence of a login to restrict access.
- **A new browser or cleared storage is a new writer.** Clearing site data, switching browsers or using a private window starts a new identity. The old claim stays active under the old identity, so that writer cannot claim again until an administrator resolves it.
- **Resolving an orphaned claim** (writer lost access):

  ```sql
  -- find it
  select * from public.writing_claims where status = 'active';
  -- mark it rejected: the article stays unavailable to others
  select public.set_writing_claim_status('<claim-uuid>', 'rejected');
  ```

- **Anonymous users accumulate** in *Authentication → Users*. Clean them up periodically if the list grows.

---

## 4. Running locally

ES modules do not load from `file://`, so serve the folder over HTTP:

```bash
cd tariqs-microtask
python3 -m http.server 8080
# open http://localhost:8080
```

If the page loads without styling, you are probably opening `index.html` directly or the `css/` folder is not beside it. Serve the folder as above.

---

## 5. Deploying to GitHub Pages

1. Create a GitHub repository, for example `tariqs-microtask`.
2. Push the project files to the `main` branch, with `index.html` at the root.
3. Go to *Settings → Pages*. Under *Build and deployment*, choose **Deploy from a branch**, select `main` and `/ (root)`, then save.
4. After a minute the site is live at `https://YOUR-USERNAME.github.io/tariqs-microtask/`.
5. Add that address to Supabase (see 2.5).

All paths are relative, so the app works from a repository subpath.

---

## 6. How claiming works

| Requirement | Where it is enforced |
|---|---|
| Writer identity | Anonymous session; `auth.uid()` inside the RPC. The browser never sends a user id. |
| One active claim per writer | Partial unique index on `writing_claims(user_id) WHERE status = 'active'` |
| Existing claim is returned, not replaced | Checked inside `claim_next_writing_article()` |
| Article claimed once, globally | `UNIQUE(article_id)` on `writing_claims` |
| Concurrent requests are safe | Per-user advisory lock, `FOR UPDATE SKIP LOCKED`, and retry on `unique_violation` |
| Browser cannot write claims | RLS with no insert, update or delete policies, plus revoked table grants |
| Outline opens in a new tab | `window.open` after the server confirms the claim, with a manual button as fallback |

### Assignment lifecycle

- `active`: claimed, not yet submitted. The writer holds one active assignment.
- `submitted`: submitted through the external process. The writer may claim again. The article stays unavailable.
- `rejected`: the review rejected the work. The writer may claim again. The article stays unavailable.

Status changes run from a trusted environment (SQL Editor as admin, or an Edge Function with the service role key):

```sql
select public.set_writing_claim_status('<claim-uuid>', 'submitted');
-- or
select public.set_writing_claim_status('<claim-uuid>', 'rejected');
```

---

## 7. Security checklist

- [x] Only the anon / publishable key is in browser code.
- [x] RLS enabled on both tables.
- [x] Browser roles have no direct access to `writing_articles`.
- [x] Writers can read only their own rows in `writing_claims`.
- [x] Claim and status functions are `SECURITY DEFINER` with a fixed `search_path`.
- [x] `claim_next_writing_article` is executable only by `authenticated`.
- [x] `set_writing_claim_status` is executable only by `service_role`.
- [x] Outline URLs are validated as `https://` in the database and in the client.
- [ ] Restricting who can claim requires identity (see section 3). Decide before going live.

---

## 8. Testing checklist

- [ ] Open the site. No login form appears, and the claim button shows.
- [ ] Claim an article. The real title appears, and the outline opens in a new tab.
- [ ] If the outline does not open, check the popup-blocked message and use **Open Article Outline**.
- [ ] Click **Claim** again. It returns the same article and creates no new claim.
- [ ] Refresh the page. The claimed state returns, and no new claim is created.
- [ ] Open the site in a second browser (a new identity) and claim at the same moment as the first. Each gets a different article.
- [ ] A writer with an active claim cannot claim a second article. The existing claim returns.
- [ ] Claim every article, then try again. The app shows "No available article writing assignments at the moment."
- [ ] Mark a claim `submitted` with `set_writing_claim_status`. That writer can claim again, and the submitted article stays unavailable.
- [ ] Put a wrong URL in `config/supabase-config.js`. The "Database connection failed" message appears.
- [ ] Confirm that a direct REST insert into `writing_claims` with the anon key fails.

---

## 9. Known limits

- Outlines open in a new tab after the claim is confirmed. Some browsers block tabs opened after a network request, so the manual button covers that case.
- AI-detection decisions belong to the external review process. The platform does not claim to prove authorship.
