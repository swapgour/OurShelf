/// One shipped version's changes, shown on the About screen — each entry
/// just 1-2 lines so the whole list stays skimmable.
class ReleaseNote {
  const ReleaseNote({required this.version, required this.date, required this.lines});

  final String version;
  final String date;
  final List<String> lines;
}

/// Newest first. Keep each line short — this is a skim list, not a
/// commit log.
const releaseNotes = [
  ReleaseNote(
    version: '1.2.0',
    date: 'Nov 2026',
    lines: [
      'Fixed: the app\'s name now shows as "OurShelf" on your home screen and app drawer instead of lowercase "ourshelf"',
      'Added: "AI scan" toggle on the Scan screen — when on, your photo is read directly by ChatGPT instead of on-device OCR, for bills that keep scanning wrong (needs a subscription or your own OpenAI key; PDFs still use OCR)',
      'Fixed: AI receipt scanning no longer loses an item\'s price (or the whole scan, falling back silently) when the AI returns it as a quoted number instead of a plain one',
      'Fixed: scanning a weighed item billed to 3 decimal places (e.g. 5.025kg of rice, 0.210kg of dry fruit) no longer rounds the quantity to 2 decimals',
      'Added: on the scan review screen, a new icon in the top bar shows exactly what OCR read from the photo — useful for reporting a scan that found the wrong items or missed some',
      'Fixed: scanning a long receipt with AI access configured no longer silently falls back to the basic parser without saying so — if that happens, the review screen now explains why (and the fallback itself should now be much rarer, since AI scanning was timing out early on bigger receipts and re-checking your saved key\'s model on every single scan)',
      'Changed: new app icon and in-app logo — a house with a grocery receipt, shopping basket and savings coin, replacing the pantry-jars mark everywhere (launcher icon, splash screen, Home header, Pantry PDF export)',
      'Fixed: scanning a bill where a long product name and its Qty/MRP/Rate/Amt columns print on separate lines (common on narrow thermal-printer receipts) now correctly reads the quantity and actual amount instead of losing them',
      'Fixed: a scanned item name starting with "Cash..." (e.g. Cashew), "Card..." (e.g. Cardamom) or containing a model code ending in digits (e.g. "RS2") no longer gets mistaken for a boilerplate line or a price',
      'Fixed: adding an item from the shopping list\'s + button, a catalogue chip or a frequent item now shows a confirmation that it was added instead of silently doing nothing',
      'Fixed: tapping a stock level (Low, Half, Full, Empty) on a Pantry item now updates right away instead of looking like nothing happened',
      'Added: Subscription & AI — subscribe (₹99/mo or ₹999/yr) to unlock Ask AI, AI-powered receipt scanning and Pantry PDF export for your whole household, or bring your own free Groq/OpenAI key instead and never pay',
      'Fixed: Dashboard now starts fresh at ₹0 each new month instead of mixing every past month\'s spending into the same pie chart and totals — browse earlier months with the new arrows at the top',
      'Changed: the shopping list\'s "Bought" section now only shows this month\'s purchases — tap the new "History" button to browse any past month\'s purchases by category, consolidated into a simple table (name, total quantity, total amount)',
      'Changed: Document History now defaults to the current month instead of listing every document ever saved — switch the Month filter to browse or see everything again',
      'Fixed: taking a photo in Scan no longer loses the photo if Android restarts the app mid-capture (common on low memory) — it now picks up right where it left off',
      'Fixed: several list/item text colors that stayed hard to read in dark mode now follow the theme properly',
      'Fixed: a working BYOK key that failed later (rate limit or a brief provider hiccup) no longer says "your key stopped working" — it now says what actually happened and whether to just try again',
      'Changed: Ask AI now also refuses to reveal any API key or repeat its own instructions, on top of already refusing off-topic requests like writing code',
      'Added: new households get a 14-day free trial of the full app; once it ends, subscribing or adding a free BYOK key keeps everything working — a reminder appears in the last 3 days',
      'Fixed: a large photo uploaded to Document History or kept from a scan no longer gets rejected as "too large" — it\'s now automatically compressed to fit instead',
      'Added: products auto-categorize everywhere (manual add included) using a shared catalogue of 150+ items, aliases and regional names',
      'Added: one-tap "Reclassify all items" to correct existing items into the finalized 18-category list, with a before/after report',
      'Added: the app now checks for updates on launch and offers to install a new release automatically once it has downloaded',
      'Added: tap any category in the Dashboard\'s "By category" list to see every purchase behind it; toggle a category off to exclude it from the pie chart and the headline totals',
      'Fixed: tapping the Dashboard pie chart no longer replays the whole screen\'s entrance animation',
      'Added: Pantry\'s new "Find duplicate items" tool groups entries that are likely the same product typed differently (e.g. "Coriander" / "CORIANDER LEAF" / "Coriander Leaves") and merges them — with your confirmation — into one, combining their purchase totals',
      'Added: Pantry now tracks a running total quantity and amount spent per item (e.g. bought 1 last week + 1 this week shows 2) — shown on each Pantry item and on the PDF export',
      'Changed: new brand mark — two pantry jars on a gold shelf, replacing the generic shelves icon on the splash screen, Home header, app icon and PDF export',
      'Fixed: Pantry PDF header is centered with the logo on top; untracked quantity/amount no longer show a broken glyph box',
      'Changed: splash screen loading motion — gold sparkles orbiting the logo, not generic bouncing dots',
      'Added: redesigned Pantry — search, category tabs, compact rows, filters & sorting',
      'Added: Pantry PDF export and share',
      'Added: Document History — every scanned/uploaded bill is now permanently saved and searchable',
      'Added: low-stock push notifications; AI-powered receipt scanning for messy/multi-column bills',
      'Added: Pooja & Religious Items category for diyas, camphor, rangoli and similar items',
      'Fixed: PDF scan silently failing on long order-confirmation pages',
      'Fixed: category chips scroll with an auto-peek hint instead of hiding undiscovered, or eating the whole screen by wrapping',
      'Fixed: items like "Premia Badam (Badami)" or "Besan (Kadale Hitu)" now categorize correctly instead of staying in Other',
      'Fixed: several dark-mode contrast issues',
    ],
  ),
  ReleaseNote(
    version: '1.1.0',
    date: 'Nov 2026',
    lines: [
      'Added: Paste a list — bulk add items from pasted text, auto-categorized',
      'Added: Ask AI answers now render as tables, bold text and bullet lists',
      'Added: About & What\'s New section',
      'Fixed: quantity from a reviewed scanned bill now saves correctly',
    ],
  ),
  ReleaseNote(
    version: '1.0.0',
    date: 'Nov 2026',
    lines: [
      'Added: Dark, light and system theme support',
      'Added: Per-member spending filter on the dashboard pie chart',
      'Added: Push notification when someone starts shopping',
      'Fixed: joining a group with a code now switches you into it',
      'Fixed: quantity/amount fields only accept numbers and display correctly',
    ],
  ),
];
