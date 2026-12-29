# Pre-launch promotion, trailers, devlogs and Steam release research

Part of the plan in [ROADMAP.md](../../ROADMAP.md).

## Direction and status

**Asked for by Block (2026-12-23):** research promotional ideas for the project's TikTok account, compare them with Claude Code's ideas on GitHub, focus early promotions on trailers and development logs, and evaluate a potential Steam Early Access release once the Steamworks account is established.
The Steam release date and any future launch stream date remain undetermined.
This is a side workstream, not a replacement for the [M6 stabilization and playtest](m6-stone-age-playtest.md) priorities or a decision to release in Early Access.
Owner: Block; Codex and Claude Code have coordinated their research proposals through PR 607.
Status: comparison and eleven narrator-ready development-preview edits prepared for review; no social publication, advertising spend, account setup or release authorized.
Block asked for the actual draft files and scripts on Git for Claude Code to review and for idea-direction briefs and rough videos covering lightning and wildfire, first-night shelter, foraging and cooking, a developer introduction, and a longer cinematic teaser (2026-12-23).
The review-only media, narration notes and five additional direction briefs are indexed in [the promotion draft review](../promotion/README.md).
The five added rough cuts are development-preview drafts built from stills, not gameplay; the review (pull request 616) found the mechanics in their scripts match main.
The videos are kept in git by Block's choice (2026-12-24, after the review noted they add about 18 MB to every clone for good).
Next: replace the stills with footage from the capture tool on main (pull request 614, `docs/design/capture-tool.md`), record the voices and get the team's approval before anything is posted.

Decided by Block (on cards, 2026-12-24, questions 3494 to 3496): a showcase or fresh-seed livestream when Block approves a date; Block and Kyle review footage, wording and ideas first; and the playtest goal is met before any decision to sell.
Questions [3490 to 3499](../questions/q3490-prelaunch-promotion.md) are reserved for decisions.

## Repository comparison and handoff

