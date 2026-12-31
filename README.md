# Tariq’s MicroTask – Article Writing Workspace

Writers click **Claim Article Writing Guide** and receive the next unclaimed article and its outline. Each article can be claimed only once. There is no login, sign-up or user account.

Stack: HTML5, CSS3, JavaScript (ES Modules), Supabase (PostgreSQL + RPC), GitHub Pages.

---

## 1. Project structure

```text
tariqs-microtask/
├── index.html
├── css/style.css
├── js/
│   ├── app.js        # claim button, outline opening
│   ├── claims.js     # Supabase client and claim call
│   └── ui.js         # DOM rendering helpers
├── config/supabase-config.js   # project URL + publishable key
├── database/
│   ├── reset.sql                 # only if upgrading an old install
│   ├── schema.sql
│   ├── functions.sql
│   ├── policies.sql
│   ├── sample-data.csv
│   └── writing-articles-import-template.csv
└── README.md
```

---

## 2. Supabase setup

### 2.1 Run the SQL (in the SQL Editor, in this order)

1. **Upgrading from the earlier version only:** run `database/reset.sql`. It removes the old claims table and functions. Your imported articles are kept.
2. `database/schema.sql`
3. `database/functions.sql`
4. `database/policies.sql`

### 2.2 Import the articles

*Table Editor → writing_articles → Insert → Import data from CSV.* Use `database/sample-data.csv` for testing, or your own file based on `database/writing-articles-import-template.csv`. Every `outline_url` must start with `https://`.

### 2.3 Check the connection settings

`config/supabase-config.js` holds your project URL and publishable key. Those are the only settings the browser needs.

No sign-in provider needs to be enabled. Leave Anonymous Sign-Ins off.

---

## 3. Deploying to GitHub Pages

1. Upload the project to a GitHub repository. **Upload the folders (`css`, `js`, `config`, `database`) along with `index.html`, rather than the files loose**, so the paths keep working.
2. *Settings → Pages → Deploy from a branch → main → / (root).*
3. The site is at `https://YOUR-USERNAME.github.io/REPO-NAME/`.

Test locally with `python3 -m http.server 8080` and open `http://localhost:8080`. ES modules don't load from `file://`.

---

## 4. How claiming works

| Requirement | Where it is enforced |
|---|---|
| Each article claimed once | `UNIQUE(article_id)` on `writing_claims` |
| Simultaneous clicks get different articles | `FOR UPDATE SKIP LOCKED`, plus a retry if two calls still collide |
| Browser cannot read the claims or articles tables directly | RLS enabled with no policies, and table access revoked from `anon` |
| Only the claim function is callable from the browser | `EXECUTE` granted to `anon` on `claim_next_writing_article()` only |
| Outline opens in a new tab | `window.open` after the claim, with a manual button as fallback |

### Status changes (review process)

Articles stay claimed after review. The review process can mark a claim as submitted or rejected:

```sql
select public.set_writing_claim_status('<claim-uuid>', 'submitted');
-- or
select public.set_writing_claim_status('<claim-uuid>', 'rejected');
```

This function is available only to the service role and the SQL Editor.

---

## 5. Known limits

- **There is no per-writer limit.** Without identity, the app can't stop one person from claiming many articles. Anyone with the link can claim.
- **Refreshing the page does not restore the last claim.** The claim is recorded in the database, but the page doesn't remember which article it showed. Writers should save the outline link after claiming.
- **Each claim is permanent until the review process changes its status.** Claimed articles stay unavailable to everyone else.
- AI-detection decisions belong to the external review process. The platform does not claim to prove authorship.

---

## 6. Testing checklist

- [ ] Open the site. The claim button appears with no sign-in step.
- [ ] Click **Claim**. The article title and outline appear, and the outline opens in a new tab.
- [ ] If the outline doesn't open, use **Open Article Outline**.
- [ ] Claim again. A different article appears.
- [ ] Open the site in two browsers and click **Claim** at the same moment. Each receives a different article.
- [ ] Claim every article, then click again. The app shows "No available article writing assignments at the moment."
- [ ] Put a wrong URL in `config/supabase-config.js`. The "Database connection failed" message appears.
- [ ] Confirm that a direct REST read of `writing_claims` with the publishable key is denied.
