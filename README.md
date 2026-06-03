# GolfBetter User Engagement Analysis

**Which features drive engagement in GolfBetter, and where do users drop off?**

This is an analysis of real production data from GolfBetter, a golf performance app I founded that's live on iOS and Android. I pulled the data straight from our Supabase (PostgreSQL) database, wrote the SQL myself, and turned the results into findings and recommendations the team can actually act on. It doubles as a portfolio piece for data analyst and decision science roles.

---

## The business question

GolfBetter's whole promise is helping golfers improve. So the question that matters is: which parts of the app actually pull users in, and where do they fall off before they get value? I broke that into a few specific questions:

- How do users actually log their rounds?
- Where do users drop off in the core round-logging flow?
- How far does each feature reach across the user base?
- Do users come back, and do they repeat the core action?

## Data and method

- **Source:** Production Supabase (PostgreSQL). Two tables did most of the work: `analytics_events` (event-level tracking — every screen view and key action, with `user_id`, `event_name`, `screen`, `created_at`) and `rounds` (one row per logged round).
- **Tools:** SQL for all analysis. Charts built from the query output.
- **User counts** use `COUNT(DISTINCT user_id)` so one person doing something ten times counts once.
- **Funnel steps** with a dedicated event are filtered on `event_name`. The stats-page step has no dedicated event, so it's detected through `screen_view` where `screen = '/stats'`.

### Honest limitations
I'd rather flag these than pretend they don't exist:
- Numbers are **all-time / cumulative** since tracking began, not a single cohort moving through in sequence.
- Tracking only fires for **authenticated users**, so signed-out activity isn't captured.
- "Retention" here means **active on 2+ separate days**, a simple proxy, not a strict session definition.
- Richer event data also flows to PostHog; this analysis uses the SQL-queryable `analytics_events` table and treats PostHog as a cross-check.

---

## Key findings

### 1. Most rounds aren't logged with live tracking
Fewer than half of all rounds (49 of 103) use live shot-by-shot tracking. Most users pick lighter methods — quick entry and scorecard upload — to just get their score in.

![How users log rounds](charts/01_round_entry_methods.png)

**Why it matters:** Live tracking is the heaviest feature we built, but users are voting with their behavior for low-effort logging. The "drop-off" in live completion isn't pure abandonment — a lot of it is users choosing a different, lighter path on purpose.

### 2. The round-logging funnel leaks hardest at completion
Of users who reach the new-round page (57), 79% start a round (45), but only 38% of those who start go on to complete one (17).

![Round-logging funnel](charts/02_round_funnel.png)

**Why it matters:** Read alongside Finding 1, the story is that the *live* completion flow is heavy enough that even users who start often don't finish — which is exactly why so many default to quick entry instead.

### 3. Users want the payoff, not the work
Stats is the most-adopted feature — 55% of all users view it — while practice, the feature most tied to actual improvement, reaches only 6%.

![Feature adoption across the user base](charts/03_feature_adoption.png)

**Why it matters:** 82% of users who log rounds also check their stats, but only 52% of stats-viewers ever log a round. Users want to see where their game stands far more than they want to do the work of logging or practicing. There's a gap between the app's core promise (improvement) and what users actually do.

### 4. Retention is the real ceiling
About 47% of users (60 of 129) come back for a second day — meaning 53% show up once and never return. And of the 17 users who complete a round, only 7 ever complete a second. The core action isn't becoming a habit yet.

---

## Recommendations

> *(Drafted from the findings above — confirm or rewrite these in your own words before publishing.)*

1. **Stop treating live tracking as the default; lean into lightweight logging.** Users clearly prefer quick entry and scorecard upload. Make the fastest path to logging a score the front-and-center experience, and position live tracking as the optional "deep" mode for users who want it — rather than the main road everyone bounces off of.

2. **Close the gap between "see stats" and "do practice."** Stats has the attention (55% of users); practice doesn't (6%). The opportunity is to connect them — surface a practice recommendation *directly from* the stats page, where users already are, so the improvement loop starts where engagement already lives.

3. **Prioritize retention over acquisition.** With half of users gone after day one, adding new users just fills a leaky bucket. The higher-leverage move is getting first-time users to a second session and a second logged round — for example, a reason to come back the day after a round (a stat unlock, a recap, a streak).

---

## What I'd do next
- Track a true time-based cohort to separate genuine drop-off from rounds simply still in progress.
- Cross-check the funnel numbers against PostHog to catch any tracking gaps (e.g. whether `round_completed` under-fires).
- Test the feature-usage vs. retention relationship directly once there's more data — i.e. do practice users retain better?

---

## Files in this repo
- `README.md` — this summary
- `queries.sql` — every SQL query, commented with the question it answers
- `charts/` — the three visualizations
- `data/` — anonymized export (no names, emails, or user IDs)

---

## The SQL

All queries are in [`queries.sql`](queries.sql). A few of the key ones:

**Round-logging funnel — distinct users at each step**
```sql
-- Step 1: reached the new-round page
SELECT COUNT(DISTINCT user_id) AS new_round_page_users
FROM analytics_events
WHERE event_name = 'screen_view' AND screen = '/round/new';   -- 57

-- Step 2: started a round
SELECT COUNT(DISTINCT user_id) AS rounds_started_users
FROM analytics_events
WHERE event_name = 'round_started';                            -- 45

-- Step 3: completed a round
SELECT COUNT(DISTINCT user_id) AS rounds_completed_users
FROM analytics_events
WHERE event_name = 'round_completed';                          -- 17
```

**Do round-loggers also view stats? (subquery / set membership)**
```sql
SELECT COUNT(DISTINCT user_id) AS stats_and_round_users
FROM analytics_events
WHERE event_name = 'round_started'
  AND user_id IN (
    SELECT user_id
    FROM analytics_events
    WHERE event_name = 'screen_view' AND screen = '/stats'
  );                                                           -- 37
```

**Retention — users active on 2+ distinct days (GROUP BY + HAVING)**
```sql
SELECT COUNT(*) AS returning_users
FROM (
  SELECT user_id
  FROM analytics_events
  GROUP BY user_id
  HAVING COUNT(DISTINCT DATE(created_at)) >= 2
) AS multi_day_users;                                          -- 60 of 129
```

**How rounds are actually logged**
```sql
SELECT entry_type, COUNT(*) AS round_count
FROM rounds
GROUP BY entry_type
ORDER BY round_count DESC;
-- live 49, quick 35, scorecard 8, detailed 8, stats_only 2, partial 1
```