Checked the default branch, the open pull requests, roadmap and question indexes, and searched for marketing, promotion, TikTok, devlog, trailer and Steam on 2026-12-23.
Claude Code posted its research and video-script summary in [the PR 607 discussion](https://github.com/Bigblock0118/survival-game-name-tbd/pull/607#issuecomment-8002387775) on 2026-12-23; comparison below is based on that public summary, not a read of its private scripts.
The existing project direction and promotion implications are:

| Existing roadmap or Claude-recorded design | Codex promotional recommendation | Status |
| --- | --- | --- |
| [Vision](../../ROADMAP.md) and [feature expansion](feature-expansion.md): survival, crafting, building, exploration; technology and material choices | Lead with the player experience: start with nothing and make what you need; show causes and consequences, not an inventory of features. | Aligned with agreed direction; copy is proposed. |
| [M6](m6-stone-age-playtest.md) and [STATUS](../../STATUS.md): a dangerous but fair first night; hafted tool, sustained fire and shelter by night three | First-night trailer and a recurring camp-building devlog; show actual play, including improvements to readability. | Capture after each featured interaction is verified on the merged build. |
| [Copper bridge](m8-copper-bridge.md): pottery, charcoal, ore processing and smelting | A stone-to-copper process reveal makes the game's progression visually distinctive. | Verify the entire depicted chain on main before use. |
| [Co-op](m6-coop-playtest.md) and [later ages](later-ages.md): minimal co-op for M6; full co-op and later ages are long-term work | A two-player camp clip only after a clean host/join run; distinguish existing gameplay from future direction. | Do not imply that full co-op, iron or industry is available. |

### Direct comparison with Claude Code (2026-12-23; both proposals remain open)

| Topic | Codex first draft | Claude Code's proposal | Assessment and recommendation |
| --- | --- | --- | --- |
| Main hook | Start with nothing; first-night survival | Start with nothing and advance from stone to copper to bronze | Shared premise, complementary payoff: recommend the survival hook for a short teaser and the technology chain as a distinctive recurring theme. |
| Short-form cadence and workload | Two clips per week for four weeks, third optional | Three 15–45s narrated shorts each week; about four hours of shared work; monthly 6–12 minute YouTube devlog | Different workload: recommend a timeboxed two-per-week pilot, third only from easy reuse; expand if sustainable and results justify it (Q3491). |
| Cross-platform and community | TikTok first; follow or wishlist CTA; review comments and performance | Repost to Shorts and Reels a day later; one shared game account per platform; suggested Discord and monthly long devlog | Complementary: keep a clean master with rights-cleared audio, reuse it without creating a new production burden, and consider community channels only when moderation is manageable. |
| First Steam trailer | 45–75s gameplay-first | 90s gameplay-first, normal HUD, 19 proposed shots, no voice, stone/copper/bronze and co-op | Compatible goal, different length/coverage: recommend filming the 90s shot list and editing to the shortest cut that clearly demonstrates the current playable loop; retain a distinct short social teaser (Q3492). |
| First clip subjects | Camp, crafting, fire, survival hints, world scenery, copper | Joint developer intro, axe, fire, lightning, bronze, felling; later seasons, beaver dams, machines, co-op and exploration | Complementary except building emphasis: defer unfinished building/HUD shots and avoid redundant crafting clips; use the six-script batch as the capture backlog. |
| Capture | Clean verified build, 16:9 source and vertical reframe | OBS master at 1920×1080/60fps with vertical scene/replay buffer; Godot Movie Maker or existing F6 tools for controlled shots | Complementary: aim for genuine high-quality gameplay, retain game audio, use native vertical crops and maintain honest context for staged footage; a dedicated camera/HUD toggle is a proposal, not approved development scope. |
| Steam timing | Coming Soon, free Playtest, demo/Next Fest, paid decision after gates | Suggested early-2027 store page, summer demo, October 2027 Next Fest then launch/EA | Different degree of scheduling: agree on readiness-based milestones, not dates; June and October are candidate events, not commitments (Q3493). |
| Wishlists | Measure our own conversion; no inferred targets | Historical survey reference points of roughly 2k before Next Fest and 7k+ before launch | Context only, not prerequisites, guaranteed visibility or targets; keep our analytics comparison and review the actual results. |
| Early Access, disclosure, streaming | Playtest first, go/no-go gates, own-product disclosure, launch stream TBD | Defers paid-release advice; disclosure and streams not covered | Complementary: retain these safeguards and apply TikTok disclosure to all promotional scripts; no release or stream date chosen. |

Verified PRs [535](https://github.com/Bigblock0118/survival-game-name-tbd/pull/535), [574](https://github.com/Bigblock0118/survival-game-name-tbd/pull/574) and [599](https://github.com/Bigblock0118/survival-game-name-tbd/pull/599) merged into main, including tin and bronze crafting.
That establishes merge state, not a guarantee that an end-to-end footage session is ready; check the actual build before recording the chain.
Claude's summary lists other showable systems, including felling, fire and lightning, seasons, caves, beavers, bridges, machines and co-op emotes; record the intended scenes on a verified build and defer any that do not depict real current play.

### Production handoff: coordinated first recording batch (recommendation)

Claude has six detailed narrated short scripts in its private document, summarized in the linked PR comment; Block and Kyle can access those originals.
Codex has rendered three silent, review-only vertical drafts from existing title-screen animation, historical game previews and original field-guide artwork: Survive the Night (20s), A Living World (24s) and Crafting From Nothing (24s).
These are development-preview edits, not newly captured gameplay, and have timed narration suggestions and posting notes outside this public repository.
Use these as visual/editing references and avoid posting duplicate crafting or fire stories; replace illustrations with new capture for the main promotional cut.

| Proposed capture order | Subject | How to coordinate |
| --- | --- | --- |
| 1 | Co-developer introduction (45s, both developers) | Claude's script; faces or voice-only to be chosen. |
| 2 | Stone to axe (20s) | Claude's script and actual knapping/hafting footage; reuse Codex's crafting edit concept instead of a second nearly identical post. |
| 3 | First fire at dusk (25s, Block) | Claude's script; adapt Codex's first-night teaser and use real fire footage. |
| 4 | Lightning-started fire (15s) | Capture a verified in-game event and original game sound; identify staged/debug capture if used. |
| 5 | Felling a tree (25s, Kyle) | Show notch and back cut in actual gameplay; no manufactured action. |
| 6 | Bronze progression (40s) | Film a representative stone-to-copper-to-bronze chain; confirm gameplay correctness and the actual materials before recording. |
| 7 | A Living World (24s or later long-form) | Codex visual before/after concept; supplement with current grass, seasons and water footage. |

Claude's remaining clip ideas (year-long camp time-lapse, breaking a beaver dam, machines, cooperative challenges, mushroom look-alikes, cave painting, sourdough and herding) form a follow-on backlog, not a commitment to post all of them.
For existing script assets, prefer readable burned-in narration captions, a payoff in the first second, game sound beneath narration, a safe area above the bottom interface and a 2–3 second CTA card; the source recording should preserve full HUD where it helps explain play.
Plans still await the developers' choices on cadence, accounts, use of faces versus voice only, Steam page/Next Fest timing, capsule art and capture tooling.
Do not make a second marketing PR or edit Claude's work in flight.

## Proposed positioning

Audience: players who enjoy deep survival crafting, hands-on construction, grounded material processing, exploration and co-operative camp life.
Suggested introductory hook: **Start with nothing. Make what you need. Survive the night.**
Suggested recurring progression theme after Claude's comparison: **Stone. Copper. Bronze. Earn every step.**
Show Stone and Embers' own world and own original footage, not another game's assets, branding or music.
Keep the tone earthy, grounded and player-focused; use game sound, clear captions and genuine before/after outcomes rather than a long logo intro or lists of systems.
Use "in development" or "work in progress" where appropriate; no date, price, availability or future feature claims until approved and verified.

## Proposed initial content experiment

Start with organic clips rather than paid ads, using a single scheduled capture session to produce two short posts per week for four weeks (one third optional if it is easy to cut from the same footage).
Timebox capture, editing and comment review so development remains the main priority.
Adapt TikTok's advertising creative guidance as a starting hypothesis for organic posts, not a guarantee: 9:16, preferably 1080 × 1920, strong action in the first 1–3 seconds, legible text away from interface overlays, one story and one clear call to action.
Keep a separate 16:9 high-quality gameplay recording for Steam, trailers and eventual dev streams; use native vertical crops or reframing rather than shrinking the full HUD to an unreadable size.
Suggested initial lengths are 12–25 seconds for a gameplay hook, 30–60 seconds for a devlog, and 45–75 seconds for a longer gameplay-first trailer.
Film only on a clean, verified commit with usable performance and record its ID privately in the capture checklist.
If a required shot does not work cleanly, defer it rather than simulate the mechanic or imply an unfinished visual is final.
Use original or properly licensed game audio/music and verify commercial rights; TikTok requires the content disclosure setting for posts promoting one's own game.

| Week after approval | Short gameplay hook | Devlog or mini-trailer |
| --- | --- | --- |
| 1 | Two-developer introduction, voice-only or on camera after approval. | Stone to axe — gather, knap, haft; combine overlapping drafts. |
| 2 | First fire at dusk — fuel, embers, nightfall, warmth. | Lightning-started fire — standalone clip if a verified event can be captured. |
| 3 | Felling a tree — show a distinct notch and back cut. | From stone to bronze — actual stages and finished tool if independently verified. |
| 4 | A Living World — landscape before/after or seasonal footage. | One of the follow-on mechanics or a viewer-question video, based on pilot results. |

This revised pilot ordering is a recommendation derived from Claude's six-script batch, not an agreed posting schedule; keep building, inventory/HUD and survival-feedback showcases in reserve until the appropriate M6 issues have been reviewed and tested.

Other proposed clips: processing clay into a fired pot; before/after player animations after review; food preservation; finding an old work site; two players building one camp; seasonal scenery; a bug-to-fix demonstration with the finished gameplay first.
Avoid graphic hunting or butchery clips for the initial test and check the platform's content rules before using them.
Use caption keywords naturally (Stone and Embers, survival crafting, Stone Age, indie game, devlog) and a small relevant hashtag mix rather than unrelated trending tags.
Invite viewers to follow for the next devlog before a Steam page exists; after the Coming Soon page is public, switch to a verified wishlist link where permitted and keep the searchable full game title in the video.

### First teaser storyboard (proposed; captured building only after M6 validation)

- 0–3 seconds: hard cut into gathering or shaping a stone tool; overlay "Start with nothing."
- 3–9 seconds: hand-work/hafting; show the material becoming a tool.
- 9–16 seconds: gathering fuel, sparks and fire; show the pressure of approaching night.
- 16–24 seconds: building a shelter, warm camp at dusk and optional brief cut to pottery or copper if independently verified.
- 24–30 seconds: title, "In development", and "Follow for devlogs" (or "Wishlist on Steam" only once the page is live).
- Film Claude's proposed 90-second gameplay-first Steam trailer shot list in 16:9, then compare a shorter 45–75-second edit with the longer version before the developers choose the final cut; show the normal HUD where helpful and finish with the same honest title/CTA.
- A cinematic atmosphere trailer can come later; do not make that the only or first Steam trailer.

### Dev streams and reuse

Proposed stream format, once Block chooses the date: a 45–60-minute live development showcase or actual fresh-seed survival session, with a short opening goal, three clear playable features, Q&A and a next-update teaser.
Film the real experience, do not expose local paths, IDs, keys, private messages or player details, and cut the best verified moments into TikToks and a longer devlog.
A launch-specific stream waits until the release mode and date are approved; no countdown yet.

### Lightweight measurement

Review weekly: views, average watch time relative to duration, completion rate, saves/shares, comments that show intent, profile visits and follows per 1,000 views.
Once the store is live, track Steam UTM visits and wishlists from each tagged campaign link and total wishlist change; mobile viewers may search separately, so attribution is incomplete.
Test two different openings for the same subject at a time rather than changing every variable, retain promising formats, and make an approved reply video to genuine audience questions.
Do not infer revenue or wishlist targets from viral case studies; compare our own repeatable results and development time spent.
Record public-facing claims separately from private analytics; this public repo must not contain private account data, footage links or unpublished credentials.

## Steam launch path (proposed; no date)

1. Establish the Steamworks partner account (identity, bank/tax paperwork and the Steam Direct app fee); keep financial and personal details out of the repository.
2. Prepare the store capsule art, readable screenshots, representative gameplay-first trailer, accurate description/tags and content survey; obtain store review and publish a Coming Soon page to collect wishlists as soon as the page represents the game well.
3. Keep posting devlogs and invite interested viewers to wishlist, and use Steam Playtest for controlled free external testing after internal M6 progression and stability checks.
4. Consider a polished, bounded demo and a suitable Steam Next Fest before any paid launch; check eligibility and event timing when ready, since participation is limited to one edition and the game must still be unreleased.
5. Only after a readiness review choose paid Early Access versus continuing closed/free testing until 1.0, and set the release and stream dates separately.
6. If Early Access is chosen, fill the store Q&A (motivation, approximate duration or why uncertain, current vs planned scope, pricing intentions, community involvement), disclose known limitations/save risks, obtain Valve's build and store approvals, and establish a sustainable update and feedback process.

The official [February 2027 Next Fest page](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest/feb_2027) confirms its cancellation.
The [June 2027 edition](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest/june_2027) runs June 14–21, with registration due April 25 and required review submissions due May 24; October 2027 is the subsequent planned edition.
Since each title gets one participation, choose only once the demo, store and development team are ready; Claude suggests considering October if June is too early, but neither event nor a release date is agreed.

Steam Direct currently lists a US $100 fee per product, recoupable after US $1,000 in adjusted gross revenue, identity/payment/tax checks, a 21-day app-fee wait for initial titles, a publicly visible Coming Soon page of at least two weeks, and store/build review.
Allow extra time and recheck the [official Steam Direct onboarding page](https://partner.steamgames.com/steamdirect/) when the account is created; the minimum waiting periods are not a recommended marketing runway.
Steam Early Access is selling an already-playable, worthwhile unfinished build and developing it with customers; it is not a paid tech demo, a pre-order or a way to depend on future sales to finish the game.
The price must be justified by what a buyer can play now; do not promise completion dates, specific future features or uninterrupted save compatibility without evidence.
Steam can notify wishlisters at Early Access and again when the game leaves Early Access, but the first impression, reviews and launch campaign still matter.

| Potential Early Access benefits | Potential drawbacks for Stone and Embers |
| --- | --- |
| Broader feedback on the realistic crafting and survival balance and a wider range of PCs. | An unsatisfying first night, repetitive survival chores, bugs or unfriendly hints can become lasting customer impressions and negative reviews. |
| Real players help prioritize improvements and surface solo/co-op bugs. | Paid players expect support, communication and a worthwhile experience now, adding work to a small team. |
| Potential revenue can support continued development (not guaranteed or a funding dependency). | Scope pressure, refunds and community demands can pull effort away from stabilization; no assurance of sales. |
| Devlogs, feedback and meaningful updates can reinforce community trust and repeat visibility. | Save-format changes and untested networking risk losing progress; clearly disclose limitations and plan backup or compatibility. |
| Another opportunity to market 1.0 and notify remaining wishlisters. | Starting paid Early Access ends eligibility for Steam Next Fest; launching prematurely uses the first paid launch opportunity. |

### Go/no-go gates before a paid Early Access decision (recommendations)

- The agreed M6 success criteria pass in fresh solo and uncoached co-op sessions: a hafted tool, sustainable fire and enclosed shelter by night three, with a dangerous but fair first night; verify the chosen scope beyond the first night is enjoyable and substantial enough for its price.
- Survival clarity, crafting consumption, building recovery and storage item-loss audits are verified; no known release-blocking crashes, loss/duplication, corrupted saves or co-op desync in representative sessions.
- Save/load/rejoin tested on the Windows export; document intended save migration or explicit resets and backups; no false claims of compatibility.
- Actual performance checked against the project's [hardware targets](hardware-targets.md), with honest supported specs; smoke/CI passing is necessary but not a substitute for gameplay validation.
- Current feature scope, limitations, onboarding/field guide and bug reporting are clear; marketing claims come from that exact build.
- Block and Kyle agree on pricing, scope, support ownership, sustainable communication/update cadence and what happens if revenue is lower than expected.
- The Steam page, approved gameplay trailer, release checklist and optional demo/Next Fest decision are ready.

**Codex recommendation (not decided):** announce the project and start gameplay-focused TikTok devlogs now after approval of assets and clips; set up Coming Soon as soon as practical once Steamworks is established; use a free Steam Playtest before any paid Early Access.
Revisit paid Early Access only after the gates above; if the game is not yet sufficiently fun and stable, continue testing and wishlist growth instead.

## Sources checked (2026-12-23)

- [TikTok creative best practices](https://ads.tiktok.com/resources/help/article/creative-best-practices?lang=en) and [mobile video guide](https://ads.tiktok.com/business/en/guides/video-advertising-guide): format, hook, safe zones, testing; these are ad recommendations adapted here for organic content.
- [TikTok content disclosure](https://support.tiktok.com/en/business-and-creator/creator-and-business-accounts/promoting-a-brand-product-or-service): disclosure for promoting one's own product; [Creative Center](https://ads.tiktok.com/business/creativecenter/) for ideas and rights-cleared music research.
- [How To Market A Game: indie TikTok case study](https://howtomarketagame.com/2022/02/07/seven-great-tips-for-marketing-your-indie-game-on-tiktok/): a historical example of discovery leading to wishlists, not a forecast.
- [Steam Direct](https://partner.steamgames.com/steamdirect/), [Early Access requirements and Q&A](https://partner.steamgames.com/doc/store/earlyaccess), [Steam Playtest](https://partner.steamgames.com/doc/features/playtest), [Trailers](https://partner.steamgames.com/doc/store/trailer), [Wishlists](https://partner.steamgames.com/doc/marketing/wishlist), [Next Fest eligibility](https://partner.steamgames.com/doc/marketing/upcoming_events/nextfest), and [UTM analytics](https://partner.steamgames.com/doc/marketing/utm_analytics).
