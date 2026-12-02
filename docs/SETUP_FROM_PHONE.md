# HopHop ko online kaise karein (sirf phone se)

Teen cheezein jodni hain:
- **Google Cloud**: "Continue with Google" login ke liye (free)
- **Cloudflare**: HopHop ka server aur database (free plan kaafi hai)
- **Ola Maps** (optional): jagah type karte waqt suggestions (har mahine free limit)

Phone ke browser (Chrome) mein **⋮ → Desktop site** on kar loge toh screens aasaan dikhengi. Kul samay lagbhag 25 minute.

---

## Part A — Google login (10 minute)

**A1. Project banao**
1. **console.cloud.google.com** kholo, apne Gmail se login karo.
2. Upar project list → **New project** → naam `HopHop` → **Create**. Upar se `HopHop` project chuno.

**A2. Login screen (consent screen)**
1. Menu ☰ → **APIs & Services → OAuth consent screen** (ya **Google Auth Platform → Branding**).
2. **Get started** → App name: `HopHop`, support email: aapka Gmail → Next.
3. Audience: **External** → Next → contact email: aapka Gmail → Next → agree → **Create**.
4. **Audience** page par **Publish app** dabao (taaki koi bhi Gmail se login kar sake).

**A3. Web client ID (server ke liye)**
1. **Clients** (ya **Credentials → Create credentials → OAuth client ID**) → **Create client**.
2. Application type: **Web application** → naam `HopHop server` → **Create**.
3. Jo **Client ID** dikhe (`…apps.googleusercontent.com`) use copy karke kahin note kar lo. Ye Part B mein lagega.

**A4. Android client (HopHop app)**
1. Phir **Create client** → type **Android**.
2. Package name: `com.hophop.hophop`
3. SHA-1: `E8:5B:8E:5B:18:A4:39:E8:BD:DC:97:76:AA:27:CD:BE:92:7D:1C:9B`
4. **Create**.

**A5. Android client (HopHop Admin app)**
- Ek aur **Android** client: package `com.hophop.admin`, wahi SHA-1 → **Create**.

---

## Part B — Cloudflare (10 minute)

**B1. Repo jodo**
1. **dash.cloudflare.com** kholo → left menu **Compute (Workers) → Workers & Pages → Create**.
2. **Import a repository** → GitHub → `hophop` repo chuno.
3. Ye bharo:
   - Project name: `hophop`
   - Build command: khaali chhod do
   - Deploy command: `npx wrangler deploy`
   - Root directory: `/`
4. **Create and deploy**. Database (`hophop-db`) apne aap ban jayega.

**B2. Settings daalo**
Worker kholo → **Settings → Variables and Secrets → Add**:

| Naam | Type | Value |
| --- | --- | --- |
| `JWT_SECRET` | **Secret** | koi bhi lamba random password, kam se kam 32 akshar |
| `GOOGLE_CLIENT_IDS` | Text | A3 wala Web Client ID |
| `ADMIN_EMAILS` | Text | aapka Gmail (comma lagakar aur admins bhi) |
| `OLA_MAPS_KEY` | Secret | Part C ki key (optional) |

**Deploy** dabao.

**B3. Check karo**
- Browser mein kholo: `https://hophop.<aapka-subdomain>.workers.dev/api/health`
- `"google": true` aur `"secret": true` dikhna chahiye.
- Privacy Policy: `…/privacy`, Terms: `…/terms`, account delete page: `…/delete-account` (Play Store mein yahi links daalne hain).
- Agar link `hophop.aggarwal97kajal.workers.dev` se alag hai, toh mujhe bata do, main app ko naye link se jod dunga.

---

## Part C — Ola Maps (optional, 5 minute)

Iske bina bhi app chalega: tab shahar ke naam (Lucknow, Kanpur, Delhi…) ki list se suggestions aayenge. Mohalle/landmark ke suggestions ke liye:
1. **maps.olakrutrim.com** → Sign up / login.
2. Dashboard mein **API Keys → Create** → key copy karo.
3. Cloudflare mein `OLA_MAPS_KEY` naam se Secret daalo → Deploy.

---

## Part D — App install karna

1. GitHub repo → **Releases** → sabse naya `HopHop app · build N`.
2. `HopHop.apk` sabke liye, `HopHop-Admin.apk` sirf aapke liye (admin Gmail se login).
3. Install karte waqt phone "unknown apps" ki permission maange toh allow karo.

## Free limits

- **Cloudflare Workers:** din ke 1,00,000 requests.
- **Cloudflare D1:** 5 GB data, din ke 50 lakh reads, 1 lakh writes.
- Documents ki photos database mein hi rakhi hain (har photo ~300 KB tak), alag storage ki zaroorat nahi.
