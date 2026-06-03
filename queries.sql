-- ============================================================
-- GolfBetter User Engagement Analysis
-- SQL queries run against the production Supabase (PostgreSQL) database
--
-- Business question: Which features drive engagement, and where do
-- users drop off?
--
-- Primary table: analytics_events (event-level tracking)
--   columns: id, user_id, event_name, event_properties, screen, created_at
-- Supporting table: rounds (one row per logged round)
--
-- Note on method: funnel "steps" defined by dedicated events are filtered
-- on event_name. The stats-page step has no dedicated event, so it is
-- detected via screen_view where screen = '/stats'. All user counts use
-- COUNT(DISTINCT user_id) so repeat actions by one person count once.
-- ============================================================


-- ------------------------------------------------------------
-- 1. What events exist, and how often does each fire?
--    (Orientation query: inventory the event stream.)
-- ------------------------------------------------------------
SELECT event_name, COUNT(*) AS event_count
FROM analytics_events
GROUP BY event_name
ORDER BY event_count DESC;


-- ------------------------------------------------------------
-- 2. Which screens get viewed most?
--    screen_view is a generic event; the screen column holds the path.
--    Used to locate the /stats page and the /round/new page.
-- ------------------------------------------------------------
SELECT screen, COUNT(*) AS view_count
FROM analytics_events
WHERE event_name = 'screen_view'
GROUP BY screen
ORDER BY view_count DESC;


-- ------------------------------------------------------------
-- 3. ROUND-LOGGING FUNNEL — distinct users at each step
--    Step 1: visited the new-round page (screen-based)
--    Step 2: started a round (event-based)
--    Step 3: completed a round (event-based)
-- ------------------------------------------------------------

-- Step 1: users who reached the new-round page
SELECT COUNT(DISTINCT user_id) AS new_round_page_users
FROM analytics_events
WHERE event_name = 'screen_view' AND screen = '/round/new';
-- result: 57

-- Step 2: users who started a round
SELECT COUNT(DISTINCT user_id) AS rounds_started_users
FROM analytics_events
WHERE event_name = 'round_started';
-- result: 45

-- Step 3: users who completed a round
SELECT COUNT(DISTINCT user_id) AS rounds_completed_users
FROM analytics_events
WHERE event_name = 'round_completed';
-- result: 17


-- ------------------------------------------------------------
-- 4. FEATURE REACH — distinct users per payoff feature
-- ------------------------------------------------------------

-- Stats page viewers
SELECT COUNT(DISTINCT user_id) AS stats_viewers
FROM analytics_events
WHERE event_name = 'screen_view' AND screen = '/stats';
-- result: 71

-- Practice users
SELECT COUNT(DISTINCT user_id) AS practice_users
FROM analytics_events
WHERE event_name = 'practice_started';
-- result: 8


-- ------------------------------------------------------------
-- 5. BEHAVIOR OVERLAP — do round-loggers also view stats?
--    Subquery builds the set of stats-viewers; outer query counts
--    round-starters who also appear in that set.
-- ------------------------------------------------------------
SELECT COUNT(DISTINCT user_id) AS stats_and_round_users
FROM analytics_events
WHERE event_name = 'round_started'
  AND user_id IN (
    SELECT user_id
    FROM analytics_events
    WHERE event_name = 'screen_view' AND screen = '/stats'
  );
-- result: 37  (82% of the 45 round-starters; but only 52% of the 71 stats-viewers)


-- ------------------------------------------------------------
-- 6. RETENTION — users active on 2+ distinct days
--    Inner query: per user, count distinct active days; keep those with >= 2.
--    HAVING filters groups (post-aggregation); WHERE could not, since the
--    day-count does not exist until rows are grouped.
-- ------------------------------------------------------------
SELECT COUNT(*) AS returning_users
FROM (
  SELECT user_id
  FROM analytics_events
  GROUP BY user_id
  HAVING COUNT(DISTINCT DATE(created_at)) >= 2
) AS multi_day_users;
-- result: 60  (of 129 total users = ~47% return for a second day)


-- ------------------------------------------------------------
-- 7. REPEAT CORE ACTION — users who completed 2+ rounds
-- ------------------------------------------------------------
SELECT COUNT(*) AS repeat_round_users
FROM (
  SELECT user_id
  FROM analytics_events
  WHERE event_name = 'round_completed'
  GROUP BY user_id
  HAVING COUNT(*) >= 2
) AS repeaters;
-- result: 7  (of 17 who completed any round; ~59% are one-and-done)


-- ------------------------------------------------------------
-- 8. ROUND ENTRY METHODS — how are rounds actually logged?
--    Run against the rounds table, not analytics_events.
--    Key finding: live shot-by-shot tracking is a minority of rounds.
-- ------------------------------------------------------------
SELECT entry_type, COUNT(*) AS round_count
FROM rounds
GROUP BY entry_type
ORDER BY round_count DESC;
-- results: live 49, quick 35, scorecard 8, detailed 8, stats_only 2, partial 1
