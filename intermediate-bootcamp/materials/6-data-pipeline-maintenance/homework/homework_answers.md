# Data Pipeline Maintenance Plan

## Pipeline Ownership Structure

### Team Members
- Me
- Andre
- Bella
- Christy

### Pipeline Ownership Assignment

**Profit Pipelines**
- Unit-level Profit (Experiments)
  - Primary: Me
  - Secondary: Andre

- Aggregate Profit (Investors)
  - Primary: Bella
  - Secondary: Me

**Growth Pipelines**
- Aggregate Growth (Investors)
  - Primary: Andre
  - Secondary: Christy

- Daily Growth (Experiments)
  - Primary: Christy
  - Secondary: Andre

**Engagement Pipelines**
- Aggregate Engagement (Investors)
  - Primary: Bella
  - Secondary: Me

## On-Call Schedule

### Regular Rotation (1-week cycles)
- Week 1-2: Me
- Week 3-4: Andre
- Week 5-6: Bella
- Week 7-8: Christy
- Then repeat...

**Why weekly cycle?**
- More fair distribution of weekend/holiday coverage
- Less burnout from difficult weeks
- Everyone stays fresh on the systems due to more frequent rortation
- Easier to swap if someone needs time off

### Holiday Coverage
As per this plan, each engineer gets 13 weeks support/year in blocks of 2 weeks.

**Random Holiday Assignment:**
- At start of each year, we put all major holidays/long-weekends in a pool and randomly assign it to us (primary + secondary)
- We analyze the assigned holiday coverage and
  - we can trade weeks (including holidays or excluding) upon mutual agreement
  - we can trade weeks if we have any big vacation/PTO plans that are important or unavoidable

**NOTE: we also ensure there is always coverage for investor reporting pipelines**

**Support week bank:**
- Since sometimes, one person can punch below/above their capacity during a year, we maintain a running bank of support weeks that we use to track who has done more/less weeks than required
- We recalibrate every 6 months and try to get everyone to zero through trades

**Summer Vacation Season**
- Max one person out during investor reporting weeks
- Cross-training sessions before anyone goes on vacation
- Person covering gets first dibs on next vacation slot

### Escalation Path
1. On-call engineer tries to fix it (30 min max)
2. Call the pipeline primary owner
3. If primary is unavailable, call secondary
4. Investor pipeline issues get escalated to Me or Bella immediately

## Runbooks for Investor Reporting Pipelines

### Aggregate Profit Pipeline

**What Could Go Wrong:**
- Revenue data source goes down
  - Symptom: Zero revenue records for current day
  - Impact: Investor dashboard shows incorrect profit margins
  - Mitigation: Switch to backup revenue API, manual data entry for critical metrics

- Cost allocation logic breaks
  - Symptom: Negative profit margins that don't make sense
  - Impact: Panic from finance team, incorrect investor reports
  - Mitigation: Revert to previous day's allocation rules, throw alerts to trigger manual validation of top 10 cost centers

- Late data from upstream systems
  - Symptom: Pipeline runs but shows "data as of yesterday" warnings
  - Impact: Stale investor metrics
  - Mitigation: Extend SLA window by 2 hours, throw alerts to trigger proactive communication to stakeholders

**Recovery Steps:**
1. Check data freshness indicators first
2. Validate against previous day's numbers (should be within 15% typically)
3. Run data quality checks on revenue/cost inputs
4. If all else fails, use last known good state + manual adjustments

### Aggregate Growth Pipeline

**What Could Go Wrong:**
- User activity tracking fails
  - Symptom: Sudden drop in DAU/MAU numbers
  - Impact: Growth metrics look terrible for investors
  - Mitigation: Cross-reference with mobile analytics, use web analytics as backup

- Cohort analysis breaks due to user ID changes
  - Symptom: Retention curves look weird, new user counts don't match
  - Impact: Growth story becomes confusing
  - Mitigation: Rebuild user mapping table, use email-based cohorts as fallback

- Attribution model gets corrupted
  - Symptom: All growth shows as "organic" or "unknown source"
  - Impact: Can't measure marketing effectiveness
  - Mitigation: Revert to last-touch attribution, manual classification of top traffic sources

**Recovery Steps:**
1. Compare week-over-week trends (growth rarely changes >20% overnight)
2. Sanity check against Google Analytics and mobile app analytics
3. Validate user funnel makes sense (signups -> activations -> retention)
4. When in doubt, show ranges instead of exact numbers

### Aggregate Engagement Pipeline

**What Could Go Wrong:**
- Event tracking schema changes
  - Symptom: Missing engagement events, weird spikes in certain actions
  - Impact: Engagement metrics become unreliable
  - Mitigation: Map new schema to old metrics, backfill missing events where possible

- Session definition logic breaks
  - Symptom: Average session time becomes super high or super low
  - Impact: Engagement story doesn't match user experience
  - Mitigation: Revert to time-based sessions (30 min timeout), validate against mobile app sessions

- Feature usage tracking fails
  - Symptom: Core features show zero usage
  - Impact: Product team freaks out, investor story falls apart
  - Mitigation: Use server-side logs as backup, manual feature audit

**Recovery Steps:**
1. Check if engagement trends match user growth trends
2. Validate session counts against unique user counts (should be reasonable ratio)
3. Cross-check feature usage with A/B test results
4. Use cohort-based engagement as sanity check

## General Pipeline Health Monitoring

### Daily Checks
- Data freshness (all pipelines should complete by 9 AM)
- Row count validation (shouldn't vary >30% day-over-day)
- Key metric spot checks against previous periods

### Weekly Reviews
- Pipeline performance trends
- Data quality score reviews
- Stakeholder feedback collection

### Monthly Deep Dives
- End-to-end data lineage validation
- Cost optimization opportunities
- Pipeline architecture improvements

---

*Note: This plan assumes standard business context and typical data engineering challenges. Adjust based on your specific tech stack and business requirements.*
